"""Módulo de regresión log-log (MCO) para estimación y simulación de demanda."""

from __future__ import annotations

from dataclasses import dataclass
import math
import statistics
from typing import Any

import numpy as np
import pandas as pd

COLUMNAS_MODELO: tuple[str, ...] = (
    "y_unidades_vendidas",
    "categoria_producto",
    "id_local",
    "x_margen_relativo",
    "x_num_presentaciones",
    "x_num_distribuidores",
    "x_precio_unitario_base",
    "x_stock_inicio_mes",
)

COLUMNAS_NUMERICAS: tuple[str, ...] = (
    "y_unidades_vendidas",
    "x_margen_relativo",
    "x_num_presentaciones",
    "x_num_distribuidores",
    "x_precio_unitario_base",
    "x_stock_inicio_mes",
)

COLUMNAS_POSITIVAS: tuple[str, ...] = (
    "y_unidades_vendidas",
    "x_precio_unitario_base",
    "x_stock_inicio_mes",
)

ETIQUETAS_VARIABLES: dict[str, str] = {
    "const": "Intercepto (constante)",
    "x_margen_relativo": "Margen relativo",
    "x_num_presentaciones": "N.º de presentaciones",
    "x_num_distribuidores": "N.º de distribuidores",
    "log_precio": "Log(Precio unitario base)",
    "log_stock": "Log(Stock inicio de mes)",
}


@dataclass(frozen=True)
class EscenarioDemanda:
    """Entradas de negocio para predecir la demanda mensual en unidades base."""

    categoria_producto: str
    id_local: str
    precio_unitario: float
    stock_inicio_mes: float
    margen_relativo: float
    num_presentaciones: int
    num_distribuidores: int


@dataclass(frozen=True)
class ResultadoPrediccion:
    """Salida de predicción en escala logarítmica y en unidades reales."""

    pred_log: float
    pred_directa: float
    pred_corregida: float
    ic_inferior: float
    ic_superior: float
    ingreso_estimado: float


@dataclass
class ResultadoEntrenamiento:
    """Artefactos estadísticos y metadatos resultantes del ajuste MCO."""

    x_columns: list[str]
    beta: np.ndarray
    xtx_inv: np.ndarray
    mse_resid: float
    df_resid: int
    df_model: int
    n_obs: int
    factor_duan: float
    r2: float
    adj_r2: float
    f_stat: float
    prob_f: float
    log_likelihood: float
    aic: float
    bic: float
    durbin_watson: float
    jarque_bera: float
    prob_jb: float
    skew: float
    kurtosis: float
    cond_no: float
    categorias: list[str]
    categoria_referencia: str
    locales: list[str]
    local_referencia: str
    locales_nombres: dict[str, str]
    df_coeficientes: pd.DataFrame
    df_vif: pd.DataFrame
    df_diagnosticos: pd.DataFrame
    df_loess: pd.DataFrame
    df_qq: pd.DataFrame
    rangos_referencia: dict[str, dict[str, float]]


def _normalizar_id_local(serie: pd.Series) -> pd.Series:
    """Normaliza identificadores de sede preservando orden numérico cuando aplica."""
    valores = serie.astype(str).str.strip()
    limpios: list[str] = []
    for val in valores:
        if val.endswith(".0") and val[:-2].lstrip("-").isdigit():
            limpios.append(val[:-2])
        else:
            limpios.append(val)
    return pd.Series(limpios, index=serie.index)


def _clave_orden_local(valor: str) -> tuple[int, Any]:
    """Ordena numéricamente los locales enteros y alfabéticamente el resto."""
    if valor.lstrip("-").isdigit():
        return (0, int(valor))
    return (1, valor)


