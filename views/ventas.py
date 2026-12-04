import streamlit as st
from sqlalchemy import text
from utils.db import get_connection, run_query

st.header("🛒 Ventas")

es_admin = st.session_state.get("nivel_admin") == "A"
id_trabajador_sesion = st.session_state.get("id_persona")

if "carrito_venta" not in st.session_state:
    st.session_state.carrito_venta = []


def ejecutar_comando(sql: str, params: dict | None = None):
    conn = get_connection()
    with conn.session as session:
        result = session.execute(text(sql), params or {})
        session.commit()
        return result


# Cargar datos base para selectores
locales_df = run_query("SELECT id_local, nombre_local FROM local ORDER BY id_local;")
trabajadores_df = run_query(
    "SELECT id_persona, nombre || ' ' || apellido AS nombre_completo, id_local, nivel_administrativo "
    "FROM trabajador WHERE activo = TRUE ORDER BY nombre;"
)
clientes_df = run_query(
    """
    SELECT
        c.id_cliente,
        c.tipo,
        c.cupo_credito,
        CASE
            WHEN c.tipo = 'C' THEN 'Consumidor final (mostrador)'
            WHEN c.tipo = 'N' THEN pn.nombre || ' ' || pn.apellido || ' (' || pn.num_identificacion || ')'
            WHEN c.tipo = 'E' THEN pe.razon_social || ' (NIT ' || pe.nit_cliente || ')'
        END AS etiqueta
    FROM cliente c
    LEFT JOIN cliente_persona_n pn ON pn.id_cliente = c.id_cliente
    LEFT JOIN cliente_empresa pe   ON pe.id_cliente = c.id_cliente
    ORDER BY c.id_cliente;
    """
)
presentaciones_df = run_query(
    """
    SELECT
        pr.id_presentacion,
        pr.sku,
        p.nombre_producto,
        pr.nombre AS presentacion,
        pr.cantidad_base,
        p.unidad_base,
        pr.precio_venta
    FROM presentacion pr
    JOIN producto p ON p.sku = pr.sku
    WHERE pr.para_venta = TRUE
    ORDER BY p.nombre_producto, pr.cantidad_base;
    """
)

pestanas = ["🧾 Nueva Venta"]
if es_admin:
    pestanas.append("💳 Abonos a Fiados")
pestanas.append("🚫 Anular Venta")

tabs = st.tabs(pestanas)

