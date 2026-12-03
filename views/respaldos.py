import pandas as pd
import streamlit as st

from utils.respaldo import (
    ejecutar_respaldo_manual,
    formatear_tamano,
    leer_historial_respaldos,
    listar_respaldos_locales,
    listar_respaldos_nube,
    obtener_estado_sistema,
)

if st.session_state.get("nivel_admin") != "A":
    st.error("Acceso restringido: esta sección es exclusiva para administradores.")
    st.stop()

st.title("☁️ Respaldos en la Nube y Seguridad")
st.caption("Copias cifradas con GPG (AES-256) y sincronizadas mediante rclone.")

estado = obtener_estado_sistema()
timer = estado["timer"]

col1, col2, col3, col4 = st.columns(4)
col1.metric("PostgreSQL", "Activo" if estado["postgres_activo"] else "Detenido")
col2.metric("Cifrado GPG", "Listo" if estado["gpg_listo"] else "Pendiente")
col3.metric(
    "Nube (rclone)",
    "Conectado" if estado["rclone_remoto_ok"] else ("Sin remoto" if estado["rclone_instalado"] else "No instalado"),
)
col4.metric("Timer diario", "Activo" if timer["activo"] else "Inactivo")

if timer["activo"]:
    st.info(f"Próxima ejecución automática: `{timer['proxima_ejecucion']}` | Destino: `{estado['rclone_remote'] or 'Sin definir'}`")
else:
    st.warning("El temporizador diario `kai-backup.timer` no está activo. Instálalo con `bash db/instalar_timer_backup.sh`.")

if not estado["env_existe"] or not estado["gpg_listo"] or not estado["rclone_remoto_ok"]:
    st.warning("Faltan pasos de configuración inicial (`db/backup.env`, `db/.gpg_passphrase` o `rclone config`). Consulta `db/RESTORE.md`.")

st.divider()

col_btn, col_info = st.columns([2, 5])
with col_btn:
    lanzar = st.button("🚀 Ejecutar respaldo ahora", type="primary", use_container_width=True)
with col_info:
    st.write("Genera un volcado `pg_dump -Fc`, lo cifra localmente y lo sube al remoto configurado.")

if lanzar:
    with st.spinner("Ejecutando respaldo cifrado y subiendo a la nube..."):
        ok, detalle = ejecutar_respaldo_manual()
    if ok:
        st.success("Respaldo completado y verificado correctamente.")
        st.code(detalle, language="text")
    else:
        st.error("No se pudo completar el respaldo.")
        st.code(detalle, language="text")

st.divider()
st.subheader("Historial reciente de respaldos")
historial = leer_historial_respaldos(limite=30)
if historial:
    df_hist = pd.DataFrame(historial)
    if "size_bytes" in df_hist.columns:
        df_hist["tamano"] = df_hist["size_bytes"].fillna(0).astype(int).map(formatear_tamano)
    columnas = [c for c in ["timestamp", "status", "filename", "tamano", "remote", "duration_seconds", "message"] if c in df_hist.columns]
    st.dataframe(df_hist[columnas], use_container_width=True, hide_index=True)
else:
    st.info("Aún no hay ejecuciones registradas en `backups/backup_history.jsonl`.")

tab_local, tab_nube = st.tabs(["💾 Copias locales", "☁️ Copias en la nube"])

with tab_local:
    locales = listar_respaldos_locales()
    if locales:
        st.dataframe(pd.DataFrame(locales)[["archivo", "tamano", "modificado"]], use_container_width=True, hide_index=True)
    else:
        st.info("No hay archivos `.dump.gpg` en la carpeta `backups/`.")

with tab_nube:
    if st.button("🔄 Actualizar lista en la nube"):
        remotos, err = listar_respaldos_nube()
        st.session_state["respaldos_nube_cache"] = (remotos, err)

    cache_nube = st.session_state.get("respaldos_nube_cache")
    if cache_nube is None:
        st.caption("Pulsa **Actualizar lista en la nube** para consultar los archivos remotos.")
    else:
        remotos, err = cache_nube
        if err:
            st.warning(err)
        elif remotos:
            st.dataframe(pd.DataFrame(remotos)[["archivo", "tamano", "modificado"]], use_container_width=True, hide_index=True)
        else:
            st.info("No se encontraron archivos `.dump.gpg` en el destino remoto.")

with st.expander("📖 Cómo restaurar una copia de seguridad"):
    st.markdown(
        """
        1. Descarga el archivo desde la nube (si no está en `backups/`): `rclone copy <remoto>/<archivo>.dump.gpg ./backups/`
        2. Descifra el respaldo: `gpg -d -o /tmp/restore.dump backups/<archivo>.dump.gpg`
        3. Restaura con PostgreSQL 18: `/usr/lib64/postgresql-18/bin/pg_restore -h localhost -p 5432 -U app_admin -d ferreteria_beta --clean --if-exists --no-owner --no-privileges /tmp/restore.dump`
        4. Elimina `/tmp/restore.dump` al finalizar.
        """
    )
