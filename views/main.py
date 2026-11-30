import streamlit as st

st.title("🔧 Sistema de Gestión - Ferretería")

st.write(f"Bienvenid@ {st.session_state.user_name}")

if st.session_state.nivel_admin == "A":
    st.success("Panel de Administrador — Acceso completo a operación, compras y reportes.")
else:
    st.info("Panel de Empleado — Acceso a inventario, ventas y cierre de caja.")

st.write("Usa el menú de la izquierda para moverte entre las secciones disponibles para tu perfil.")