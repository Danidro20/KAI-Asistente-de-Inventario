from datetime import date
import streamlit as st
from utils.catalogo_importador import (
    confirmar_emparejamiento,
    importar_catalogo,
    leer_catalogo_xlsx,
    sugerir_emparejamientos)
from utils.db import get_connection, run_query

st.header("📚 Catálogos de Distribuidores")

# =====================================================================
# 1. BUSCADOR DE PRODUCTOS, PRECIOS Y CONTACTO DEL PROVEEDOR (Todos)
# =====================================================================
st.subheader("🔍 Buscar producto en catálogos")

col_busq, col_dist = st.columns([3, 2])

with col_busq:
    termino = st.text_input(
        "Buscar producto, presentación, marca o SKU",
        placeholder="Ej. vinilo blanco, cable 12, rollo...",
    )

with col_dist:
    df_dists = run_query(
        "SELECT nit, razon_social FROM distribuidor WHERE nit <> 'SIN-NIT' ORDER BY razon_social;"
    )
    opciones_dist = {"Todos los distribuidores": None}
    for _, row in df_dists.iterrows():
        opciones_dist[row["razon_social"]] = row["nit"]

    dist_seleccionado = st.selectbox("Filtrar por distribuidor", list(opciones_dist.keys()))
    nit_filtro = opciones_dist[dist_seleccionado]

# Consulta que cruza el precio vigente con el producto interno (si está emparejado)
# y los datos de contacto de los proveedores asociados a ese distribuidor
query = """
    SELECT
        v.nombre_catalogo   AS "Producto en Catálogo",
        v.presentacion      AS "Presentación",
        ci.marca            AS "Marca",
        v.precio            AS "Precio Vigente",
        v.fecha_vigencia    AS "Vigencia",
        v.distribuidor      AS "Distribuidor",
        COALESCE(p.nombre_producto || ' (' || v.sku || ')', 'Sin emparejar') AS "Producto Interno",
        COALESCE(
            STRING_AGG(
                pr.nombre || ' ' || pr.apellido || ' (' || pr.rol || ' - Tel: ' || pr.celular || ')',
                ' | '
            ),
            'Sin contacto registrado'
        ) AS "Contacto / Proveedor"
    FROM v_catalogo_vigente v
    JOIN catalogo_item ci ON ci.id_item = v.id_item
    LEFT JOIN producto p  ON p.sku = v.sku
    LEFT JOIN proveedor pr ON pr.nit_empresa = ci.nit_empresa
    WHERE (
        :termino = ''
        OR v.nombre_catalogo ILIKE :patron
        OR v.presentacion ILIKE :patron
        OR COALESCE(ci.marca, '') ILIKE :patron
        OR COALESCE(v.sku, '') ILIKE :patron
        OR COALESCE(p.nombre_producto, '') ILIKE :patron
    )
    AND (:nit IS NULL OR ci.nit_empresa = :nit)
    GROUP BY
        v.id_item, v.nombre_catalogo, v.presentacion, ci.marca,
        v.precio, v.fecha_vigencia, v.distribuidor, v.sku, p.nombre_producto
    ORDER BY v.precio ASC, v.nombre_catalogo ASC;
"""

patron = f"%{termino.strip()}%"
df_resultados = run_query(
    query,
    params={"termino": termino.strip(), "patron": patron, "nit": nit_filtro},
)

if df_resultados.empty:
    st.info("No se encontraron coincidencias en los catálogos con esos filtros.")
else:
    st.caption(f"Mostrando **{len(df_resultados)}** resultado(s) ordenados de menor a mayor precio:")
    st.dataframe(
        df_resultados,
        use_container_width=True,
        hide_index=True,
        column_config={
            "Precio Vigente": st.column_config.NumberColumn(
                "Precio Vigente",
                format="$ %,.0f",
            ),
            "Vigencia": st.column_config.DateColumn(
                "Vigencia",
                format="YYYY-MM-DD",
            ),
        },
    )

