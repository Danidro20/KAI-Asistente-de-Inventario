import streamlit as st
from utils.temas import aplicar_tema, init_tema

init_tema()

st.header("⚙️ Configuración")
st.subheader("Apariencia del sistema")

opciones = {
    "☀️ Modo Claro": "claro",
    "🌙 Modo Oscuro": "oscuro",
}
etiquetas = list(opciones.keys())
indice_actual = 0 if st.session_state.modo_tema == "claro" else 1

seleccion = st.radio(
    "Elige el tema visual",
    options=etiquetas,
    index=indice_actual,
    horizontal=True,
)

nuevo_tema = opciones[seleccion]
if nuevo_tema != st.session_state.modo_tema:
    st.session_state.modo_tema = nuevo_tema
    aplicar_tema()
    st.rerun()

st.caption(f"Tema activo actualmente: **{st.session_state.modo_tema.capitalize()}**")