def validar_dataset(df: pd.DataFrame) -> pd.DataFrame:
    """Valida columnas requeridas, tipos numéricos y dominio positivo para logaritmos."""
    if df is None or df.empty:
        raise ValueError("El conjunto de datos está vacío.")

    faltantes = [col for col in COLUMNAS_MODELO if col not in df.columns]
    if faltantes:
        raise ValueError(
            "Faltan columnas obligatorias en los datos: " + ", ".join(faltantes)
        )

    limpio = df.copy()
    limpio["categoria_producto"] = limpio["categoria_producto"].astype(str).str.strip()
    limpio["id_local"] = _normalizar_id_local(limpio["id_local"])

    if (limpio["categoria_producto"] == "").any():
        raise ValueError("Existen filas con `categoria_producto` vacía.")

    for col in COLUMNAS_NUMERICAS:
        limpio[col] = pd.to_numeric(limpio[col], errors="coerce")

    nulos = [col for col in COLUMNAS_MODELO if limpio[col].isna().any()]
    if nulos:
        raise ValueError(
            "Hay valores nulos o no numéricos en: " + ", ".join(nulos)
        )

    for col in COLUMNAS_POSITIVAS:
        if (limpio[col] <= 0).any():
            raise ValueError(
                f"La columna `{col}` debe ser estrictamente mayor a 0 para aplicar logaritmo."
            )

    if len(limpio) < 12:
        raise ValueError(
            f"Se requieren al menos 12 observaciones para estimar el modelo (recibidas: {len(limpio)})."
        )

    return limpio


def _betacf(a: float, b: float, x: float) -> float:
    """Fracción continua de Lentz para la función beta incompleta regularizada."""
    max_iter = 200
    eps = 3e-12
    fpmin = 1e-30
    qab = a + b
    qap = a + 1.0
    qam = a - 1.0
    c = 1.0
    d = 1.0 - qab * x / qap
    if abs(d) < fpmin:
        d = fpmin
    d = 1.0 / d
    h = d
    for m in range(1, max_iter + 1):
        m2 = 2 * m
        aa = m * (b - m) * x / ((qam + m2) * (a + m2))
        d = 1.0 + aa * d
        if abs(d) < fpmin:
            d = fpmin
        c = 1.0 + aa / c
        if abs(c) < fpmin:
            c = fpmin
        d = 1.0 / d
        h *= d * c
        aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2))
        d = 1.0 + aa * d
        if abs(d) < fpmin:
            d = fpmin
        c = 1.0 + aa / c
        if abs(c) < fpmin:
            c = fpmin
        d = 1.0 / d
        delta = d * c
        h *= delta
        if abs(delta - 1.0) < eps:
            break
    return h


def _betainc(a: float, b: float, x: float) -> float:
    """Función beta incompleta regularizada I_x(a, b)."""
    if x <= 0.0:
        return 0.0
    if x >= 1.0:
        return 1.0
    bt = math.exp(
        math.lgamma(a + b)
        - math.lgamma(a)
        - math.lgamma(b)
        + a * math.log(x)
        + b * math.log(1.0 - x)
    )
    if x < (a + 1.0) / (a + b + 2.0):
        return bt * _betacf(a, b, x) / a
    return 1.0 - bt * _betacf(b, a, 1.0 - x) / b


def _t_p_value(t_abs: float, df_resid: int) -> float:
    """Valor p bilateral bajo distribución t de Student."""
    if df_resid <= 0:
        return 1.0
    x = df_resid / (df_resid + t_abs * t_abs)
    return float(min(1.0, max(0.0, _betainc(df_resid / 2.0, 0.5, x))))


def _f_p_value(f_stat: float, df_model: int, df_resid: int) -> float:
    """Valor p para estadístico F de significancia global."""
    if f_stat <= 0 or df_model <= 0 or df_resid <= 0:
        return 1.0
    x = df_resid / (df_resid + df_model * f_stat)
    return float(min(1.0, max(0.0, _betainc(df_resid / 2.0, df_model / 2.0, x))))


