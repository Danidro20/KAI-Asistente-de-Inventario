import streamlit as st
from utils.db import get_connection, run_query

st.header("🛒 Caja / Punto de Venta (POS)")

# Selector de cliente y trabajador de ejemplo
clientes = run_query("SELECT id_cliente, tipo FROM cliente;")
presentaciones = run_query("SELECT id_presentacion, sku, nombre, precio_venta FROM presentacion WHERE para_venta = TRUE;")

st.subheader("Registrar nueva venta")