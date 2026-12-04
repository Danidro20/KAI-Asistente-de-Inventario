import streamlit as st
from sqlalchemy import text
from utils.db import get_connection, run_query

st.header("🤝 Terceros: Clientes, Distribuidores y Proveedores")

es_admin = st.session_state.get("nivel_admin") == "A"


def ejecutar_tx(sql: str, params: dict | None = None):
    conn = get_connection()
    with conn.session as session:
        result = session.execute(text(sql), params or {})
        session.commit()
        return result


pestanas = ["🧍 Clientes"]
if es_admin:
    pestanas.extend(["🏭 Distribuidores", "📇 Proveedores (Contactos)"])

tabs = st.tabs(pestanas)

# =====================================================================
# 1. CLIENTES (EMPLEADO Y ADMINISTRADOR)
# =====================================================================
with tabs[0]:
    sub_ver, sub_pn, sub_emp = st.tabs([
        "📋 Ver clientes",
        "➕ Nueva Persona Natural",
        "🏢 Nueva Empresa",
    ])

    with sub_ver:
        if es_admin:
            df_clientes = run_query(
                """
                SELECT
                    c.id_cliente AS "ID",
                    CASE c.tipo
                        WHEN 'C' THEN 'Consumidor final'
                        WHEN 'N' THEN 'Persona natural'
                        WHEN 'E' THEN 'Empresa'
                    END AS "Tipo",
                    COALESCE(
                        pn.nombre || ' ' || pn.apellido,
                        pe.razon_social,
                        'Consumidor final'
                    ) AS "Nombre / Razón social",
                    COALESCE(pn.tipo_documento || ' ' || pn.num_identificacion, pe.nit_cliente, '—') AS "Identificación",
                    COALESCE(pn.celular, pe.telefono, '—') AS "Teléfono / Celular",
                    COALESCE(pn.ciudad, pe.ciudad, '—') AS "Ciudad",
                    c.cupo_credito AS "Cupo crédito",
                    c.fecha_registro AS "Registro"
                FROM cliente c
                LEFT JOIN cliente_persona_n pn ON pn.id_cliente = c.id_cliente
                LEFT JOIN cliente_empresa pe   ON pe.id_cliente = c.id_cliente
                ORDER BY c.id_cliente DESC;
                """
            )
        else:
            df_clientes = run_query(
                """
                SELECT
                    c.id_cliente AS "ID",
                    CASE c.tipo
                        WHEN 'C' THEN 'Consumidor final'
                        WHEN 'N' THEN 'Persona natural'
                        WHEN 'E' THEN 'Empresa'
                    END AS "Tipo",
                    COALESCE(
                        pn.nombre || ' ' || pn.apellido,
                        pe.razon_social,
                        'Consumidor final'
                    ) AS "Nombre / Razón social",
                    COALESCE(pn.tipo_documento || ' ' || pn.num_identificacion, pe.nit_cliente, '—') AS "Identificación",
                    COALESCE(pn.celular, pe.telefono, '—') AS "Teléfono / Celular",
                    COALESCE(pn.ciudad, pe.ciudad, '—') AS "Ciudad",
                    c.fecha_registro AS "Registro"
                FROM cliente c
                LEFT JOIN cliente_persona_n pn ON pn.id_cliente = c.id_cliente
                LEFT JOIN cliente_empresa pe   ON pe.id_cliente = c.id_cliente
                ORDER BY c.id_cliente DESC;
                """
            )

        if df_clientes.empty:
            st.info("No hay clientes registrados.")
        else:
            st.dataframe(df_clientes, use_container_width=True, hide_index=True)

        # Solo el administrador puede ajustar el cupo de crédito
        if es_admin:
            cli_credito_df = run_query(
                """
                SELECT
                    c.id_cliente,
                    c.cupo_credito,
                    COALESCE(pn.nombre || ' ' || pn.apellido, pe.razon_social) AS nombre
                FROM cliente c
                LEFT JOIN cliente_persona_n pn ON pn.id_cliente = c.id_cliente
                LEFT JOIN cliente_empresa pe   ON pe.id_cliente = c.id_cliente
                WHERE c.tipo IN ('N', 'E')
                ORDER BY c.id_cliente;
                """
            )
            if not cli_credito_df.empty:
                with st.expander("💳 Ajustar cupo de crédito (Solo Administrador)"):
                    with st.form("form_cupo_credito"):
                        cid_sel = st.selectbox(
                            "Cliente",
                            options=cli_credito_df["id_cliente"].tolist(),
                            format_func=lambda x: (
                                f"#{x} — {cli_credito_df.loc[cli_credito_df['id_cliente'] == x, 'nombre'].iloc[0]} "
                                f"(Actual: ${float(cli_credito_df.loc[cli_credito_df['id_cliente'] == x, 'cupo_credito'].iloc[0]):,.0f})"
                            ),
                        )
                        cupo_actual = float(
                            cli_credito_df.loc[cli_credito_df["id_cliente"] == cid_sel, "cupo_credito"].iloc[0]
                        )
                        nuevo_cupo = st.number_input("Nuevo cupo de crédito ($)", min_value=0.0, value=cupo_actual, step=50000.0)
                        if st.form_submit_button("Actualizar cupo", type="primary"):
                            try:
                                ejecutar_tx(
                                    "UPDATE cliente SET cupo_credito = :cupo WHERE id_cliente = :cid;",
                                    {"cupo": float(nuevo_cupo), "cid": int(cid_sel)},
                                )
                                st.success("Cupo de crédito actualizado.")
                                st.rerun()
                            except Exception as e:
                                st.error(f"Error al actualizar cupo: {e}")

    with sub_pn:
        st.subheader("Registrar cliente — Persona Natural")
        with st.form("form_cliente_pn", clear_on_submit=True):
            c1, c2 = st.columns(2)
            with c1:
                nombre = st.text_input("Primer nombre*")
                apellido = st.text_input("Primer apellido*")
                tipo_doc = st.selectbox("Tipo de documento*", ["CC", "CE", "TI", "PP", "PEP"])
                num_doc = st.text_input("Número de identificación*")
                celular = st.text_input("Celular")
                correo = st.text_input("Correo personal")
            with c2:
                segundo_nombre = st.text_input("Segundo nombre")
                segundo_apellido = st.text_input("Segundo apellido")
                ciudad = st.text_input("Ciudad")
                direccion = st.text_input("Dirección")
                telefono = st.text_input("Teléfono fijo")
                empleo = st.text_input("Ocupación / empleo")

            cupo_pn = 0.0
            if es_admin:
                cupo_pn = st.number_input("Cupo de crédito inicial ($)", min_value=0.0, value=0.0, step=50000.0)

            if st.form_submit_button("Guardar persona natural", type="primary"):
                if not all([nombre.strip(), apellido.strip(), num_doc.strip()]):
                    st.error("Nombre, apellido y número de identificación son obligatorios.")
                else:
                    conn = get_connection()
                    try:
                        with conn.session as session:
                            if es_admin and cupo_pn > 0:
                                nuevo_cid = session.execute(
                                    text("INSERT INTO cliente (tipo, cupo_credito) VALUES ('N', :cupo) RETURNING id_cliente;"),
                                    {"cupo": float(cupo_pn)},
                                ).scalar_one()
                            else:
                                nuevo_cid = session.execute(
                                    text("INSERT INTO cliente (tipo) VALUES ('N') RETURNING id_cliente;")
                                ).scalar_one()

                            session.execute(
                                text(
                                    """
                                    INSERT INTO cliente_persona_n (
                                        id_cliente, nombre, segundo_nombre, apellido, segundo_apellido,
                                        tipo_documento, num_identificacion, celular, telefono,
                                        correo_personal, direccion_cliente, ciudad, empleo
                                    )
                                    VALUES (
                                        :cid, :nom, :snom, :ape, :sape,
                                        :tdoc, :ndoc, :cel, :tel,
                                        :cor, :dir, :ciu, :emp
                                    );
                                    """
                                ),
                                {
                                    "cid": int(nuevo_cid),
                                    "nom": nombre.strip(),
                                    "snom": segundo_nombre.strip() or None,
                                    "ape": apellido.strip(),
                                    "sape": segundo_apellido.strip() or None,
                                    "tdoc": tipo_doc,
                                    "ndoc": num_doc.strip(),
                                    "cel": celular.strip() or None,
                                    "tel": telefono.strip() or None,
                                    "cor": correo.strip() or None,
                                    "dir": direccion.strip() or None,
                                    "ciu": ciudad.strip() or None,
                                    "emp": empleo.strip() or None,
                                },
                            )
                            session.commit()

                        st.success(f"Cliente persona natural registrado (#{nuevo_cid}).")
                        st.rerun()
                    except Exception as e:
                        st.error(f"No se pudo guardar el cliente: {e}")

    with sub_emp:
        st.subheader("Registrar cliente — Empresa")
        with st.form("form_cliente_emp", clear_on_submit=True):
            c1, c2 = st.columns(2)
            with c1:
                nit_cli = st.text_input("NIT*")
                razon_social = st.text_input("Razón social*")
                telefono_emp = st.text_input("Teléfono*")
                correo_emp = st.text_input("Correo empresarial*")
            with c2:
                nombre_comercial = st.text_input("Nombre comercial")
                ciudad_emp = st.text_input("Ciudad*")
                direccion_emp = st.text_input("Dirección empresarial*")
                contacto_nom = st.text_input("Nombre contacto")
                contacto_ape = st.text_input("Apellido contacto")

            cupo_emp = 0.0
            if es_admin:
                cupo_emp = st.number_input("Cupo de crédito inicial ($)", min_value=0.0, value=0.0, step=100000.0, key="cupo_emp_in")

            if st.form_submit_button("Guardar empresa", type="primary"):
                if not all([nit_cli.strip(), razon_social.strip(), telefono_emp.strip(), correo_emp.strip(), ciudad_emp.strip(), direccion_emp.strip()]):
                    st.error("Completa todos los campos obligatorios (*) de la empresa.")
                else:
                    conn = get_connection()
                    try:
                        with conn.session as session:
                            if es_admin and cupo_emp > 0:
                                nuevo_cid = session.execute(
                                    text("INSERT INTO cliente (tipo, cupo_credito) VALUES ('E', :cupo) RETURNING id_cliente;"),
                                    {"cupo": float(cupo_emp)},
                                ).scalar_one()
                            else:
                                nuevo_cid = session.execute(
                                    text("INSERT INTO cliente (tipo) VALUES ('E') RETURNING id_cliente;")
                                ).scalar_one()

                            session.execute(
                                text(
                                    """
                                    INSERT INTO cliente_empresa (
                                        id_cliente, nit_cliente, razon_social, nombre_comercial,
                                        telefono, correo_empresarial, direccion_empresarial,
                                        ciudad, nombre_contacto, apellido_contacto
                                    )
                                    VALUES (
                                        :cid, :nit, :rs, :ncom,
                                        :tel, :cor, :dir,
                                        :ciu, :cnom, :cape
                                    );
                                    """
                                ),
                                {
                                    "cid": int(nuevo_cid),
                                    "nit": nit_cli.strip(),
                                    "rs": razon_social.strip(),
                                    "ncom": nombre_comercial.strip() or None,
                                    "tel": telefono_emp.strip(),
                                    "cor": correo_emp.strip(),
                                    "dir": direccion_emp.strip(),
                                    "ciu": ciudad_emp.strip(),
                                    "cnom": contacto_nom.strip() or None,
                                    "cape": contacto_ape.strip() or None,
                                },
                            )
                            session.commit()

                        st.success(f"Cliente empresa registrado (#{nuevo_cid}).")
                        st.rerun()
                    except Exception as e:
                        st.error(f"No se pudo guardar la empresa: {e}")

