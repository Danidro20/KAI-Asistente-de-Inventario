import streamlit as st

st.title("Sistema de Gestión - Ferretería la Principal")

st.write(f"Bienvenid@ al sistema KAI de gestion de inventario {st.session_state.user_name}.")
st.write(f"Usa el menú de la izquierda para moverte entre las secciones disponibles para tu perfil.")

if st.session_state.nivel_admin == "A":
    st.success("Panel de Administrador — Acceso completo a operación, compras y reportes.")
else:
    st.info("Panel de Empleado — Acceso a inventario, ventas y cierre de caja.")