# =====================================================================
# 1. NUEVA VENTA + CARRITO + CERRAR_VENTA
# =====================================================================
with tabs[0]:
    if locales_df.empty or trabajadores_df.empty or presentaciones_df.empty:
        st.warning("Faltan locales, trabajadores o presentaciones habilitadas para venta en la base de datos.")
    else:
        col_cab1, col_cab2, col_cab3 = st.columns(3)

        with col_cab1:
            idx_local = 0
            if st.session_state.get("id_local") in locales_df["id_local"].values:
                idx_local = int(locales_df.index[locales_df["id_local"] == st.session_state["id_local"]][0])
            local_sel = st.selectbox(
                "Local",
                options=locales_df["id_local"].tolist(),
                index=idx_local,
                format_func=lambda x: locales_df.loc[locales_df["id_local"] == x, "nombre_local"].iloc[0],
            )

        with col_cab2:
            idx_trab = 0
            if id_trabajador_sesion in trabajadores_df["id_persona"].values:
                idx_trab = int(trabajadores_df.index[trabajadores_df["id_persona"] == id_trabajador_sesion][0])
            trabajador_sel = st.selectbox(
                "Atiende (trabajador)",
                options=trabajadores_df["id_persona"].tolist(),
                index=idx_trab,
                format_func=lambda x: trabajadores_df.loc[trabajadores_df["id_persona"] == x, "nombre_completo"].iloc[0],
                disabled=not es_admin,
            )

        with col_cab3:
            cliente_sel = st.selectbox(
                "Cliente",
                options=clientes_df["id_cliente"].tolist(),
                index=0,
                format_func=lambda x: clientes_df.loc[clientes_df["id_cliente"] == x, "etiqueta"].iloc[0],
            )

        # Información de puntos y crédito del cliente seleccionado
        fila_cli = clientes_df.loc[clientes_df["id_cliente"] == cliente_sel].iloc[0]
        puntos_disp = 0
        if fila_cli["tipo"] != "C":
            df_pts = run_query(
                "SELECT COALESCE(puntos_disponibles, 0) AS pts FROM v_puntos_cliente WHERE id_cliente = :cid;",
                params={"cid": int(cliente_sel)},
            )
            if not df_pts.empty:
                puntos_disp = int(df_pts.iloc[0]["pts"])

        cfg_fid = run_query("SELECT * FROM config_fidelidad WHERE id = 1;")
        valor_punto = float(cfg_fid.iloc[0]["valor_punto"]) if not cfg_fid.empty else 0.0
        puntos_min = int(cfg_fid.iloc[0]["puntos_min_canje"]) if not cfg_fid.empty else 0

        if fila_cli["tipo"] != "C":
            st.caption(
                f"Puntos disponibles: **{puntos_disp}** "
                f"(mínimo canje: {puntos_min} · valor por punto: ${valor_punto:,.0f})"
                + (f" · Cupo crédito: ${float(fila_cli['cupo_credito']):,.0f}" if es_admin else "")
            )

        st.divider()
        st.subheader("Agregar productos al carrito")

        c_prod, c_cant, c_btn = st.columns([4, 2, 2])
        with c_prod:
            pres_sel = st.selectbox(
                "Presentación",
                options=presentaciones_df["id_presentacion"].tolist(),
                format_func=lambda x: (
                    f"{presentaciones_df.loc[presentaciones_df['id_presentacion'] == x, 'nombre_producto'].iloc[0]} — "
                    f"{presentaciones_df.loc[presentaciones_df['id_presentacion'] == x, 'presentacion'].iloc[0]} "
                    f"(${float(presentaciones_df.loc[presentaciones_df['id_presentacion'] == x, 'precio_venta'].iloc[0]):,.0f})"
                ),
            )
        with c_cant:
            cantidad_ingresada = st.number_input("Cantidad", min_value=0.001, value=1.0, step=1.0, format="%.3f")
        with c_btn:
            st.write("")
            st.write("")
            if st.button("➕ Añadir", use_container_width=True):
                row_p = presentaciones_df.loc[presentaciones_df["id_presentacion"] == pres_sel].iloc[0]
                st.session_state.carrito_venta.append(
                    {
                        "id_presentacion": int(row_p["id_presentacion"]),
                        "sku": row_p["sku"],
                        "producto": row_p["nombre_producto"],
                        "presentacion": row_p["presentacion"],
                        "cantidad": float(cantidad_ingresada),
                        "precio_unitario": float(row_p["precio_venta"]),
                        "subtotal": round(float(cantidad_ingresada) * float(row_p["precio_venta"]), 2),
                    }
                )
                st.rerun()

        # Mostrar carrito actual
        if st.session_state.carrito_venta:
            st.dataframe(st.session_state.carrito_venta, use_container_width=True, hide_index=True)
            subtotal_carrito = sum(item["subtotal"] for item in st.session_state.carrito_venta)
            st.markdown(f"**Subtotal estimado:** ${subtotal_carrito:,.2f}")

            col_p1, col_p2, col_p3 = st.columns(3)
            with col_p1:
                medio_pago = st.selectbox("Medio de pago", ["EFECTIVO", "TRANSFERENCIA", "TARJETA", "OTRO"])
            with col_p2:
                puntos_canje = st.number_input(
                    "Puntos a canjear",
                    min_value=0,
                    max_value=max(0, puntos_disp),
                    value=0,
                    step=1,
                    disabled=(fila_cli["tipo"] == "C" or puntos_disp == 0),
                )
            with col_p3:
                es_credito = False
                fecha_limite = None
                if es_admin:
                    es_credito = st.checkbox("Venta a crédito (fiada)", disabled=(fila_cli["tipo"] == "C"))
                    if es_credito:
                        fecha_limite = st.date_input("Fecha límite de pago")

            col_acc1, col_acc2 = st.columns([2, 1])
            with col_acc1:
                if st.button("✅ Registrar y cerrar venta", type="primary", use_container_width=True):
                    try:
                        conn = get_connection()
                        with conn.session as session:
                            if es_admin and es_credito:
                                res_venta = session.execute(
                                    text(
                                        """
                                        INSERT INTO venta (id_local, id_cliente, id_trabajador, medio_pago, es_credito, fecha_limite_pago)
                                        VALUES (:loc, :cli, :trab, :mp, TRUE, :flim)
                                        RETURNING id_venta;
                                        """
                                    ),
                                    {
                                        "loc": int(local_sel),
                                        "cli": int(cliente_sel),
                                        "trab": int(trabajador_sel),
                                        "mp": medio_pago,
                                        "flim": fecha_limite,
                                    },
                                )
                            else:
                                res_venta = session.execute(
                                    text(
                                        """
                                        INSERT INTO venta (id_local, id_cliente, id_trabajador, medio_pago)
                                        VALUES (:loc, :cli, :trab, :mp)
                                        RETURNING id_venta;
                                        """
                                    ),
                                    {
                                        "loc": int(local_sel),
                                        "cli": int(cliente_sel),
                                        "trab": int(trabajador_sel),
                                        "mp": medio_pago,
                                    },
                                )

                            id_venta_nueva = int(res_venta.scalar_one())

                            for item in st.session_state.carrito_venta:
                                session.execute(
                                    text(
                                        """
                                        INSERT INTO venta_producto (id_venta, id_presentacion, cantidad_venta)
                                        VALUES (:vid, :pid, :cant);
                                        """
                                    ),
                                    {
                                        "vid": id_venta_nueva,
                                        "pid": item["id_presentacion"],
                                        "cant": item["cantidad"],
                                    },
                                )

                            total_final = session.execute(
                                text("SELECT cerrar_venta(:vid, :pts);"),
                                {"vid": id_venta_nueva, "pts": int(puntos_canje)},
                            ).scalar_one()

                            session.commit()

                        st.session_state.carrito_venta = []
                        st.success(f"Venta #{id_venta_nueva} cerrada. Total a pagar: ${float(total_final):,.2f}")
                        st.rerun()
                    except Exception as e:
                        st.error(f"No se pudo registrar la venta: {e}")

            with col_acc2:
                if st.button("🗑️ Vaciar carrito", use_container_width=True):
                    st.session_state.carrito_venta = []
                    st.rerun()
        else:
            st.info("El carrito está vacío. Añade al menos una presentación para registrar la venta.")

