import streamlit as st
from utils.db import run_query

st.header("📦 Control de Inventario y Stock")

tab1, tab2 = st.tabs(["Stock General", "🚨 Alertas (Por Agotarse)"])

with tab1:
    st.subheader("Inventario por Local")
    df_stock = run_query("SELECT * FROM v_stock;")
    st.dataframe(df_stock, use_container_width=True)

with tab2:
    st.subheader("Productos por debajo del mínimo")
    df_alertas = run_query("SELECT * FROM v_por_agotarse;")
    if not df_alertas.empty:
        st.warning("¡Atención! Los siguientes productos necesitan reposición:")
        st.dataframe(df_alertas, use_container_width=True)
    else:
        st.success("¡Todo en orden! No hay productos por debajo del stock mínimo.")