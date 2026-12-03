"""Vista administrativa para entrenamiento, interpretación y simulación del modelo de demanda."""

from __future__ import annotations

import hashlib
from pathlib import Path

import altair as alt
import pandas as pd
import streamlit as st

from utils.db import SQL_DATOS_MODELO, try_run_query
from utils.modelo_demanda import (
    EscenarioDemanda,
    ResultadoEntrenamiento,
    ResultadoPrediccion,
    entrenar_modelo_demanda,
    formatear_resumen_ols,
    generar_curva_precio,
    interpretar_coeficientes,
    obtener_catalogo_productos,
    predecir_demanda,
    validar_dataset,
)

RUTA_CSV_LOCAL = Path(__file__).resolve().parent.parent / "datos_modelo_a_ferreteria.csv"
COLOR_PRIMARIO = "#d8ac00"
COLOR_SECUNDARIO = "#3e77b6"


def _calcular_hash_df(df: pd.DataFrame) -> str:
    """Genera una huella determinística para cachear el modelo entrenado."""
    hash_vals = pd.util.hash_pandas_object(df, index=True).to_numpy().tobytes()
    cols = "|".join(map(str, df.columns)).encode("utf-8")
    return hashlib.sha256(cols + hash_vals).hexdigest()


@st.cache_resource(show_spinner="Entrenando modelo de regresión...")
def _obtener_modelo_cacheado(cache_key: str, _df: pd.DataFrame) -> ResultadoEntrenamiento:
    """Entrena y cachea el resultado OLS según el contenido del DataFrame."""
    del cache_key
    return entrenar_modelo_demanda(_df)


def _cargar_datos_fuente(modo_fuente: str, archivo_subido) -> tuple[pd.DataFrame | None, str, str | None]:
    """Obtiene el DataFrame desde PostgreSQL, CSV local o archivo cargado por el usuario."""
    if modo_fuente == "Subir archivo CSV":
        if archivo_subido is not None:
            return pd.read_csv(archivo_subido), f"CSV cargado ({archivo_subido.name})", None
        if RUTA_CSV_LOCAL.exists():
            return (
                pd.read_csv(RUTA_CSV_LOCAL),
                f"CSV local ({RUTA_CSV_LOCAL.name})",
                "No subiste un archivo; se cargó el CSV local del proyecto.",
            )
        return None, "", "Sube un archivo CSV con las columnas requeridas para entrenar el modelo."

    if modo_fuente == "Solo PostgreSQL (v_datos_modelo_a)":
        df_db, err_db = try_run_query(SQL_DATOS_MODELO)
        if df_db is not None and not df_db.empty:
            return df_db, "PostgreSQL (v_datos_modelo_a)", None
        return None, "", err_db or "La consulta `v_datos_modelo_a` devolvió 0 filas."

    # Modo automático: intenta PostgreSQL y respalda con CSV local si la vista aún no existe
    df_db, err_db = try_run_query(SQL_DATOS_MODELO)
    if df_db is not None and not df_db.empty:
        return df_db, "PostgreSQL (v_datos_modelo_a)", None

    if RUTA_CSV_LOCAL.exists():
        aviso = (
            f"Usando respaldo local `{RUTA_CSV_LOCAL.name}` mientras `v_datos_modelo_a` "
            "no esté disponible en PostgreSQL."
        )
        return pd.read_csv(RUTA_CSV_LOCAL), f"CSV local ({RUTA_CSV_LOCAL.name})", aviso

    return None, "", err_db or "No se encontró fuente de datos disponible."


def _render_kpis_modelo(resultado: ResultadoEntrenamiento) -> None:
    """Muestra los indicadores ejecutivos clave del ajuste del modelo."""
    fila_precio = resultado.df_coeficientes.loc[
        resultado.df_coeficientes["variable"] == "log_precio", "coef"
    ]
    elasticidad_precio = float(fila_precio.iloc[0]) if not fila_precio.empty else 0.0

    c1, c2, c3, c4 = st.columns(4)
    c1.metric(
        "Precisión del modelo (R²)",
        f"{resultado.r2 * 100:.1f} %",
        delta=f"R² ajustado: {resultado.adj_r2 * 100:.1f} %",
        delta_color="off",
    )
    c2.metric(
        "Elasticidad al precio",
        f"{elasticidad_precio:.2f}",
        delta="Demanda elástica" if abs(elasticidad_precio) >= 1 else "Demanda inelástica",
        delta_color="off",
    )
    c3.metric(
        "Factor de Duan",
        f"{resultado.factor_duan:.4f}",
        delta="Corrección log → unidades reales",
        delta_color="off",
    )
    c4.metric(
        "Observaciones (N)",
        f"{resultado.n_obs}",
        delta=f"{len(resultado.categorias)} categorías · {len(resultado.locales)} sedes",
        delta_color="off",
    )