def _t_ppf(q: float, df_resid: int) -> float:
    """Cuantil superior de la distribución t de Student mediante bisección."""
    lo, hi = 0.0, 50.0
    target = 2.0 * (1.0 - q)
    for _ in range(80):
        mid = 0.5 * (lo + hi)
        if _t_p_value(mid, df_resid) > target:
            lo = mid
        else:
            hi = mid
    return 0.5 * (lo + hi)


def _etiqueta_variable(nombre: str) -> str:
    """Devuelve un nombre legible en español para cada regresor."""
    if nombre in ETIQUETAS_VARIABLES:
        return ETIQUETAS_VARIABLES[nombre]
    if nombre.startswith("categoria_producto_"):
        cat = nombre.removeprefix("categoria_producto_")
        return f"Categoría: {cat}"
    if nombre.startswith("id_local_"):
        loc = nombre.removeprefix("id_local_")
        return f"Local: {loc}"
    return nombre


def _calcular_vif(x_matrix: np.ndarray, x_columns: list[str]) -> pd.DataFrame:
    """Calcula el Factor de Inflación de la Varianza (VIF) para cada regresor sin constante."""
    filas = []
    for idx in range(1, len(x_columns)):
        col_name = x_columns[idx]
        xj = x_matrix[:, idx]
        x_other = np.delete(x_matrix, idx, axis=1)
        beta_other, *_ = np.linalg.lstsq(x_other, xj, rcond=None)
        resid_other = xj - x_other @ beta_other
        tss_j = float(((xj - xj.mean()) ** 2).sum())
        if tss_j <= 0:
            vif = float("inf")
        else:
            r2_j = 1.0 - float(resid_other @ resid_other) / tss_j
            vif = float("inf") if r2_j >= 1.0 - 1e-12 else 1.0 / (1.0 - r2_j)

        if vif < 5.0:
            estado = "Óptimo (< 5)"
        elif vif < 10.0:
            estado = "Moderado (5 - 10)"
        else:
            estado = "Alto (>= 10)"

        filas.append(
            {
                "Variable": col_name,
                "Descripción": _etiqueta_variable(col_name),
                "VIF": round(vif, 4),
                "Estado": estado,
            }
        )

    return pd.DataFrame(filas).sort_values("VIF", ascending=False).reset_index(drop=True)


def _calcular_loess(x: np.ndarray, y: np.ndarray, frac: float = 2.0 / 3.0) -> pd.DataFrame:
    """Suavizado LOESS lineal local con kernel tricúbico para gráfico de residuos."""
    n = len(x)
    order = np.argsort(x)
    x_ord = x[order]
    y_ord = y[order]
    k = max(3, min(n, int(math.ceil(frac * n))))
    y_smooth = np.empty(n, dtype=float)

    for i in range(n):
        dists = np.abs(x_ord - x_ord[i])
        idx_vecinos = np.argpartition(dists, k - 1)[:k]
        max_dist = float(np.max(dists[idx_vecinos]))
        if max_dist <= 1e-12:
            y_smooth[i] = float(np.mean(y_ord[idx_vecinos]))
            continue
        u = dists[idx_vecinos] / max_dist
        pesos = (1.0 - u ** 3) ** 3
        xv = x_ord[idx_vecinos]
        yv = y_ord[idx_vecinos]
        a_mat = np.column_stack((np.ones(k), xv - x_ord[i]))
        w_a = a_mat * pesos[:, None]
        coef, *_ = np.linalg.lstsq(w_a, yv * pesos, rcond=None)
        y_smooth[i] = float(coef[0])

    return pd.DataFrame({"ajustado": x_ord, "loess": y_smooth})


def _calcular_qq(residuos: np.ndarray) -> pd.DataFrame:
    """Calcula cuantiles teóricos Normal(0, 1) y cuantiles muestrales estandarizados."""
    n = len(residuos)
    std = float(np.std(residuos, ddof=1)) if n > 1 else 1.0
    std = std if std > 1e-12 else 1.0
    estandarizados = np.sort((residuos - float(np.mean(residuos))) / std)
    normal = statistics.NormalDist(0.0, 1.0)
    teoricos = np.array([normal.inv_cdf((i + 0.625) / (n + 0.25)) for i in range(n)])
    return pd.DataFrame({"cuantil_teorico": teoricos, "cuantil_muestral": estandarizados})