# =====================================================================
# 2. DISTRIBUIDORES (SOLO ADMINISTRADOR 'A')
# =====================================================================
if es_admin:
    with tabs[1]:
        st.subheader("Distribuidores registrados")
        dists_df = run_query(
            """
            SELECT
                nit AS "NIT",
                razon_social AS "Razón social",
                COALESCE(correo_empresa, '—') AS "Correo",
                COALESCE(direccion_empresa, '—') AS "Dirección",
                dias_credito AS "Días crédito"
            FROM distribuidor
            ORDER BY (nit = 'SIN-NIT'), razon_social;
            """
        )
        st.dataframe(dists_df, use_container_width=True, hide_index=True)

        st.divider()
        st.subheader("Registrar nuevo distribuidor")
        with st.form("form_nuevo_distribuidor", clear_on_submit=True):
            c1, c2 = st.columns(2)
            with c1:
                nit_dist = st.text_input("NIT*")
                razon_dist = st.text_input("Razón social*")
                dias_cred = st.number_input("Días de crédito sugeridos", min_value=0, value=30, step=1)
            with c2:
                correo_dist = st.text_input("Correo empresa")
                dir_dist = st.text_input("Dirección empresa")

            if st.form_submit_button("Guardar distribuidor", type="primary"):
                if not nit_dist.strip() or not razon_dist.strip():
                    st.error("El NIT y la razón social son obligatorios.")
                else:
                    try:
                        ejecutar_tx(
                            """
                            INSERT INTO distribuidor (nit, razon_social, correo_empresa, direccion_empresa, dias_credito)
                            VALUES (:nit, :rs, :cor, :dir, :dias);
                            """,
                            {
                                "nit": nit_dist.strip(),
                                "rs": razon_dist.strip(),
                                "cor": correo_dist.strip() or None,
                                "dir": dir_dist.strip() or None,
                                "dias": int(dias_cred),
                            },
                        )
                        st.success("Distribuidor registrado correctamente.")
                        st.rerun()
                    except Exception as e:
                        st.error(f"No se pudo registrar el distribuidor: {e}")

