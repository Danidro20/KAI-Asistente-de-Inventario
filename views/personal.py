import bcrypt
import streamlit as st
from sqlalchemy import text
from utils.db import get_connection, run_query

st.header("👥 Personal y Accesos")

if st.session_state.get("nivel_admin") != "A":
    st.error("Esta sección es exclusiva para administración.")
    st.stop()


def ejecutar_tx(sql: str, params: dict | None = None):
    conn = get_connection()
    with conn.session as session:
        result = session.execute(text(sql), params or {})
        session.commit()
        return result


locales_df = run_query("SELECT id_local, nombre_local FROM local ORDER BY id_local;")

if locales_df.empty:
    st.warning("Primero debe existir al menos un local en la base de datos.")
    st.stop()

tab_lista, tab_nuevo, tab_acceso = st.tabs([
    "📋 Equipo actual",
    "➕ Registrar trabajador y usuario",
    "🔑 Usuario, rol y estado",
])

# =====================================================================
# 1. LISTADO DE TRABAJADORES Y SUS USUARIOS
# =====================================================================
with tab_lista:
    df_equipo = run_query(
        """
        SELECT
            t.id_persona AS "ID",
            t.nombre || ' ' || t.apellido AS "Nombre completo",
            t.cedula AS "Cédula",
            t.celular AS "Celular",
            t.correo_personal AS "Correo",
            CASE t.nivel_administrativo
                WHEN 'A' THEN 'Administrador'
                WHEN 'E' THEN 'Empleado'
            END AS "Rol",
            l.nombre_local AS "Local",
            COALESCE(t.area, '—') AS "Área",
            COALESCE(u.nombre_usuario, 'Sin usuario') AS "Usuario",
            CASE WHEN t.activo THEN 'Activo' ELSE 'Inactivo' END AS "Estado",
            COALESCE(TO_CHAR(u.ultimo_acceso, 'YYYY-MM-DD HH24:MI'), 'Nunca') AS "Último acceso"
        FROM trabajador t
        JOIN local l ON l.id_local = t.id_local
        LEFT JOIN usuario u ON u.id_persona = t.id_persona
        ORDER BY t.activo DESC, t.nombre, t.apellido;
        """
    )

    if df_equipo.empty:
        st.info("No hay trabajadores registrados todavía.")
    else:
        st.dataframe(df_equipo, use_container_width=True, hide_index=True)

# =====================================================================
# 2. REGISTRAR NUEVO TRABAJADOR (+ USUARIO OPCIONAL)
# =====================================================================
with tab_nuevo:
    st.subheader("Nuevo trabajador")

    with st.form("form_nuevo_trabajador", clear_on_submit=True):
        c1, c2 = st.columns(2)
        with c1:
            nombre = st.text_input("Nombre*")
            cedula = st.text_input("Cédula*")
            correo = st.text_input("Correo personal*")
            id_local = st.selectbox(
                "Local asignado*",
                options=locales_df["id_local"].tolist(),
                format_func=lambda x: locales_df.loc[locales_df["id_local"] == x, "nombre_local"].iloc[0],
            )
        with c2:
            apellido = st.text_input("Apellido*")
            celular = st.text_input("Celular*")
            nivel_admin = st.selectbox(
                "Nivel administrativo*",
                options=["E", "A"],
                format_func=lambda x: "Empleado (E)" if x == "E" else "Administrador (A)",
            )
            area = st.text_input("Área (opcional)", placeholder="Ej. Mostrador, Bodega, Caja")

        st.divider()
        st.markdown("**Acceso al sistema (usuario y contraseña inicial)**")
        crear_usuario = st.checkbox("Crear usuario de acceso ahora", value=True)

        u1, u2 = st.columns(2)
        with u1:
            nombre_usuario = st.text_input("Nombre de usuario", placeholder="ej. carlos")
        with u2:
            clave_inicial = st.text_input("Contraseña inicial", type="password", placeholder="Mínimo 8 caracteres")

        enviar_nuevo = st.form_submit_button("Guardar trabajador", type="primary")

        if enviar_nuevo:
            if not all([nombre.strip(), apellido.strip(), cedula.strip(), celular.strip(), correo.strip()]):
                st.error("Completa todos los campos obligatorios (*).")
            elif crear_usuario and (not nombre_usuario.strip() or len(clave_inicial) < 6):
                st.error("Si creas usuario, indica un nombre de usuario y una contraseña de al menos 6 caracteres.")
            else:
                conn = get_connection()
                try:
                    with conn.session as session:
                        nuevo_id = session.execute(
                            text(
                                """
                                INSERT INTO trabajador (
                                    nombre, apellido, cedula, celular, correo_personal,
                                    nivel_administrativo, id_local, area, activo
                                )
                                VALUES (
                                    :nom, :ape, :ced, :cel, :cor,
                                    :niv, :loc, :area, TRUE
                                )
                                RETURNING id_persona;
                                """
                            ),
                            {
                                "nom": nombre.strip(),
                                "ape": apellido.strip(),
                                "ced": cedula.strip(),
                                "cel": celular.strip(),
                                "cor": correo.strip(),
                                "niv": nivel_admin,
                                "loc": int(id_local),
                                "area": area.strip() or None,
                            },
                        ).scalar_one()

                        if crear_usuario:
                            clave_hash = bcrypt.hashpw(
                                clave_inicial.encode("utf-8"),
                                bcrypt.gensalt(),
                            ).decode("utf-8")

                            session.execute(
                                text(
                                    """
                                    INSERT INTO usuario (id_persona, nombre_usuario, clave_hash, debe_cambiar_clave)
                                    VALUES (:pid, :usr, :hash, TRUE);
                                    """
                                ),
                                {
                                    "pid": int(nuevo_id),
                                    "usr": nombre_usuario.strip(),
                                    "hash": clave_hash,
                                },
                            )

                        session.commit()

                    st.success(f"Trabajador registrado correctamente (ID #{nuevo_id}).")
                    st.rerun()
                except Exception as e:
                    st.error(f"No se pudo registrar el trabajador: {e}")