# =====================================================================
# 2. ABONOS A VENTAS FIADAS (SOLO ADMINISTRADOR 'A')
# =====================================================================
if es_admin:
    with tabs[1]:
        st.subheader("Cuentas por cobrar (ventas fiadas pendientes)")
        cxc_df = run_query("SELECT * FROM v_cuentas_por_cobrar;")

        if cxc_df.empty:
            st.success("No hay ventas fiadas con saldo pendiente.")
        else:
            st.dataframe(cxc_df, use_container_width=True, hide_index=True)

            with st.form("form_abono_venta"):
                venta_abono = st.selectbox(
                    "Venta fiada",
                    options=cxc_df["id_venta"].tolist(),
                    format_func=lambda v: (
                        f"Venta #{v} — {cxc_df.loc[cxc_df['id_venta'] == v, 'cliente'].iloc[0]} "
                        f"(Saldo: ${float(cxc_df.loc[cxc_df['id_venta'] == v, 'saldo'].iloc[0]):,.2f})"
                    ),
                )
                saldo_actual = float(cxc_df.loc[cxc_df["id_venta"] == venta_abono, "saldo"].iloc[0])
                col_a1, col_a2, col_a3 = st.columns(3)
                with col_a1:
                    valor_abono = st.number_input("Valor del abono", min_value=0.01, max_value=saldo_actual, value=saldo_actual, step=1000.0)
                with col_a2:
                    fecha_abono = st.date_input("Fecha del abono")
                with col_a3:
                    medio_abono = st.selectbox("Medio de pago", ["EFECTIVO", "TRANSFERENCIA", "TARJETA", "OTRO"], key="mp_abono")
                nota_abono = st.text_input("Nota (opcional)")

                if st.form_submit_button("Registrar abono", type="primary"):
                    try:
                        ejecutar_comando(
                            """
                            INSERT INTO abono_venta (id_venta, fecha_abono, valor, medio_pago, nota)
                            VALUES (:vid, :fec, :val, :mp, :nota);
                            """,
                            {
                                "vid": int(venta_abono),
                                "fec": fecha_abono,
                                "val": float(valor_abono),
                                "mp": medio_abono,
                                "nota": nota_abono.strip() or None,
                            },
                        )
                        st.success("Abono registrado correctamente.")
                        st.rerun()
                    except Exception as e:
                        st.error(f"Error al registrar abono: {e}")