def _extraer_nombres_locales(df: pd.DataFrame, locales: list[str]) -> dict[str, str]:
    """Construye un mapa legible id_local -> nombre_local cuando la columna existe."""
    nombres: dict[str, str] = {}
    if "nombre_local" in df.columns:
        pares = (
            df[["id_local", "nombre_local"]]
            .dropna()
            .drop_duplicates(subset=["id_local"])
        )
        for _, row in pares.iterrows():
            loc_id = str(row["id_local"]).strip()
            nombre = str(row["nombre_local"]).strip()
            if nombre:
                nombres[loc_id] = nombre

    for loc_id in locales:
        if loc_id not in nombres:
            nombres[loc_id] = f"Local {loc_id}"
    return nombres


def entrenar_modelo_demanda(df: pd.DataFrame) -> ResultadoEntrenamiento:
    """Entrena el modelo OLS log-log exactamente como en Regresión_ferreteria.ipynb."""
    limpio = validar_dataset(df)

    categorias = sorted(limpio["categoria_producto"].unique().tolist())
    locales = sorted(limpio["id_local"].unique().tolist(), key=_clave_orden_local)
    locales_nombres = _extraer_nombres_locales(limpio, locales)

    categoria_ref = categorias[0]
    local_ref = locales[0]

    # Construir dummies explícitas con drop_first equivalente al orden determinístico
    x_df = pd.DataFrame(index=limpio.index)
    x_df["const"] = 1.0
    x_df["x_margen_relativo"] = limpio["x_margen_relativo"].astype(float)
    x_df["x_num_presentaciones"] = limpio["x_num_presentaciones"].astype(float)
    x_df["x_num_distribuidores"] = limpio["x_num_distribuidores"].astype(float)

    for cat in categorias[1:]:
        x_df[f"categoria_producto_{cat}"] = (limpio["categoria_producto"] == cat).astype(float)
    for loc in locales[1:]:
        x_df[f"id_local_{loc}"] = (limpio["id_local"] == loc).astype(float)

    x_df["log_precio"] = np.log(limpio["x_precio_unitario_base"].astype(float))
    x_df["log_stock"] = np.log(limpio["x_stock_inicio_mes"].astype(float))

    y = np.log(limpio["y_unidades_vendidas"].astype(float)).to_numpy()
    x_columns = list(x_df.columns)
    x_mat = x_df.to_numpy(dtype=float)

    n_obs, p_cols = x_mat.shape
    df_model = p_cols - 1
    df_resid = n_obs - p_cols
    if df_resid <= 0:
        raise ValueError(
            f"Observaciones insuficientes ({n_obs}) para {p_cols} parámetros del modelo."
        )

    xtx_inv = np.linalg.pinv(x_mat.T @ x_mat)
    beta = xtx_inv @ (x_mat.T @ y)
    ajustados = x_mat @ beta
    residuos = y - ajustados

    rss = float(residuos @ residuos)
    tss = float(((y - y.mean()) ** 2).sum())
    r2 = 1.0 - rss / tss if tss > 0 else 0.0
    adj_r2 = 1.0 - (1.0 - r2) * (n_obs - 1) / df_resid if df_resid > 0 else 0.0
    mse_resid = rss / df_resid
    f_stat = ((tss - rss) / df_model) / mse_resid if mse_resid > 0 else 0.0
    prob_f = _f_p_value(f_stat, df_model, df_resid)

    log_likelihood = -0.5 * n_obs * (math.log(2.0 * math.pi) + math.log(max(rss / n_obs, 1e-30)) + 1.0)
    aic = -2.0 * log_likelihood + 2.0 * p_cols
    bic = -2.0 * log_likelihood + math.log(n_obs) * p_cols

    durbin_watson = float(np.sum(np.diff(residuos) ** 2) / rss) if rss > 0 else 0.0
    m2 = float(np.mean(residuos ** 2))
    skew = float(np.mean(residuos ** 3) / (m2 ** 1.5)) if m2 > 0 else 0.0
    kurtosis = float(np.mean(residuos ** 4) / (m2 ** 2)) if m2 > 0 else 0.0
    jarque_bera = (n_obs / 6.0) * (skew ** 2 + 0.25 * (kurtosis - 3.0) ** 2)
    prob_jb = math.exp(-jarque_bera / 2.0)

    svals = np.linalg.svd(x_mat, compute_uv=False)
    cond_no = float(svals[0] / svals[-1]) if svals[-1] > 1e-12 else float("inf")

    factor_duan = float(np.mean(np.exp(residuos)))
    t_crit = _t_ppf(0.975, df_resid)

    std_errs = np.sqrt(np.maximum(np.diag(xtx_inv) * mse_resid, 0.0))
    filas_coef = []
    for col, b, se in zip(x_columns, beta, std_errs):
        t_val = float(b / se) if se > 1e-12 else 0.0
        p_val = _t_p_value(abs(t_val), df_resid)
        ci_low = float(b - t_crit * se)
        ci_high = float(b + t_crit * se)

        if col in ("log_precio", "log_stock"):
            tipo = "Elasticidad (%)"
        elif col.startswith("categoria_producto_") or col.startswith("id_local_"):
            tipo = "Efecto fijo (dummy)"
        elif col == "const":
            tipo = "Intercepto"
        else:
            tipo = "Semielasticidad"

        filas_coef.append(
            {
                "variable": col,
                "etiqueta": _etiqueta_variable(col),
                "tipo": tipo,
                "coef": float(b),
                "std_err": float(se),
                "t_stat": t_val,
                "p_value": p_val,
                "ci_inf": ci_low,
                "ci_sup": ci_high,
                "significativo": p_val < 0.05,
            }
        )

    df_coeficientes = pd.DataFrame(filas_coef)
    df_vif = _calcular_vif(x_mat, x_columns)
    df_diagnosticos = pd.DataFrame({"ajustado": ajustados, "residuo": residuos})
    df_loess = _calcular_loess(ajustados, residuos)
    df_qq = _calcular_qq(residuos)

    rangos = {}
    for col in (
        "x_precio_unitario_base",
        "x_stock_inicio_mes",
        "x_margen_relativo",
        "x_num_presentaciones",
        "x_num_distribuidores",
    ):
        serie = limpio[col].astype(float)
        rangos[col] = {
            "min": float(serie.min()),
            "median": float(serie.median()),
            "max": float(serie.max()),
        }

    return ResultadoEntrenamiento(
        x_columns=x_columns,
        beta=beta,
        xtx_inv=xtx_inv,
        mse_resid=mse_resid,
        df_resid=df_resid,
        df_model=df_model,
        n_obs=n_obs,
        factor_duan=factor_duan,
        r2=r2,
        adj_r2=adj_r2,
        f_stat=f_stat,
        prob_f=prob_f,
        log_likelihood=log_likelihood,
        aic=aic,
        bic=bic,
        durbin_watson=durbin_watson,
        jarque_bera=jarque_bera,
        prob_jb=prob_jb,
        skew=skew,
        kurtosis=kurtosis,
        cond_no=cond_no,
        categorias=categorias,
        categoria_referencia=categoria_ref,
        locales=locales,
        local_referencia=local_ref,
        locales_nombres=locales_nombres,
        df_coeficientes=df_coeficientes,
        df_vif=df_vif,
        df_diagnosticos=df_diagnosticos,
        df_loess=df_loess,
        df_qq=df_qq,
        rangos_referencia=rangos,
    )