def _render_tarjetas_prediccion(
    pred: ResultadoPrediccion,
    escenario: EscenarioDemanda,
    pred_referencia: ResultadoPrediccion | None = None,
    ventas_reales_ultimo_mes: float | None = None,
    stock_minimo: float | None = None,
) -> None:
    """Renderiza el resultado de predicción y alertas operativas."""
    delta_txt = None
    if pred_referencia is not None and pred_referencia.pred_corregida > 0:
        dif = pred.pred_corregida - pred_referencia.pred_corregida
        dif_pct = (dif / pred_referencia.pred_corregida) * 100.0
        delta_txt = f"{dif:+.2f} uds ({dif_pct:+.1f} %) vs. base"

    st.metric(
        "Ventas esperadas (corregida Duan)",
        f"{pred.pred_corregida:.2f} unidades base",
        delta=delta_txt,
    )

    m1, m2 = st.columns(2)
    m1.metric(
        "Rango esperado al 95 %",
        f"{pred.ic_inferior:.2f} – {pred.ic_superior:.2f} uds",
    )
    m2.metric(
        "Ingreso bruto estimado",
        f"${pred.ingreso_estimado:,.0f}",
    )

    detalles = (
        f"Escala log(Y): `{pred.pred_log:.4f}` · Estimación directa exp(log): "
        f"`{pred.pred_directa:.2f} uds`"
    )
    if ventas_reales_ultimo_mes is not None:
        detalles += f" · Venta real último mes: `{ventas_reales_ultimo_mes:.2f} uds`"
    st.caption(detalles)

    if stock_minimo is not None and escenario.stock_inicio_mes < stock_minimo:
        st.warning(
            f"El stock inicial ({escenario.stock_inicio_mes:,.0f}) está por debajo del stock mínimo "
            f"de referencia ({stock_minimo:,.0f})."
        )
    if pred.pred_corregida > escenario.stock_inicio_mes:
        st.error(
            "La demanda esperada supera el stock inicial ingresado; conviene planificar reposición."
        )


def _render_curva_sensibilidad(
    resultado: ResultadoEntrenamiento,
    escenario: EscenarioDemanda,
    pred: ResultadoPrediccion,
) -> None:
    """Dibuja la curva interactiva precio vs. demanda esperada e intervalo al 95%."""
    curva_df = generar_curva_precio(resultado, escenario)
    punto_df = pd.DataFrame(
        [
            {
                "precio": escenario.precio_unitario,
                "demanda_esperada": pred.pred_corregida,
                "ic_inferior": pred.ic_inferior,
                "ic_superior": pred.ic_superior,
                "ingreso_estimado": pred.ingreso_estimado,
            }
        ]
    )

    banda = (
        alt.Chart(curva_df)
        .mark_area(opacity=0.18, color=COLOR_SECUNDARIO)
        .encode(
            x=alt.X("precio:Q", title="Precio unitario base ($)", axis=alt.Axis(format=",.0f")),
            y=alt.Y("ic_inferior:Q", title="Unidades esperadas"),
            y2="ic_superior:Q",
        )
    )
    linea = (
        alt.Chart(curva_df)
        .mark_line(color=COLOR_SECUNDARIO, strokeWidth=2.5)
        .encode(
            x="precio:Q",
            y="demanda_esperada:Q",
            tooltip=[
                alt.Tooltip("precio:Q", title="Precio ($)", format=",.0f"),
                alt.Tooltip("variacion_pct:Q", title="Variación (%)", format="+.1f"),
                alt.Tooltip("demanda_esperada:Q", title="Demanda esperada", format=".2f"),
                alt.Tooltip("ic_inferior:Q", title="IC 95% inf.", format=".2f"),
                alt.Tooltip("ic_superior:Q", title="IC 95% sup.", format=".2f"),
                alt.Tooltip("ingreso_estimado:Q", title="Ingreso est. ($)", format=",.0f"),
            ],
        )
    )
    punto = (
        alt.Chart(punto_df)
        .mark_point(color=COLOR_PRIMARIO, size=160, filled=True, stroke="#111827", strokeWidth=1.5)
        .encode(
            x="precio:Q",
            y="demanda_esperada:Q",
            tooltip=[
                alt.Tooltip("precio:Q", title="Precio seleccionado ($)", format=",.0f"),
                alt.Tooltip("demanda_esperada:Q", title="Demanda esperada", format=".2f"),
                alt.Tooltip("ingreso_estimado:Q", title="Ingreso est. ($)", format=",.0f"),
            ],
        )
    )

    st.altair_chart(
        (banda + linea + punto).properties(
            height=340,
            title="Sensibilidad de la demanda ante cambios de precio (banda al 95 %)",
        ).interactive(),
        use_container_width=True,
    )