# =====================================================================
# 3. ANULAR VENTA (FUNCIÓN anular_venta)
# =====================================================================
tab_anular = tabs[2] if es_admin else tabs[1]
with tab_anular:
    st.subheader("Anular venta registrada por error")
    ventas_recientes = run_query(
        """
        SELECT id_venta, id_local, fecha_venta, total, cerrada, anulada
        FROM venta
        WHERE anulada = FALSE
        ORDER BY id_venta DESC
        LIMIT 50;
        """
    )

    if ventas_recientes.empty:
        st.info("No hay ventas activas para anular.")
    else:
        with st.form("form_anular_venta"):
            id_venta_anular = st.selectbox(
                "Venta a anular",
                options=ventas_recientes["id_venta"].tolist(),
                format_func=lambda v: (
                    f"Venta #{v} — Local {ventas_recientes.loc[ventas_recientes['id_venta'] == v, 'id_local'].iloc[0]} — "
                    f"Total: ${float(ventas_recientes.loc[ventas_recientes['id_venta'] == v, 'total'].iloc[0] or 0):,.2f}"
                ),
            )
            motivo = st.text_input("Motivo de la anulación")
            codigo_aut = None
            if not es_admin:
                codigo_aut = st.text_input("Código de autorización de la administradora", type="password")

            if st.form_submit_button("Anular venta", type="primary"):
                try:
                    conn = get_connection()
                    with conn.session as session:
                        if es_admin:
                            estado_res = session.execute(
                                text("SELECT anular_venta(:vid, :mot, :trab);"),
                                {
                                    "vid": int(id_venta_anular),
                                    "mot": motivo.strip(),
                                    "trab": int(id_trabajador_sesion),
                                },
                            ).scalar_one()
                        else:
                            estado_res = session.execute(
                                text("SELECT anular_venta(:vid, :mot, :trab, :cod);"),
                                {
                                    "vid": int(id_venta_anular),
                                    "mot": motivo.strip(),
                                    "trab": int(id_trabajador_sesion),
                                    "cod": codigo_aut,
                                },
                            ).scalar_one()
                        session.commit()

                    if estado_res == "OK":
                        st.success(f"La venta #{id_venta_anular} fue anulada y el stock/puntos se revirtieron.")
                        st.rerun()
                    else:
                        st.warning(f"Resultado: {estado_res}")
                except Exception as e:
                    st.error(f"No se pudo anular la venta: {e}")