def _construir_vector_escenario(
    resultado: ResultadoEntrenamiento, escenario: EscenarioDemanda
) -> np.ndarray:
    """Convierte un escenario de negocio en el vector fila alineado a `resultado.x_columns`."""
    if escenario.precio_unitario <= 0:
        raise ValueError("El precio unitario debe ser mayor a 0.")
    if escenario.stock_inicio_mes <= 0:
        raise ValueError("El stock inicial debe ser mayor a 0.")
    if escenario.categoria_producto not in resultado.categorias:
        raise ValueError(f"Categoría desconocida: {escenario.categoria_producto}")
    loc_str = str(escenario.id_local).strip()
    if loc_str not in resultado.locales:
        raise ValueError(f"Local desconocido: {escenario.id_local}")

    valores: dict[str, float] = {col: 0.0 for col in resultado.x_columns}
    valores["const"] = 1.0
    valores["x_margen_relativo"] = float(escenario.margen_relativo)
    valores["x_num_presentaciones"] = float(escenario.num_presentaciones)
    valores["x_num_distribuidores"] = float(escenario.num_distribuidores)
    valores["log_precio"] = math.log(float(escenario.precio_unitario))
    valores["log_stock"] = math.log(float(escenario.stock_inicio_mes))

    cat_col = f"categoria_producto_{escenario.categoria_producto}"
    if cat_col in valores:
        valores[cat_col] = 1.0

    loc_col = f"id_local_{loc_str}"
    if loc_col in valores:
        valores[loc_col] = 1.0

    return np.array([valores[col] for col in resultado.x_columns], dtype=float)


