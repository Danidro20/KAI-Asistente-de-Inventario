from datetime import date
import streamlit as st
from sqlalchemy import text
from utils.db import get_connection, run_query

st.header("💵 Cierre Diario de Caja")

es_admin = st.session_state.get("nivel_admin") == "A"
id_trabajador_sesion = st.session_state.get("id_persona")

locales_df = run_query("SELECT id_local, nombre_local FROM local ORDER BY id_local;")

if locales_df.empty:
    st.warning("No hay locales registrados en la base de datos.")
    st.stop()

idx_local = 0
if st.session_state.get("id_local") in locales_df["id_local"].values:
    idx_local = int(locales_df.index[locales_df["id_local"] == st.session_state["id_local"]][0])

col_l, col_f = st.columns(2)
with col_l:
    id_local_sel = st.selectbox(
        "Local",
        options=locales_df["id_local"].tolist(),
        index=idx_local,
        format_func=lambda x: locales_df.loc[locales_df["id_local"] == x, "nombre_local"].iloc[0],
    )
with col_f:
    fecha_sel = st.date_input("Fecha a cerrar / consultar", value=date.today())

# Verificar si ese local y fecha ya tienen cierre
cierre_existente = run_query(
    """
    SELECT id_cierre, fecha, id_trabajador, efectivo_contado, diferencia, nota, fecha_cierre
    FROM cierre_diario
    WHERE id_local = :loc AND fecha = :fec;
    """,
    params={"loc": int(id_local_sel), "fec": fecha_sel},
)

# =====================================================================
# 1. TEÓRICO DEL DÍA (SOLO ADMINISTRADOR 'A')
# =====================================================================
if es_admin:
    st.subheader("📊 Teórico calculado por el sistema")

    teorico_df = run_query(
        """
        SELECT
            COALESCE(SUM(ingreso), 0)  AS ingresos_netos,
            COALESCE(SUM(utilidad), 0) AS utilidad_bruta,
            COALESCE(SUM(ingreso) FILTER (WHERE medio_pago = 'EFECTIVO'), 0)      AS en_efectivo,
            COALESCE(SUM(ingreso) FILTER (WHERE medio_pago = 'TRANSFERENCIA'), 0) AS en_transferencia,
            COALESCE(SUM(ingreso) FILTER (WHERE medio_pago = 'TARJETA'), 0)       AS en_tarjeta,
            COALESCE(SUM(ingreso) FILTER (WHERE medio_pago = 'OTRO'), 0)          AS en_otro
        FROM v_ingresos_caja
        WHERE id_local = :loc AND fecha = :fec;
        """,
        params={"loc": int(id_local_sel), "fec": fecha_sel},
    )

    row_t = teorico_df.iloc[0]
    m1, m2, m3 = st.columns(3)
    m1.metric("Ingresos netos del día", f"${float(row_t['ingresos_netos']):,.2f}")
    m2.metric("Utilidad bruta teórica", f"${float(row_t['utilidad_bruta']):,.2f}")
    m3.metric("Efectivo esperado en caja", f"${float(row_t['en_efectivo']):,.2f}")

    m4, m5, m6 = st.columns(3)
    m4.metric("Transferencia", f"${float(row_t['en_transferencia']):,.2f}")
    m5.metric("Tarjeta", f"${float(row_t['en_tarjeta']):,.2f}")
    m6.metric("Otros medios", f"${float(row_t['en_otro']):,.2f}")

    detalle_df = run_query(
        """
        SELECT
            origen AS "Origen",
            medio_pago AS "Medio de pago",
            COUNT(*) AS "Movimientos",
            SUM(ingreso) AS "Ingreso neto",
            SUM(utilidad) AS "Utilidad"
        FROM v_ingresos_caja
        WHERE id_local = :loc AND fecha = :fec
        GROUP BY origen, medio_pago
        ORDER BY origen, medio_pago;
        """,
        params={"loc": int(id_local_sel), "fec": fecha_sel},
    )

    with st.expander("Ver detalle de movimientos de caja del día"):
        if detalle_df.empty:
            st.info("No hay movimientos registrados para este local en la fecha seleccionada.")
        else:
            st.dataframe(detalle_df, use_container_width=True, hide_index=True)

    st.divider()

# =====================================================================
# 2. EJECUTAR CIERRE DE CAJA (CIEGO PARA EMPLEADO / COMPLETO PARA ADMIN)
# =====================================================================
st.subheader("🔒 Registrar cierre de caja")

if not cierre_existente.empty:
    st.info(
        f"El día **{fecha_sel}** en este local ya fue cerrado "
        f"(Efectivo contado: **${float(cierre_existente.iloc[0]['efectivo_contado']):,.2f}** · "
        f"Diferencia: **${float(cierre_existente.iloc[0]['diferencia']):,.2f}**)."
    )
else:
    if not es_admin:
        st.caption("Cierre ciego: ingresa únicamente el dinero en efectivo contado físicamente al final del día.")

    with st.form("form_cerrar_dia"):
        efectivo_contado = st.number_input(
            "Efectivo contado ($)",
            min_value=0.0,
            value=0.0,
            step=1000.0,
            format="%.2f",
        )
        nota_cierre = st.text_input("Nota u observación (opcional)")
        enviar_cierre = st.form_submit_button("Confirmar cierre del día", type="primary")

        if enviar_cierre:
            try:
                conn = get_connection()
                with conn.session as session:
                    session.execute(
                        text("SELECT cerrar_dia(:loc, :fec, :trab, :efec, :nota);"),
                        {
                            "loc": int(id_local_sel),
                            "fec": fecha_sel,
                            "trab": int(id_trabajador_sesion),
                            "efec": float(efectivo_contado),
                            "nota": nota_cierre.strip() or None,
                        },
                    )
                    session.commit()
                st.success(f"Cierre registrado para la fecha {fecha_sel}.")
                st.rerun()
            except Exception as e:
                st.error(f"No se pudo cerrar el día: {e}")

# =====================================================================
# 3. HISTORIAL DE CIERRES
# =====================================================================
st.divider()
st.subheader("📋 Historial de cierres del local")

if es_admin:
    hist_df = run_query(
        """
        SELECT
            c.fecha AS "Fecha",
            t.nombre || ' ' || t.apellido AS "Cerrado por",
            c.ingresos AS "Ingresos",
            c.utilidad_bruta AS "Utilidad bruta",
            c.efectivo_esperado AS "Efectivo esperado",
            c.efectivo_contado AS "Efectivo contado",
            c.diferencia AS "Diferencia",
            COALESCE(c.nota, '') AS "Nota"
        FROM cierre_diario c
        JOIN trabajador t ON t.id_persona = c.id_trabajador
        WHERE c.id_local = :loc
        ORDER BY c.fecha DESC
        LIMIT 30;
        """,
        params={"loc": int(id_local_sel)},
    )
else:
    hist_df = run_query(
        """
        SELECT
            c.fecha AS "Fecha",
            c.efectivo_contado AS "Efectivo contado",
            c.diferencia AS "Diferencia",
            COALESCE(c.nota, '') AS "Nota"
        FROM cierre_diario c
        WHERE c.id_local = :loc
        ORDER BY c.fecha DESC
        LIMIT 15;
        """,
        params={"loc": int(id_local_sel)},
    )

if hist_df.empty:
    st.info("Aún no hay cierres registrados para este local.")
else:
    st.dataframe(hist_df, use_container_width=True, hide_index=True)