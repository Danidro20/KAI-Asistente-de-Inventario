import re
import unicodedata
from datetime import date

import pandas as pd
from rapidfuzz import fuzz

# ----------------------------------------------------------------------------------------------
# 1. LEER EL EXCEL (cada distribuidor lo arma distinto: se busca la fila de encabezados sola)
# ----------------------------------------------------------------------------------------------
CLAVES = {
    "nombre":       ["descripcion", "producto", "nombre", "articulo", "detalle"],
    "precio":       ["precio", "valor", "vlr", "tarifa", "lista"],
    "presentacion": ["unidad", "und", "presentacion", "medida", "empaque"],
    "codigo":       ["codigo", "cod", "referencia", "ref"],
}


def _sin_tildes(t):
    t = unicodedata.normalize("NFKD", str(t).lower())
    return "".join(c for c in t if not unicodedata.combining(c))


def _coincide(texto, claves):
    palabras = re.findall(r"[a-z0-9]+", _sin_tildes(texto))
    return any(p == k or (len(k) >= 4 and p.startswith(k)) for p in palabras for k in claves)


def _mapear(fila):
    mapa = {}
    for col, celda in enumerate(fila):
        if isinstance(celda, str):
            for tipo, claves in CLAVES.items():
                if tipo not in mapa and _coincide(celda, claves):
                    mapa[tipo] = col
                    break
    return mapa


def _a_numero(x):
    if x is None or (isinstance(x, float) and pd.isna(x)):
        return None
    if isinstance(x, (int, float)):
        return float(x)
    t = re.sub(r"[^\d.,-]", "", str(x))
    if not re.search(r"\d", t):
        return None
    if "," in t and "." in t:
        t = t.replace(".", "").replace(",", ".") if t.rfind(",") > t.rfind(".") else t.replace(",", "")
    elif "," in t:
        t = t.replace(",", ".") if re.search(r",\d{1,2}$", t) else t.replace(",", "")
    elif "." in t and re.search(r"\.\d{3}(\D|$)", t):
        t = t.replace(".", "")
    try:
        return float(t)
    except ValueError:
        return None


def leer_catalogo_xlsx(origen, hoja=0):
    crudo = pd.read_excel(origen, sheet_name=hoja, header=None, dtype=object)
    fila_enc, mapa = None, {}
    for i in range(min(40, len(crudo))):
        m = _mapear(crudo.iloc[i])
        if "nombre" in m and "precio" in m:
            fila_enc, mapa = i, m
            break
    if fila_enc is None:
        raise ValueError("No encontré la fila de encabezados: necesito una columna de descripción y una de precio.")
    datos = crudo.iloc[fila_enc + 1 :]

    def texto(col):
        return datos[col].map(lambda v: str(v).strip() if pd.notna(v) else "")

    out = pd.DataFrame({
        "nombre": texto(mapa["nombre"]),
        "precio": datos[mapa["precio"]].map(_a_numero),
        "presentacion": texto(mapa["presentacion"]) if "presentacion" in mapa else "",
        "codigo": texto(mapa["codigo"]).replace("", None) if "codigo" in mapa else None,
    })
    out = out[(out["nombre"] != "") & out["precio"].notna() & (out["precio"] > 0)]
    return out.drop_duplicates(["nombre", "presentacion"], keep="last").reset_index(drop=True)