def predecir_demanda(
    resultado: ResultadoEntrenamiento, escenario: EscenarioDemanda, alpha: float = 0.05
) -> ResultadoPrediccion:
    """Predice unidades base esperadas con corrección de Duan e intervalo de predicción."""
    x0 = _construir_vector_escenario(resultado, escenario)
    pred_log = float(x0 @ resultado.beta)
    pred_directa = math.exp(pred_log)
    pred_corregida = pred_directa * resultado.factor_duan

    se_obs = math.sqrt(resultado.mse_resid * (1.0 + float(x0 @ resultado.xtx_inv @ x0)))
    t_crit = _t_ppf(1.0 - alpha / 2.0, resultado.df_resid)
    ic_inferior = math.exp(pred_log - t_crit * se_obs)
    ic_superior = math.exp(pred_log + t_crit * se_obs)

    return ResultadoPrediccion(
        pred_log=pred_log,
        pred_directa=pred_directa,
        pred_corregida=pred_corregida,
        ic_inferior=ic_inferior,
        ic_superior=ic_superior,
        ingreso_estimado=pred_corregida * float(escenario.precio_unitario),
    )


def generar_curva_precio(
    resultado: ResultadoEntrenamiento,
    escenario_base: EscenarioDemanda,
    n_puntos: int = 29,
) -> pd.DataFrame:
    """Genera una curva precio vs. demanda esperada entre 50% y 150% del precio base."""
    factores = np.linspace(0.5, 1.5, n_puntos)
    filas = []
    for factor in factores:
        precio = max(1.0, float(escenario_base.precio_unitario) * float(factor))
        esc = EscenarioDemanda(
            categoria_producto=escenario_base.categoria_producto,
            id_local=escenario_base.id_local,
            precio_unitario=precio,
            stock_inicio_mes=escenario_base.stock_inicio_mes,
            margen_relativo=escenario_base.margen_relativo,
            num_presentaciones=escenario_base.num_presentaciones,
            num_distribuidores=escenario_base.num_distribuidores,
        )
        pred = predecir_demanda(resultado, esc)
        filas.append(
            {
                "precio": precio,
                "variacion_pct": (float(factor) - 1.0) * 100.0,
                "demanda_esperada": pred.pred_corregida,
                "ic_inferior": pred.ic_inferior,
                "ic_superior": pred.ic_superior,
                "ingreso_estimado": pred.ingreso_estimado,
            }
        )
    return pd.DataFrame(filas)