# =====================================================================
# 3. GESTIONAR ACCESO, ROL, LOCAL Y ESTADO ACTIVO/INACTIVO
# =====================================================================
with tab_acceso:
    trab_df = run_query(
        """
        SELECT
            t.id_persona,
            t.nombre || ' ' || t.apellido || ' (CC ' || t.cedula || ')' AS etiqueta,
            t.nivel_administrativo,
            t.id_local,
            t.activo,
            u.nombre_usuario
        FROM trabajador t
        LEFT JOIN usuario u ON u.id_persona = t.id_persona
        ORDER BY t.nombre, t.apellido;
        """
    )

    if trab_df.empty:
        st.info("No hay trabajadores para administrar.")
    else:
        pid_sel = st.selectbox(
            "Selecciona un trabajador",
            options=trab_df["id_persona"].tolist(),
            format_func=lambda x: trab_df.loc[trab_df["id_persona"] == x, "etiqueta"].iloc[0],
        )
        fila_t = trab_df.loc[trab_df["id_persona"] == pid_sel].iloc[0]

        with st.form("form_editar_acceso"):
            c1, c2, c3 = st.columns(3)
            with c1:
                nuevo_rol = st.selectbox(
                    "Nivel administrativo",
                    options=["E", "A"],
                    index=0 if fila_t["nivel_administrativo"] == "E" else 1,
                    format_func=lambda x: "Empleado (E)" if x == "E" else "Administrador (A)",
                )
            with c2:
                idx_loc = int(locales_df.index[locales_df["id_local"] == fila_t["id_local"]][0])
                nuevo_local = st.selectbox(
                    "Local",
                    options=locales_df["id_local"].tolist(),
                    index=idx_loc,
                    format_func=lambda x: locales_df.loc[locales_df["id_local"] == x, "nombre_local"].iloc[0],
                )
            with c3:
                nuevo_estado = st.checkbox("Trabajador activo", value=bool(fila_t["activo"]))

            st.divider()
            st.markdown("**Usuario y restablecimiento de contraseña**")
            u1, u2 = st.columns(2)
            with u1:
                usuario_edit = st.text_input(
                    "Nombre de usuario",
                    value=fila_t["nombre_usuario"] or "",
                    placeholder="Asignar o editar usuario",
                )
            with u2:
                nueva_clave = st.text_input(
                    "Nueva contraseña (dejar vacío para no cambiarla)",
                    type="password",
                )

            guardar_cambios = st.form_submit_button("Guardar cambios", type="primary")

            if guardar_cambios:
                conn = get_connection()
                try:
                    with conn.session as session:
                        session.execute(
                            text(
                                """
                                UPDATE trabajador
                                SET nivel_administrativo = :niv,
                                    id_local = :loc,
                                    activo = :act
                                WHERE id_persona = :pid;
                                """
                            ),
                            {
                                "niv": nuevo_rol,
                                "loc": int(nuevo_local),
                                "act": bool(nuevo_estado),
                                "pid": int(pid_sel),
                            },
                        )

                        usr_limpio = usuario_edit.strip()
                        if usr_limpio:
                            existe_usr = fila_t["nombre_usuario"] is not None
                            if existe_usr:
                                if nueva_clave:
                                    nuevo_hash = bcrypt.hashpw(
                                        nueva_clave.encode("utf-8"),
                                        bcrypt.gensalt(),
                                    ).decode("utf-8")
                                    session.execute(
                                        text(
                                            """
                                            UPDATE usuario
                                            SET nombre_usuario = :usr,
                                                clave_hash = :hash,
                                                debe_cambiar_clave = TRUE,
                                                intentos_fallidos = 0,
                                                bloqueado_hasta = NULL
                                            WHERE id_persona = :pid;
                                            """
                                        ),
                                        {"usr": usr_limpio, "hash": nuevo_hash, "pid": int(pid_sel)},
                                    )
                                else:
                                    session.execute(
                                        text(
                                            """
                                            UPDATE usuario
                                            SET nombre_usuario = :usr
                                            WHERE id_persona = :pid;
                                            """
                                        ),
                                        {"usr": usr_limpio, "pid": int(pid_sel)},
                                    )
                            else:
                                if not nueva_clave or len(nueva_clave) < 6:
                                    raise ValueError("Para crear un usuario nuevo debes ingresar una contraseña de al menos 6 caracteres.")
                                nuevo_hash = bcrypt.hashpw(
                                    nueva_clave.encode("utf-8"),
                                    bcrypt.gensalt(),
                                ).decode("utf-8")
                                session.execute(
                                    text(
                                        """
                                        INSERT INTO usuario (id_persona, nombre_usuario, clave_hash, debe_cambiar_clave)
                                        VALUES (:pid, :usr, :hash, TRUE);
                                        """
                                    ),
                                    {"pid": int(pid_sel), "usr": usr_limpio, "hash": nuevo_hash},
                                )

                        session.commit()

                    st.success("Datos y acceso actualizados correctamente.")
                    st.rerun()
                except Exception as e:
                    st.error(f"No se pudieron guardar los cambios: {e}")