def _render_simulador(resultado: ResultadoEntrenamiento, df_datos: pd.DataFrame) -> None:
    """Renderiza el simulador interactivo en modo producto real o escenario manual."""
    catalogo = obtener_catalogo_productos(df_datos)
    modos = ["Desde producto real", "Escenario personalizado"] if not catalogo.empty else ["Escenario personalizado"]
    modo = st.radio("Modo de simulación", modos, horizontal=True)

    col_izq, col_der = st.columns([1.05, 1.15], gap="large")
    pred_base_real: ResultadoPrediccion | None = None
    ventas_ultimo_mes: float | None = None
    stock_minimo: float | None = None

    if modo == "Desde producto real":
        with col_izq:
            etiqueta_sel = st.selectbox(
                "Producto y sede (último mes disponible)",
                options=catalogo["etiqueta"].tolist(),
            )
            fila = catalogo.loc[catalogo["etiqueta"] == etiqueta_sel].iloc[0]
            clave_prod = f"{fila['sku']}_{fila['id_local']}"

            precio_real = float(fila["x_precio_unitario_base"])
            stock_real = float(fila["x_stock_inicio_mes"])
            margen_real_pct = float(fila["x_margen_relativo"]) * 100.0
            pres_real = int(round(float(fila["x_num_presentaciones"])))
            dist_real = int(round(float(fila["x_num_distribuidores"])))
            ventas_ultimo_mes = float(fila["y_unidades_vendidas"])
            if "x_stock_minimo" in fila and pd.notna(fila["x_stock_minimo"]):
                stock_minimo = float(fila["x_stock_minimo"])

            mes_txt = f" ({fila['mes']})" if "mes" in fila and pd.notna(fila["mes"]) else ""
            st.info(
                f"**Categoría:** {fila['categoria_producto']} · **Sede:** {fila['nombre_local']}  \n"
                f"**Último mes{mes_txt}:** {ventas_ultimo_mes:.2f} uds vendidas · "
                f"Precio base `${precio_real:,.0f}` · Stock inicial `{stock_real:,.0f}`"
            )

            escenario_original = EscenarioDemanda(
                categoria_producto=str(fila["categoria_producto"]),
                id_local=str(fila["id_local"]),
                precio_unitario=precio_real,
                stock_inicio_mes=stock_real,
                margen_relativo=margen_real_pct / 100.0,
                num_presentaciones=pres_real,
                num_distribuidores=dist_real,
            )
            pred_base_real = predecir_demanda(resultado, escenario_original)

            ajuste_precio_pct = st.slider(
                "Ajuste de precio (%)",
                min_value=-50,
                max_value=50,
                value=0,
                step=1,
                key=f"ajuste_precio_{clave_prod}",
                help="Simula cuánto cambia la demanda al subir o bajar el precio actual.",
            )
            precio_sim = max(1.0, precio_real * (1.0 + ajuste_precio_pct / 100.0))
            st.caption(f"Precio simulado: **${precio_sim:,.0f}** (base: ${precio_real:,.0f})")

            c_a, c_b = st.columns(2)
            stock_sim = c_a.number_input(
                "Stock inicio de mes",
                min_value=1.0,
                value=stock_real,
                step=10.0,
                key=f"stock_{clave_prod}",
            )
            margen_pct = c_b.slider(
                "Margen relativo (%)",
                min_value=1.0,
                max_value=90.0,
                value=min(90.0, max(1.0, round(margen_real_pct, 1))),
                step=0.5,
                key=f"margen_{clave_prod}",
            )
            c_c, c_d = st.columns(2)
            num_pres = c_c.number_input(
                "N.º de presentaciones",
                min_value=1,
                max_value=20,
                value=max(1, pres_real),
                step=1,
                key=f"pres_{clave_prod}",
            )
            num_dist = c_d.number_input(
                "N.º de distribuidores",
                min_value=1,
                max_value=20,
                value=max(1, dist_real),
                step=1,
                key=f"dist_{clave_prod}",
            )

            escenario = EscenarioDemanda(
                categoria_producto=str(fila["categoria_producto"]),
                id_local=str(fila["id_local"]),
                precio_unitario=precio_sim,
                stock_inicio_mes=float(stock_sim),
                margen_relativo=float(margen_pct) / 100.0,
                num_presentaciones=int(num_pres),
                num_distribuidores=int(num_dist),
            )
    else:
        with col_izq:
            idx_cat = resultado.categorias.index("Pinturas") if "Pinturas" in resultado.categorias else 0
            c_1, c_2 = st.columns(2)
            categoria_sel = c_1.selectbox(
                "Categoría de producto",
                options=resultado.categorias,
                index=idx_cat,
            )
            local_sel = c_2.selectbox(
                "Sede / Local",
                options=resultado.locales,
                format_func=lambda loc: f"{loc} — {resultado.locales_nombres.get(loc, loc)}",
            )

            r_precio = resultado.rangos_referencia["x_precio_unitario_base"]
            r_stock = resultado.rangos_referencia["x_stock_inicio_mes"]
            precio_default = 70000.0 if r_precio["min"] <= 70000.0 <= r_precio["max"] * 2 else r_precio["median"]
            stock_default = 250.0 if r_stock["min"] <= 250.0 <= r_stock["max"] * 2 else r_stock["median"]

            c_3, c_4 = st.columns(2)
            precio_sim = c_3.number_input(
                "Precio unitario base ($)",
                min_value=1.0,
                value=float(round(precio_default, 2)),
                step=1000.0,
            )
            stock_sim = c_4.number_input(
                "Stock inicio de mes",
                min_value=1.0,
                value=float(round(stock_default, 1)),
                step=10.0,
            )
            margen_pct = st.slider(
                "Margen relativo (%)",
                min_value=1.0,
                max_value=90.0,
                value=30.0,
                step=0.5,
            )
            c_5, c_6 = st.columns(2)
            num_pres = c_5.number_input("N.º de presentaciones", min_value=1, max_value=20, value=3, step=1)
            num_dist = c_6.number_input("N.º de distribuidores", min_value=1, max_value=20, value=3, step=1)

            escenario = EscenarioDemanda(
                categoria_producto=categoria_sel,
                id_local=local_sel,
                precio_unitario=float(precio_sim),
                stock_inicio_mes=float(stock_sim),
                margen_relativo=float(margen_pct) / 100.0,
                num_presentaciones=int(num_pres),
                num_distribuidores=int(num_dist),
            )

    pred = predecir_demanda(resultado, escenario)

    with col_der:
        st.subheader("Resultado de la predicción")
        _render_tarjetas_prediccion(
            pred=pred,
            escenario=escenario,
            pred_referencia=pred_base_real,
            ventas_reales_ultimo_mes=ventas_ultimo_mes,
            stock_minimo=stock_minimo,
        )

    st.divider()
    _render_curva_sensibilidad(resultado, escenario, pred)