def obtener_catalogo_productos(df: pd.DataFrame) -> pd.DataFrame:
    """Extrae el registro más reciente por producto y sede para pre-cargar escenarios reales."""
    if df is None or df.empty or "sku" not in df.columns:
        return pd.DataFrame()

    trabajo = df.copy()
    trabajo["id_local"] = _normalizar_id_local(trabajo["id_local"])

    if "num_mes" in trabajo.columns:
        trabajo = trabajo.sort_values(["num_mes", "id_local", "sku"])
    elif "mes" in trabajo.columns:
        trabajo = trabajo.sort_values(["mes", "id_local", "sku"])

    catalogo = trabajo.drop_duplicates(subset=["sku", "id_local"], keep="last").copy()
    if "nombre_producto" not in catalogo.columns:
        catalogo["nombre_producto"] = catalogo["sku"]
    else:
        catalogo["nombre_producto"] = catalogo["nombre_producto"].fillna(catalogo["sku"])
    if "nombre_local" not in catalogo.columns:
        catalogo["nombre_local"] = "Local " + catalogo["id_local"]
    else:
        catalogo["nombre_local"] = catalogo["nombre_local"].fillna("Local " + catalogo["id_local"])

    catalogo["etiqueta"] = (
        catalogo["sku"].astype(str)
        + " — "
        + catalogo["nombre_producto"].astype(str)
        + " ("
        + catalogo["nombre_local"].astype(str)
        + ")"
    )
    return catalogo.sort_values(["categoria_producto", "sku", "id_local"]).reset_index(drop=True)


def interpretar_coeficientes(resultado: ResultadoEntrenamiento) -> list[dict[str, str]]:
    """Traduce los coeficientes log-log a interpretaciones claras de negocio en español."""
    interpretaciones: list[dict[str, str]] = []
    ref_cat = resultado.categoria_referencia
    ref_loc = resultado.locales_nombres.get(resultado.local_referencia, resultado.local_referencia)

    for _, row in resultado.df_coeficientes.iterrows():
        var = row["variable"]
        coef = float(row["coef"])
        p_val = float(row["p_value"])
        sig_txt = "estadísticamente significativo" if p_val < 0.05 else "sin significancia estadística al 5%"

        if var == "const":
            continue
        if var == "log_precio":
            mensaje = (
                f"Por cada **1 %** que aumenta el precio unitario, las ventas esperadas cambian en "
                f"**{coef:+.2f} %** ({sig_txt}, p = {p_val:.4f})."
            )
            impacto_corto = f"{coef:+.2f} % por cada +1 % en precio"
        elif var == "log_stock":
            mensaje = (
                f"Por cada **1 %** adicional de stock al inicio del mes, la demanda esperada varía "
                f"**{coef:+.2f} %** ({sig_txt}, p = {p_val:.4f})."
            )
            impacto_corto = f"{coef:+.2f} % por cada +1 % en stock"
        elif var == "x_margen_relativo":
            cambio_10pp = (math.exp(coef * 0.10) - 1.0) * 100.0
            mensaje = (
                f"Aumentar el margen relativo en **+10 puntos porcentuales** (ej. de 30 % a 40 %) "
                f"se asocia con una variación de **{cambio_10pp:+.1f} %** en unidades vendidas ({sig_txt})."
            )
            impacto_corto = f"{cambio_10pp:+.1f} % por cada +10 pp de margen"
        elif var == "x_num_presentaciones":
            cambio_1 = (math.exp(coef) - 1.0) * 100.0
            mensaje = (
                f"Cada **presentación adicional** del producto incrementa/reduce las ventas esperadas "
                f"en aprox. **{cambio_1:+.1f} %** ({sig_txt})."
            )
            impacto_corto = f"{cambio_1:+.1f} % por presentación extra"
        elif var == "x_num_distribuidores":
            cambio_1 = (math.exp(coef) - 1.0) * 100.0
            mensaje = (
                f"Cada **distribuidor adicional** se asocia con una variación de **{cambio_1:+.1f} %** "
                f"en demanda esperada ({sig_txt})."
            )
            impacto_corto = f"{cambio_1:+.1f} % por distribuidor extra"
        elif var.startswith("categoria_producto_"):
            cat = var.removeprefix("categoria_producto_")
            dif_pct = (math.exp(coef) - 1.0) * 100.0
            mensaje = (
                f"A igualdad de precio, stock y condiciones, **{cat}** vende aprox. "
                f"**{dif_pct:+.1f} %** frente a la categoría base **{ref_cat}** ({sig_txt})."
            )
            impacto_corto = f"{dif_pct:+.1f} % vs. {ref_cat}"
        elif var.startswith("id_local_"):
            loc = var.removeprefix("id_local_")
            nombre_loc = resultado.locales_nombres.get(loc, f"Local {loc}")
            dif_pct = (math.exp(coef) - 1.0) * 100.0
            mensaje = (
                f"**{nombre_loc}** registra aprox. **{dif_pct:+.1f} %** en unidades frente a "
                f"**{ref_loc}** manteniendo constantes el resto de variables ({sig_txt})."
            )
            impacto_corto = f"{dif_pct:+.1f} % vs. {ref_loc}"
        else:
            continue

        interpretaciones.append(
            {
                "variable": var,
                "etiqueta": row["etiqueta"],
                "impacto_corto": impacto_corto,
                "mensaje": mensaje,
                "significativo": "Sí" if p_val < 0.05 else "No",
            }
        )

    return interpretaciones


