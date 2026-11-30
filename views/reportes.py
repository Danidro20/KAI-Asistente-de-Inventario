import streamlit as st
from utils.db import run_query

st.header("📊 Reportes y Finanzas")
df_mensual = run_query("SELECT * FROM v_balance_mensual;")
st.dataframe(df_mensual, use_container_width=True)