def _render_resultados(resultado: ResultadoEntrenamiento) -> None:
    """Muestra la interpretación visual y en lenguaje de negocio de los coeficientes."""
    df_plot = resultado.df_coeficientes[resultado.df_coeficientes["variable"] != "const"].copy()
    df_plot["direccion"] = df_plot["coef"].apply(lambda v: "Efecto positivo" if v >= 0 else "Efecto negativo")
    df_plot["abs_coef"] = df_plot["coef"].abs()

    barras = (
        alt.Chart(df_plot)
        .mark_bar()
        .encode(
            x=alt.X("coef:Q", title="Coeficiente estimado (escala logarítmica)"),
            y=alt.Y("etiqueta:N", sort=alt.EncodingSortField(field="abs_coef", order="descending"), title="Variable"),
            color=alt.Color(
                "direccion:N",
                scale=alt.Scale(
                    domain=["Efecto positivo", "Efecto negativo"],
                    range=[COLOR_SECUNDARIO, COLOR_PRIMARIO],
                ),
                legend=alt.Legend(title="Dirección del efecto"),
            ),
            tooltip=[
                alt.Tooltip("etiqueta:N", title="Factor"),
                alt.Tooltip("tipo:N", title="Tipo"),
                alt.Tooltip("coef:Q", title="Coeficiente", format=".4f"),
                alt.Tooltip("std_err:Q", title="Error Est.", format=".4f"),
                alt.Tooltip("p_value:Q", title="Valor p", format=".4f"),
            ],
        )
    )
    regla_cero = alt.Chart(pd.DataFrame({"x": [0]})).mark_rule(color="#6b7280", strokeDash=[4, 4]).encode(x="x:Q")
    st.altair_chart(
        (barras + regla_cero).properties(height=360, title="Impacto relativo de cada variable sobre ln(Ventas)"),
        use_container_width=True,
    )

    col_interp, col_tabla = st.columns([1.15, 1.0], gap="large")
    with col_interp:
        st.subheader("Interpretación práctica")
        ref_loc = resultado.locales_nombres.get(resultado.local_referencia, resultado.local_referencia)
        st.caption(
            f"Referencia base de las variables dummy: categoría **{resultado.categoria_referencia}** "
            f"y sede **{ref_loc}**."
        )
        for item in interpretar_coeficientes(resultado):
            st.markdown(f"- {item['mensaje']}")

    with col_tabla:
        st.subheader("Tabla de coeficientes")
        df_vista = resultado.df_coeficientes[
            ["etiqueta", "tipo", "coef", "std_err", "p_value", "significativo"]
        ].rename(
            columns={
                "etiqueta": "Variable",
                "tipo": "Tipo",
                "coef": "Coeficiente",
                "std_err": "Error Est.",
                "p_value": "Valor p",
                "significativo": "Significativo (5%)",
            }
        )
        st.dataframe(
            df_vista,
            column_config={
                "Coeficiente": st.column_config.NumberColumn(format="%.4f"),
                "Error Est.": st.column_config.NumberColumn(format="%.4f"),
                "Valor p": st.column_config.NumberColumn(format="%.4f"),
            },
            use_container_width=True,
            hide_index=True,
        )