def formatear_resumen_ols(resultado: ResultadoEntrenamiento) -> str:
    """Genera un resumen tabular estilo statsmodels OLS para consulta técnica."""
    cabecera = [
        "                            OLS Regression Results                            ",
        "==============================================================================",
        f"Dep. Variable:   ln(y_unidades_vendidas)   R-squared:              {resultado.r2:10.3f}",
        f"Model:                              OLS    Adj. R-squared:         {resultado.adj_r2:10.3f}",
        f"Method:                   Least Squares    F-statistic:            {resultado.f_stat:10.1f}",
        f"No. Observations:            {resultado.n_obs:10d}    Prob (F-statistic):     {resultado.prob_f:10.2e}",
        f"Df Residuals:                {resultado.df_resid:10d}    Log-Likelihood:         {resultado.log_likelihood:10.4f}",
        f"Df Model:                    {resultado.df_model:10d}    AIC:                    {resultado.aic:10.3f}",
        f"Factor de Duan:              {resultado.factor_duan:10.6f}    BIC:                    {resultado.bic:10.2f}",
        "==============================================================================",
        f"{'Variable':<34} {'coef':>9} {'std err':>9} {'t':>9} {'P>|t|':>8} {'[0.025':>9} {'0.975]':>9}",
        "------------------------------------------------------------------------------",
    ]
    cuerpo = []
    for _, row in resultado.df_coeficientes.iterrows():
        cuerpo.append(
            f"{row['variable']:<34} {row['coef']:9.4f} {row['std_err']:9.4f} "
            f"{row['t_stat']:9.3f} {row['p_value']:8.3f} {row['ci_inf']:9.4f} {row['ci_sup']:9.4f}"
        )
    pie = [
        "==============================================================================",
        f"Durbin-Watson: {resultado.durbin_watson:8.3f}   Jarque-Bera (JB): {resultado.jarque_bera:8.3f}   "
        f"Prob(JB): {resultado.prob_jb:8.4f}",
        f"Skew:          {resultado.skew:8.3f}   Kurtosis:         {resultado.kurtosis:8.3f}   "
        f"Cond. No.: {resultado.cond_no:7.1f}",
        "==============================================================================",
    ]
    return "\n".join(cabecera + cuerpo + pie)