# =====================================================================
# 2. MÓDULO PARA SUBIR CATÁLOGOS (.XLSX) — SOLO ADMINISTRADOR ('A')
# =====================================================================
if st.session_state.get("nivel_admin") == "A":
    st.divider()
    st.subheader("📤 Cargar / Actualizar Catálogo (Solo Administrador)")

    df_dists = run_query(
        "SELECT nit, razon_social FROM distribuidor WHERE nit <> 'SIN-NIT' ORDER BY razon_social;"
    )

    if df_dists.empty:
        st.warning("Primero registra al menos un distribuidor.")
    else:
        with st.container(border=True):
            col1, col2, col3 = st.columns([2, 2, 1])

            with col1:
                dist_carga = st.selectbox(
                    "Distribuidor del catálogo",
                    df_dists["razon_social"].tolist(),
                    key="dist_upload",
                )
                nit_carga = df_dists.loc[df_dists["razon_social"] == dist_carga, "nit"].iloc[0]

            with col2:
                fecha_vigencia = st.date_input("Fecha de vigencia", value=date.today())

            with col3:
                hoja_texto = st.text_input("Hoja", value="0", help="Número de hoja (0, 1...) o nombre exacto")

            archivo_xlsx = st.file_uploader(
                "Selecciona el archivo Excel (.xlsx)",
                type=["xlsx"],
            )

            if st.button(
                "Procesar y guardar catálogo",
                type="primary",
                disabled=(archivo_xlsx is None),
            ):
                hoja = int(hoja_texto) if hoja_texto.strip().isdigit() else hoja_texto.strip()
                raw_conn = get_connection().engine.raw_connection()
                try:
                    with st.spinner("Leyendo archivo y actualizando precios..."):
                        df_cat = leer_catalogo_xlsx(archivo_xlsx, hoja=hoja)
                        resumen = importar_catalogo(raw_conn, nit_carga, df_cat, fecha=fecha_vigencia)
                    st.session_state["ultimo_resumen_catalogo"] = resumen
                    st.success(
                        f"Listo: {resumen['filas']} filas válidas · "
                        f"{resumen['items_nuevos']} ítems nuevos · "
                        f"{resumen['precios_sin_cambio']} sin cambio · "
                        f"{len(resumen['precios_cambiados'])} con cambio de precio."
                    )
                except Exception as e:
                    raw_conn.rollback()
                    st.error(f"Error al procesar el catálogo: {e}")
                finally:
                    raw_conn.close()

        resumen_guardado = st.session_state.get("ultimo_resumen_catalogo")
        if resumen_guardado and resumen_guardado["precios_cambiados"]:
            with st.expander("Ver variaciones de precio detectadas"):
                for nombre_p, antes, ahora in resumen_guardado["precios_cambiados"]:
                    pct = ((ahora - antes) / antes) * 100 if antes else 0
                    st.write(f"- **{nombre_p}**: ${antes:,.0f} → ${ahora:,.0f} ({pct:+.1f}%)")

        # Emparejar ítems pendientes de SKU para ese distribuidor
        st.subheader("🔗 Emparejar ítems sin SKU")
        raw_conn_match = get_connection().engine.raw_connection()
        try:
            pendientes = sugerir_emparejamientos(raw_conn_match, nit_carga, max_candidatos=3)
        finally:
            raw_conn_match.close()

        if not pendientes:
            st.info("Este distribuidor no tiene ítems pendientes por emparejar con SKU.")
        else:
            st.caption(f"Ítems pendientes en este distribuidor: **{len(pendientes)}**")
            for item in pendientes:
                etiqueta_item = f"{item['nombre']} [{item['presentacion'] or 'sin presentación'}]"
                with st.expander(etiqueta_item):
                    opciones_sku = {
                        f"{sku} · {nom} ({pts}% coincidencia)": sku
                        for sku, nom, pts in item["candidatos"]
                    }
                    if not opciones_sku:
                        st.write("No hay candidatos sugeridos todavía.")
                        continue
                    seleccion = st.selectbox(
                        "SKU sugerido",
                        list(opciones_sku.keys()),
                        key=f"sel_sku_{item['id_item']}",
                    )
                    if st.button("Confirmar emparejamiento", key=f"btn_sku_{item['id_item']}"):
                        raw_conn_upd = get_connection().engine.raw_connection()
                        try:
                            confirmar_emparejamiento(raw_conn_upd, item["id_item"], opciones_sku[seleccion])
                            st.success("Emparejado correctamente.")
                            st.rerun()
                        except Exception as e:
                            raw_conn_upd.rollback()
                            st.error(f"No se pudo emparejar: {e}")
                        finally:
                            raw_conn_upd.close()