def _render_diagnosticos(resultado: ResultadoEntrenamiento) -> None:
    """Muestra VIF, gráficos diagnósticos interactivos y resumen técnico OLS."""
    st.subheader("Factor de Inflación de la Varianza (VIF)")
    st.caption("Valores VIF < 5 indican ausencia de multicolinealidad preocupante entre variables.")
    st.dataframe(
        resultado.df_vif[["Descripción", "Variable", "VIF", "Estado"]],
        column_config={"VIF": st.column_config.NumberColumn(format="%.4f")},
        use_container_width=True,
        hide_index=True,
    )

    col_g1, col_g2 = st.columns(2, gap="medium")

    with col_g1:
        pts_res = (
            alt.Chart(resultado.df_diagnosticos)
            .mark_circle(size=55, opacity=0.72, color=COLOR_SECUNDARIO)
            .encode(
                x=alt.X("ajustado:Q", title="Valores ajustados ŷ = ln(Ŷ)"),
                y=alt.Y("residuo:Q", title="Residuos e = y - ŷ"),
                tooltip=[
                    alt.Tooltip("ajustado:Q", title="Ajustado", format=".4f"),
                    alt.Tooltip("residuo:Q", title="Residuo", format=".4f"),
                ],
            )
        )
        cero = alt.Chart(pd.DataFrame({"y": [0.0]})).mark_rule(color="#dc2626", strokeDash=[5, 5]).encode(y="y:Q")
        loess = (
            alt.Chart(resultado.df_loess)
            .mark_line(color=COLOR_PRIMARIO, strokeWidth=2.5)
            .encode(x="ajustado:Q", y="loess:Q")
        )
        st.altair_chart(
            (pts_res + cero + loess).properties(
                height=330, title="Residuos vs. Valores Ajustados (con tendencia LOESS)"
            ),
            use_container_width=True,
        )

    with col_g2:
        q_min = float(resultado.df_qq["cuantil_teorico"].min())
        q_max = float(resultado.df_qq["cuantil_teorico"].max())
        diag_ref = pd.DataFrame({"x": [q_min, q_max], "y": [q_min, q_max]})

        pts_qq = (
            alt.Chart(resultado.df_qq)
            .mark_circle(size=55, opacity=0.75, color="#2ca02c")
            .encode(
                x=alt.X("cuantil_teorico:Q", title="Cuantiles teóricos Normal(0, 1)"),
                y=alt.Y("cuantil_muestral:Q", title="Cuantiles muestrales estandarizados"),
                tooltip=[
                    alt.Tooltip("cuantil_teorico:Q", title="Teórico", format=".3f"),
                    alt.Tooltip("cuantil_muestral:Q", title="Muestral", format=".3f"),
                ],
            )
        )
        linea_45 = (
            alt.Chart(diag_ref)
            .mark_line(color="#dc2626", strokeDash=[5, 5], strokeWidth=1.8)
            .encode(x="x:Q", y="y:Q")
        )
        st.altair_chart(
            (pts_qq + linea_45).properties(height=330, title="Gráfico Q-Q Normal de los Residuos"),
            use_container_width=True,
        )

    d1, d2, d3, d4 = st.columns(4)
    d1.metric("Estadístico F", f"{resultado.f_stat:,.1f}", delta=f"p = {resultado.prob_f:.2e}", delta_color="off")
    d2.metric("Durbin-Watson", f"{resultado.durbin_watson:.3f}", delta="Cercano a 2.0 es ideal", delta_color="off")
    d3.metric("Jarque-Bera", f"{resultado.jarque_bera:.3f}", delta=f"Prob(JB) = {resultado.prob_jb:.4f}", delta_color="off")
    d4.metric("AIC / BIC", f"{resultado.aic:.1f} / {resultado.bic:.1f}", delta=f"Cond. No. = {resultado.cond_no:.1f}", delta_color="off")

    with st.expander("Ver resumen técnico completo (tabla OLS)"):
        st.code(formatear_resumen_ols(resultado), language="text")