# =====================================================================
# 3. PROVEEDORES / CONTACTOS POR DISTRIBUIDOR (SOLO ADMINISTRADOR 'A')
# =====================================================================
if es_admin:
    with tabs[2]:
        st.subheader("Contactos / vendedores por distribuidor")
        provs_df = run_query(
            """
            SELECT
                p.id_persona AS "ID",
                p.nombre || ' ' || p.apellido AS "Contacto",
                p.rol AS "Rol",
                p.celular AS "Celular",
                COALESCE(p.correo_personal, '—') AS "Correo",
                COALESCE(p.cedula, '—') AS "Cédula",
                d.razon_social AS "Distribuidor",
                d.nit AS "NIT"
            FROM proveedor p
            JOIN distribuidor d ON d.nit = p.nit_empresa
            ORDER BY d.razon_social, p.nombre, p.apellido;
            """
        )
        if provs_df.empty:
            st.info("No hay contactos de proveedores registrados.")
        else:
            st.dataframe(provs_df, use_container_width=True, hide_index=True)

        st.divider()
        st.subheader("Registrar contacto / proveedor")
        todos_dists_df = run_query("SELECT nit, razon_social FROM distribuidor ORDER BY (nit = 'SIN-NIT'), razon_social;")

        with st.form("form_nuevo_proveedor", clear_on_submit=True):
            c1, c2 = st.columns(2)
            with c1:
                nom_prov = st.text_input("Nombre*")
                cel_prov = st.text_input("Celular*")
                nit_asociado = st.selectbox(
                    "Distribuidor asociado*",
                    options=todos_dists_df["nit"].tolist(),
                    format_func=lambda n: (
                        f"{todos_dists_df.loc[todos_dists_df['nit'] == n, 'razon_social'].iloc[0]} ({n})"
                    ),
                )
                ced_prov = st.text_input("Cédula (opcional)")
            with c2:
                ape_prov = st.text_input("Apellido*")
                rol_prov = st.text_input("Rol / cargo*", placeholder="Ej. Asesora comercial, Vendedor")
                cor_prov = st.text_input("Correo personal (opcional)")

            if st.form_submit_button("Guardar contacto", type="primary"):
                if not all([nom_prov.strip(), ape_prov.strip(), cel_prov.strip(), rol_prov.strip()]):
                    st.error("Nombre, apellido, celular y rol son obligatorios.")
                else:
                    try:
                        ejecutar_tx(
                            """
                            INSERT INTO proveedor (nombre, apellido, celular, nit_empresa, rol, correo_personal, cedula)
                            VALUES (:nom, :ape, :cel, :nit, :rol, :cor, :ced);
                            """,
                            {
                                "nom": nom_prov.strip(),
                                "ape": ape_prov.strip(),
                                "cel": cel_prov.strip(),
                                "nit": nit_asociado,
                                "rol": rol_prov.strip(),
                                "cor": cor_prov.strip() or None,
                                "ced": ced_prov.strip() or None,
                            },
                        )
                        st.success("Contacto registrado correctamente.")
                        st.rerun()
                    except Exception as e:
                        st.error(f"No se pudo guardar el contacto: {e}")