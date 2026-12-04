from pathlib import Path
import bcrypt
import os
import signal
import time
import streamlit as st
from utils.db import run_query
from utils.temas import aplicar_tema, init_tema

st.set_page_config(
    page_title="KAI | Inicio Sesión",
    page_icon="🔧",
    layout="wide",
)

init_tema()

# Inicializar estado de sesión
if "logged_in" not in st.session_state:
    st.session_state.logged_in = False
    st.session_state.user_name = ""
    st.session_state.nivel_admin = ""
    st.session_state.id_persona = None
    st.session_state.id_local = None

def cerrar_sesion():
    st.session_state.logged_in = False
    st.session_state.user_name = ""
    st.session_state.nivel_admin = ""
    st.session_state.id_persona = None
    st.session_state.id_local = None
    st.rerun()


def render_banner_superior():
    # Texto del banner alineado a la altura superior
    st.markdown(
        f"""
        <div class="top-banner-ferreteria">
            <div class="top-banner-left">
                <span>🔧 Ferretería la Principal · Sistema KAI</span>
                <span class="top-banner-user">| 👤 {st.session_state.user_name}</span>
            </div>
        </div>
        """,
        unsafe_allow_html=True,
    )

    with st.sidebar:
        if st.button("🚪Cerrar Sesión", type="primary", key="btn_logout_sidebar"):
            cerrar_sesion()

def pantalla_login():
    aplicar_tema(ocultar_sidebar=True)

    col_img, col_form_wrap = st.columns([1, 1], gap="large")

    with col_img:
        ruta_img = Path("assests/pexels-japy-28961492.jpg")
        if ruta_img.exists():
            st.image(str(ruta_img), use_container_width=True)
        else:
            st.container(height=420, border=True)
            st.caption("assests/pexels-japy-28961492.jpg` para mostrarla aquí.")

    with col_form_wrap:
        # Subcolumnas para que el formulario sea más angosto y cómodo
        _, col_form, _ = st.columns([0.15, 0.7, 0.15])
        with col_form:
            st.write("")
            st.write("")
            st.markdown("## 🔐 Iniciar Sesión")
            st.caption("Ingresa tus credenciales para acceder al sistema.")

            with st.form("login_form"):
                username = st.text_input("Usuario", placeholder="ej. laura o pedro")
                password = st.text_input("Contraseña", type="password", placeholder="••••••••")
                submit = st.form_submit_button("Entrar", type="primary", use_container_width=True)

                if submit:
                    query = """
                        SELECT
                            u.nombre_usuario,
                            u.clave_hash,
                            t.nivel_administrativo,
                            t.nombre,
                            t.id_persona,
                            t.id_local
                        FROM usuario u
                        JOIN trabajador t ON t.id_persona = u.id_persona
                        WHERE lower(u.nombre_usuario) = lower(:user) AND t.activo = TRUE
                    """
                    df_user = run_query(query, params={"user": username.strip()})

                    if not df_user.empty:
                        stored_hash = df_user.iloc[0]["clave_hash"]
                        if bcrypt.checkpw(password.encode("utf-8"), stored_hash.encode("utf-8")):
                            st.session_state.logged_in = True
                            st.session_state.user_name = df_user.iloc[0]["nombre"]
                            st.session_state.nivel_admin = df_user.iloc[0]["nivel_administrativo"]
                            st.session_state.id_persona = int(df_user.iloc[0]["id_persona"])
                            st.session_state.id_local = int(df_user.iloc[0]["id_local"])
                            st.rerun()
                        else:
                            st.error("Contraseña incorrecta.")
                    else:
                        st.error("Usuario no encontrado o inactivo.")
            st.write("")
            if st.button("🛑 Apagar aplicación", help="Cierra por completo el servidor. Recomendado para cerrar correctamente la aplicación"):
                st.warning("Aplicación apagada. Puede cerrar esta ventana del navegador.")
                time.sleep(0.5)
                # Envía señal de interrupción al proceso actual (equivale a Ctrl+C)
                os.kill(os.getpid(), signal.SIGINT)
                # Respaldo por si Windows no detiene el bucle de inmediato
                os._exit(0)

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
    aplicar_tema(ocultar_sidebar=False)
    render_banner_superior()

    # Páginas disponibles para todos los usuarios autenticados
    pag_inicio = st.Page("views/main.py", title="Inicio", icon="🏠", default=True)
    pag_config = st.Page("views/configuracion.py", title="Configuración", icon="⚙️")
    pag_inventario = st.Page("views/inventario.py", title="Inventario", icon="📦")
    pag_ventas = st.Page("views/ventas.py", title="Ventas", icon="🛒")
    pag_cierre = st.Page("views/cierre_caja.py", title="Cierre de Caja", icon="💵")
    pag_catalogos = st.Page("views/catalogos.py", title="Catálogos", icon="📚")
    pag_terceros = st.Page("views/terceros.py", title="Terceros", icon="🤝")

    # Páginas exclusivas de administración ('A')
    pag_compras = st.Page("views/compras.py", title="Compras", icon="🚚")
    pag_reportes = st.Page("views/reportes.py", title="Reportes y Finanzas", icon="📊")
    pag_personal = st.Page("views/personal.py", title="Personal y Accesos", icon="👥")
    pag_modelo = st.Page("views/modelo_demanda.py", title="Predicción de Demanda", icon="🔮")
    pag_respaldos = st.Page("views/respaldos.py", title="Respaldos", icon="☁️")

    if st.session_state.nivel_admin == "A":
        paginas = {
            "General": [pag_inicio, pag_config],
            "Operación": [pag_inventario, pag_ventas, pag_terceros, pag_catalogos, pag_cierre],
            "Administración": [pag_compras, pag_reportes, pag_personal, pag_modelo, pag_respaldos],
        }
    else:
        paginas = {
            "General": [pag_inicio, pag_config],
            "Operación": [pag_inventario, pag_ventas, pag_terceros, pag_catalogos, pag_cierre],
        }

    pg = st.navigation(paginas)
    pg.run()