# ----------------------------------------------------------------------------------------------
# 2. CARGAR A LA BASE (ítems y precios con fecha; el historial de precios se conserva)
# ----------------------------------------------------------------------------------------------
def importar_catalogo(conn, nit, df, fecha=None):
    fecha = fecha or date.today()
    nuevos, cambios, igual = 0, [], 0
    with conn.cursor() as cur:
        for r in df.itertuples(index=False):
            cur.execute(
                """INSERT INTO catalogo_item (nit_empresa, nombre_catalogo, presentacion, codigo_dist)
                   VALUES (%s, %s, %s, %s)
                   ON CONFLICT (nit_empresa, nombre_catalogo, presentacion)
                   DO UPDATE SET codigo_dist = COALESCE(EXCLUDED.codigo_dist, catalogo_item.codigo_dist)
                   RETURNING id_item, (xmax = 0) AS es_nuevo""",
                (nit, r.nombre, r.presentacion or "", r.codigo),
            )
            id_item, es_nuevo = cur.fetchone()
            nuevos += int(bool(es_nuevo))
            cur.execute(
                """SELECT precio FROM catalogo_precio
                   WHERE id_item = %s AND fecha_vigencia <= %s
                   ORDER BY fecha_vigencia DESC LIMIT 1""",
                (id_item, fecha),
            )
            ultimo = cur.fetchone()
            if ultimo is not None and float(ultimo[0]) == float(r.precio):
                igual += 1
                continue
            cur.execute(
                """INSERT INTO catalogo_precio (id_item, fecha_vigencia, precio) VALUES (%s, %s, %s)
                   ON CONFLICT (id_item, fecha_vigencia) DO UPDATE SET precio = EXCLUDED.precio""",
                (id_item, fecha, r.precio),
            )
            if ultimo is not None:
                cambios.append((r.nombre, float(ultimo[0]), float(r.precio)))
    conn.commit()
    return {
        "filas": len(df),
        "items_nuevos": nuevos,
        "precios_sin_cambio": igual,
        "precios_cambiados": cambios,
    }

# ----------------------------------------------------------------------------------------------
# 3. EMPAREJAR CON NUESTROS SKU (sugiere; una persona confirma, y queda guardado para siempre)
# ----------------------------------------------------------------------------------------------
ABREV = {
    "gl": "galon", "gal": "galon", "gls": "galon", "galones": "galon",
    "mts": "m", "mt": "m", "mtr": "m", "mtrs": "m", "metro": "m", "metros": "m",
    "pulg": "pulgada", "pulgadas": "pulgada",
    "und": "unidad", "unds": "unidad", "uni": "unidad",
    "lt": "litro", "lts": "litro", "litros": "litro",
    "kilo": "kg", "kgs": "kg", "bot": "botella", "caj": "caja",
}


def _norm(t):
    t = re.sub(r"[^a-z0-9/. ]+", " ", _sin_tildes(t))
    return " ".join(ABREV.get(w.strip("."), w.strip(".")) for w in t.split())


def _numeros(t):
    return set(re.findall(r"\d+(?:[./]\d+)?", t))


def _puntaje(a, b):
    s = fuzz.token_set_ratio(a, b)
    na, nb = _numeros(a), _numeros(b)
    if na and nb and not (na <= nb or nb <= na):
        s -= 25
    return max(s, 0)


def sugerir_emparejamientos(conn, nit, max_candidatos=3):
    with conn.cursor() as cur:
        cur.execute("SELECT sku, nombre_producto, COALESCE(marca_producto, '') FROM producto")
        productos = {s: (f"{n} {m}".strip(), n) for s, n, m in cur.fetchall()}
        cur.execute("SELECT sku, nombre_catalogo, presentacion FROM catalogo_item WHERE sku IS NOT NULL")
        alias = [(s, f"{n} {p}".strip()) for s, n, p in cur.fetchall()]
        cur.execute(
            """SELECT id_item, nombre_catalogo, presentacion FROM catalogo_item
               WHERE nit_empresa = %s AND sku IS NULL ORDER BY nombre_catalogo""",
            (nit,),
        )
        pendientes = cur.fetchall()
    pool = [(s, t) for s, (t, _) in productos.items()] + alias
    resultado = []
    for id_item, nombre, pres in pendientes:
        texto = _norm(f"{nombre} {pres}")
        mejor = {}
        for sku, t in pool:
            p = _puntaje(texto, _norm(t))
            if p > mejor.get(sku, 0):
                mejor[sku] = p
        top = sorted(mejor.items(), key=lambda kv: kv[1], reverse=True)[:max_candidatos]
        resultado.append({
            "id_item": id_item,
            "nombre": nombre,
            "presentacion": pres,
            "candidatos": [(sku, productos[sku][1], round(p)) for sku, p in top],
        })
    return resultado


def confirmar_emparejamiento(conn, id_item, sku):
    with conn.cursor() as cur:
        cur.execute("UPDATE catalogo_item SET sku = %s WHERE id_item = %s", (sku, id_item))
    conn.commit()
