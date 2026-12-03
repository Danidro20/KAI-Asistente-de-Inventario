import bcrypt
import streamlit as st
from utils.db import run_query

st.set_page_config(
    page_title="Ferretería App",
    page_icon="🔧",
    layout="wide",
)

# Inicializar estado de sesión
if "logged_in" not in st.session_state:
    st.session_state.logged_in = False
    st.session_state.user_name = ""
    st.session_state.nivel_admin = ""


def barra_superior():
    col_izq, col_espacio, col_der = st.columns([3, 5, 2])
    with col_izq:
        st.markdown(f"### :orange[{st.session_state.user_name}]")
    with col_der:
        if st.button("🚪 Cerrar Sesión", type="primary", use_container_width=True):
            st.session_state.logged_in = False
            st.session_state.user_name = ""
            st.session_state.nivel_admin = ""
            st.rerun()
    st.divider()


def pantalla_login():
    st.title("🔐 :orange[Iniciar Sesión] - Ferretería")

    with st.form("login_form"):
        username = st.text_input("Usuario (ej. laura o pedro)")
        password = st.text_input("Contraseña", type="password")
        submit = st.form_submit_button("Entrar", type="primary")

        if submit:
            query = """
                SELECT u.nombre_usuario, u.clave_hash, t.nivel_administrativo, t.nombre
                FROM usuario u
                JOIN trabajador t ON t.id_persona = u.id_persona
                WHERE lower(u.nombre_usuario) = lower(:user) AND t.activo = TRUE
            """
            df_user = run_query(query, params={"user": username.strip()})

            if not df_user.empty:
                stored_hash = df_user.iloc[0]["clave_hash"]
                nivel = df_user.iloc[0]["nivel_administrativo"]
                nombre = df_user.iloc[0]["nombre"]

                if bcrypt.checkpw(password.encode("utf-8"), stored_hash.encode("utf-8")):
                    st.session_state.logged_in = True
                    st.session_state.user_name = nombre
                    st.session_state.nivel_admin = nivel
                    st.rerun()
                else:
                    st.error("Contraseña incorrecta.")
            else:
                st.error("Usuario no encontrado o inactivo.")


if not st.session_state.logged_in:
    st.markdown(
        """
        <style>
            [data-testid="stSidebar"] {display: none;}
            [data-testid="collapsedControl"] {display: none;}
        </style>
        """,
        unsafe_allow_html=True,
    )
    pantalla_login()
else:
    barra_superior()

    # Páginas disponibles para todos los usuarios autenticados
    pag_inicio = st.Page("views/main.py", title="Inicio", icon="🏠", default=True)
    pag_inventario = st.Page("views/inventario.py", title="Inventario", icon="📦")
    pag_ventas = st.Page("views/ventas.py", title="Ventas", icon="🛒")
    pag_cierre = st.Page("views/cierre_caja.py", title="Cierre de Caja", icon="💵")

    # Páginas exclusivas de administración ('A')
    pag_reportes = st.Page("views/reportes.py", title="Reportes y Finanzas", icon="📊")
    pag_modelo = st.Page("views/modelo_demanda.py", title="Predicción de Demanda", icon="🔮")
    pag_respaldos = st.Page("views/respaldos.py", title="Respaldos", icon="☁️")

    if st.session_state.nivel_admin == "A":
        paginas = {
            "General": [pag_inicio],
            "Operación": [pag_inventario, pag_ventas, pag_cierre],
            "Administración": [pag_reportes, pag_modelo, pag_respaldos],
        }
    else:
        paginas = {
            "General": [pag_inicio],
            "Operación": [pag_inventario, pag_ventas, pag_cierre],
        }

    pg = st.navigation(paginas)
    pg.run()