# --- Flujo principal de la página ---
if st.session_state.get("nivel_admin") != "A":
    st.error("Esta sección está restringida a usuarios administradores.")
    st.stop()

st.header("🔮 Predicción de Demanda (Modelo de Regresión Log-Log)")
st.write(
    "Estima las unidades base esperadas por producto y sede a partir de precio, stock inicial, "
    "margen y estructura comercial."
)

with st.expander("⚙️ Fuente de datos del modelo", expanded=False):
    modo_fuente = st.radio(
        "Origen de datos",
        options=[
            "Automático (PostgreSQL con respaldo CSV)",
            "Subir archivo CSV",
            "Solo PostgreSQL (v_datos_modelo_a)",
        ],
        horizontal=True,
    )
    archivo_subido = None
    if modo_fuente == "Subir archivo CSV":
        archivo_subido = st.file_uploader(
            "Selecciona un archivo CSV con el esquema del modelo",
            type=["csv"],
        )

df_raw, nombre_fuente, aviso_fuente = _cargar_datos_fuente(modo_fuente, archivo_subido)

if df_raw is None:
    st.error(aviso_fuente or "No fue posible cargar los datos del modelo.")
    st.stop()

if aviso_fuente:
    st.info(f"**Fuente activa:** {nombre_fuente}. {aviso_fuente}")
else:
    st.caption(f"**Fuente activa:** {nombre_fuente}")

try:
    df_validado = validar_dataset(df_raw)
    resultado = _obtener_modelo_cacheado(_calcular_hash_df(df_validado), df_validado)
except ValueError as err:
    st.error(f"Los datos cargados no cumplen con el formato esperado: {err}")
    st.stop()

_render_kpis_modelo(resultado)
st.divider()

tab_sim, tab_res, tab_diag = st.tabs(
    ["🎯 Simulador de Demanda", "📈 Resultados e Interpretación", "🔬 Diagnósticos Estadísticos"]
)

with tab_sim:
    _render_simulador(resultado, df_validado)

with tab_res:
    _render_resultados(resultado)

with tab_diag:
    _render_diagnosticos(resultado)
