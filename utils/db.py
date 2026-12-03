import streamlit as st

def get_connection_name() -> str:
    if st.session_state.get("logged_in") and st.session_state.get("nivel_admin") == "A":
        return "admin"
    return "empleado"

def get_connection():
    conn_name = get_connection_name()
    return st.connection(conn_name, type="sql")

def run_query(query: str, params: dict | None = None):
    conn = get_connection()
    return conn.query(query, params=params, ttl=0)


SQL_DATOS_MODELO = "SELECT * FROM v_datos_modelo_a;"


def try_run_query(query: str, params: dict | None = None) -> tuple[object | None, str | None]:
    """Ejecuta una consulta SQL devolviendo (df, error_msg) sin interrumpir la interfaz."""
    try:
        return run_query(query, params=params), None
    except Exception as exc:
        return None, str(exc)