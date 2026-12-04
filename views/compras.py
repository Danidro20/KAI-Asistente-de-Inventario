from datetime import date, timedelta
import xml.etree.ElementTree as ET
import pandas as pd
import streamlit as st
from sqlalchemy import text
from utils.db import get_connection, run_query

st.header("🚚 Compras y Cuentas por Pagar")

if st.session_state.get("nivel_admin") != "A":
    st.error("Esta sección es exclusiva para usuarios administradores.")
    st.stop()

if "cotizacion_compra" not in st.session_state:
    st.session_state.cotizacion_compra = []


def ejecutar_tx(sql: str, params: dict | None = None):
    conn = get_connection()
    with conn.session as session:
        result = session.execute(text(sql), params or {})
        session.commit()
        return result


def _parsear_xml_factura(xml_bytes: bytes) -> dict:
    """Extrae campos habituales de una factura electrónica XML (Ubl/DIAN o estructura genérica)."""
    root = ET.fromstring(xml_bytes)

    def buscar_texto(sufijos: list[str]) -> str:
        for elem in root.iter():
            tag_local = elem.tag.split("}")[-1].lower()
            if tag_local in sufijos and elem.text and elem.text.strip():
                return elem.text.strip()
        return ""

    def buscar_numero(sufijos: list[str]) -> float:
        raw = buscar_texto(sufijos)
        if not raw:
            return 0.0
        limpio = "".join(ch for ch in raw if ch.isdigit() or ch in ".,")
        if "," in limpio and "." in limpio:
            limpio = limpio.replace(".", "").replace(",", ".") if limpio.rfind(",") > limpio.rfind(".") else limpio.replace(",", "")
        elif "," in limpio:
            limpio = limpio.replace(",", ".")
        try:
            return float(limpio)
        except ValueError:
            return 0.0

    numero_fac = buscar_texto(["id", "cbc:id", "invoicenumber", "numerofactura"])
    nit_emisor = buscar_texto(["companyid", "nit", "identificacion", "taxlevelcode"])
    fecha_emi_str = buscar_texto(["issuedate", "fechaemision", "fecha"])
    total_val = buscar_numero(["payableamount", "taxinclusiveamount", "total", "valorapagar"])
    iva_val = buscar_numero(["taxamount", "iva"])

    fecha_emi = date.today()
    if fecha_emi_str:
        try:
            fecha_emi = date.fromisoformat(fecha_emi_str[:10])
        except ValueError:
            pass

    return {
        "numero_factura": numero_fac[:30],
        "nit_emisor": nit_emisor[:20],
        "fecha_emision": fecha_emi,
        "iva": max(0.0, iva_val),
        "total": max(0.0, total_val),
    }


locales_df = run_query("SELECT id_local, nombre_local FROM local ORDER BY id_local;")
dists_df = run_query(
    "SELECT nit, razon_social, dias_credito FROM distribuidor ORDER BY (nit = 'SIN-NIT'), razon_social;"
)
provs_df = run_query(
    """
    SELECT id_persona, nombre || ' ' || apellido || ' (' || rol || ')' AS etiqueta, nit_empresa
    FROM proveedor
    ORDER BY nombre, apellido;
    """
)
pres_compra_df = run_query(
    """
    SELECT
        pr.id_presentacion,
        pr.sku,
        p.nombre_producto,
        pr.nombre AS presentacion,
        pr.cantidad_base,
        p.unidad_base,
        ROUND(p.costo_promedio * pr.cantidad_base, 2) AS costo_ref
    FROM presentacion pr
    JOIN producto p ON p.sku = pr.sku
    WHERE pr.para_compra = TRUE
    ORDER BY p.nombre_producto, pr.cantidad_base;
    """
)

if locales_df.empty or dists_df.empty:
    st.warning("Debe existir al menos un local y un distribuidor registrado para gestionar compras.")
    st.stop()

tab_reg, tab_cot, tab_fac, tab_hist = st.tabs([
    "🧾 Registrar Compra (Manual / XML)",
    "🧮 Cotización / Caché",
    "⚠️ Facturas y Alertas",
    "📜 Historial",
])

# =====================================================================
# 1. REGISTRAR COMPRA (MANUAL O CON LECTOR XML DE FACTURA PROVEEDOR)
# =====================================================================
with tab_reg:
    st.subheader("Cargar XML de factura de proveedor (opcional)")
    xml_file = st.file_uploader("Subir factura electrónica del proveedor (.xml)", type=["xml"], key="xml_prov_up")

    datos_xml = {}
    if xml_file is not None:
        try:
            datos_xml = _parsear_xml_factura(xml_file.getvalue())
            st.success(
                f"XML leído — Factura: `{datos_xml.get('numero_factura') or '—'}` · "
                f"NIT emisor: `{datos_xml.get('nit_emisor') or '—'}` · "
                f"Total: `${datos_xml.get('total', 0):,.2f}`"
            )
        except Exception as e:
            st.warning(f"No se pudieron extraer todos los campos automáticamente del XML ({e}). Puedes completarlos a mano.")

    st.divider()
    st.subheader("Datos de la compra")

    c_loc, c_dist, c_fec = st.columns(3)
    with c_loc:
        id_local_sel = st.selectbox(
            "Local que recibe la mercancía*",
            options=locales_df["id_local"].tolist(),
            format_func=lambda x: locales_df.loc[locales_df["id_local"] == x, "nombre_local"].iloc[0],
            key="comp_local",
        )
    with c_dist:
        idx_dist = 0
        nit_xml = datos_xml.get("nit_emisor", "")
        if nit_xml and nit_xml in dists_df["nit"].values:
            idx_dist = int(dists_df.index[dists_df["nit"] == nit_xml][0])
        nit_dist_sel = st.selectbox(
            "Distribuidor*",
            options=dists_df["nit"].tolist(),
            index=idx_dist,
            format_func=lambda n: f"{dists_df.loc[dists_df['nit'] == n, 'razon_social'].iloc[0]} ({n})",
            key="comp_dist",
        )
    with c_fec:
        fecha_compra = st.date_input("Fecha de compra / recepción*", value=date.today(), key="comp_fecha")

    dias_cred_dist = int(dists_df.loc[dists_df["nit"] == nit_dist_sel, "dias_credito"].iloc[0])
    provs_dist_df = provs_df[provs_df["nit_empresa"] == nit_dist_sel]

    con_factura = st.checkbox(
        "Asociar a factura de proveedor (requerido si no eliges proveedor de contacto)",
        value=bool(xml_file is not None or nit_dist_sel != "SIN-NIT"),
    )

    id_prov_sel = None
    if not provs_dist_df.empty:
        opciones_prov = {0: "— Sin contacto específico —"}
        for _, r in provs_dist_df.iterrows():
            opciones_prov[int(r["id_persona"])] = r["etiqueta"]
        prov_elegido = st.selectbox(
            "Proveedor / contacto que surtió",
            options=list(opciones_prov.keys()),
            format_func=lambda k: opciones_prov[k],
        )
        if prov_elegido != 0:
            id_prov_sel = int(prov_elegido)

    datos_factura = None
    if con_factura:
        st.markdown("**Datos de `factura_proveedor`**")
        f1, f2, f3 = st.columns(3)
        num_factura = f1.text_input("Número de factura*", value=datos_xml.get("numero_factura", ""))
        nit_adq = f2.text_input("NIT adquiriente (ferretería)*", placeholder="Ej. 900123456-7")
        prioridad = f3.selectbox("Prioridad de pago*", options=[1, 2, 3], index=1, format_func=lambda p: {1: "1 - Alta", 2: "2 - Media", 3: "3 - Baja"}[p])

        f4, f5, f6, f7 = st.columns(4)
        fecha_emi = f4.date_input("Fecha emisión*", value=datos_xml.get("fecha_emision", fecha_compra))
        fecha_venc = f5.date_input("Fecha vencimiento*", value=fecha_emi + timedelta(days=max(0, dias_cred_dist)))
        iva_fac = f6.number_input("IVA ($)", min_value=0.0, value=float(datos_xml.get("iva", 0.0)), step=1000.0)
        total_fac = f7.number_input("Total factura ($)*", min_value=0.01, value=max(0.01, float(datos_xml.get("total", 1.0))), step=1000.0)

        datos_factura = {
            "numero_factura": num_factura.strip(),
            "nit_adq": nit_adq.strip(),
            "prioridad": int(prioridad),
            "fecha_emi": fecha_emi,
            "fecha_venc": fecha_venc,
            "iva": float(iva_fac),
            "total": float(total_fac),
        }

    st.markdown("**Productos comprados (`compra_producto`)**")
    if pres_compra_df.empty:
        st.warning("No hay presentaciones habilitadas para compra (`para_compra = TRUE`).")
    else:
        with st.form("form_registrar_compra"):
            id_pres_c = st.selectbox(
                "Presentación",
                options=pres_compra_df["id_presentacion"].tolist(),
                format_func=lambda x: (
                    f"{pres_compra_df.loc[pres_compra_df['id_presentacion'] == x, 'nombre_producto'].iloc[0]} — "
                    f"{pres_compra_df.loc[pres_compra_df['id_presentacion'] == x, 'presentacion'].iloc[0]} "
                    f"(Ref: ${float(pres_compra_df.loc[pres_compra_df['id_presentacion'] == x, 'costo_ref'].iloc[0]):,.0f})"
                ),
            )
            row_pres_c = pres_compra_df.loc[pres_compra_df["id_presentacion"] == id_pres_c].iloc[0]
            col_c1, col_c2 = st.columns(2)
            cant_c = col_c1.number_input("Cantidad de presentaciones", min_value=0.001, value=1.0, step=1.0, format="%.3f")
            val_u_c = col_c2.number_input(
                "Costo unitario neto por presentación ($)",
                min_value=0.0,
                value=float(row_pres_c["costo_ref"]),
                step=500.0,
                format="%.2f",
            )

            guardar_compra = st.form_submit_button("💾 Registrar compra", type="primary")

            if guardar_compra:
                try:
                    if not con_factura and id_prov_sel is None:
                        raise ValueError("Debes asociar una factura o seleccionar un proveedor de contacto (`ck_compra_origen`).")
                    if datos_factura is not None and (not datos_factura["numero_factura"] or not datos_factura["nit_adq"]):
                        raise ValueError("Completa el número de factura y el NIT adquiriente de la ferretería.")

                    conn = get_connection()
                    with conn.session as session:
                        id_fac_creada = None
                        if datos_factura is not None:
                            id_fac_creada = int(
                                session.execute(
                                    text(
                                        """
                                        INSERT INTO factura_proveedor (
                                            numero_factura, cc_nit_emisor, cc_nit_adquiriente,
                                            fecha_emision, fecha_vencimiento, recepcion_mercancia,
                                            iva, total_f_p, prioridad
                                        )
                                        VALUES (
                                            :num, :nit_e, :nit_a,
                                            :femi, :fvenc, :frec,
                                            :iva, :tot, :prio
                                        )
                                        RETURNING id_factura_prov;
                                        """
                                    ),
                                    {
                                        "num": datos_factura["numero_factura"],
                                        "nit_e": nit_dist_sel,
                                        "nit_a": datos_factura["nit_adq"],
                                        "femi": datos_factura["fecha_emi"],
                                        "fvenc": datos_factura["fecha_venc"],
                                        "frec": fecha_compra,
                                        "iva": datos_factura["iva"],
                                        "tot": datos_factura["total"],
                                        "prio": datos_factura["prioridad"],
                                    },
                                ).scalar_one()
                            )

                        id_compra_nueva = int(
                            session.execute(
                                text(
                                    """
                                    INSERT INTO compra (id_local, id_factura_prov, id_proveedor, fecha_compra)
                                    VALUES (:loc, :fac, :prov, :fec)
                                    RETURNING id_compra;
                                    """
                                ),
                                {
                                    "loc": int(id_local_sel),
                                    "fac": id_fac_creada,
                                    "prov": id_prov_sel,
                                    "fec": fecha_compra,
                                },
                            ).scalar_one()
                        )

                        session.execute(
                            text(
                                """
                                INSERT INTO compra_producto (id_compra, id_presentacion, cantidad_compra, valor_unitario)
                                VALUES (:cid, :pid, :cant, :vu);
                                """
                            ),
                            {
                                "cid": id_compra_nueva,
                                "pid": int(id_pres_c),
                                "cant": float(cant_c),
                                "vu": float(val_u_c),
                            },
                        )

                        session.commit()

                    st.success(f"Compra #{id_compra_nueva} registrada. Stock y costo promedio actualizados.")
                    st.rerun()
                except Exception as e:
                    st.error(f"No se pudo registrar la compra: {e}")

# =====================================================================
# 2. COTIZACIÓN / PRE-COMPRA EN CACHÉ (SIN GUARDAR EN BD HASTA CONVERTIR)
# =====================================================================
with tab_cot:
    st.subheader("Simulador de pedido desde catálogos vigentes (solo en sesión / caché)")
    st.caption(
        "Agrega artículos del catálogo para revisar el total estimado y descargar el resumen. "
        "Nada se guarda en PostgreSQL a menos que pulses **Convertir en compra**."
    )

    cat_vig_df = run_query(
        """
        SELECT
            v.id_item,
            v.nombre_catalogo,
            v.presentacion,
            v.distribuidor,
            ci.nit_empresa,
            v.sku,
            v.precio,
            v.fecha_vigencia
        FROM v_catalogo_vigente v
        JOIN catalogo_item ci ON ci.id_item = v.id_item
        ORDER BY v.nombre_catalogo, v.precio ASC;
        """
    )

    if cat_vig_df.empty:
        st.info("No hay ítems en `v_catalogo_vigente` todavía.")
    else:
        c_sel, c_cant, c_add = st.columns([4, 2, 2])
        with c_sel:
            item_cot_id = st.selectbox(
                "Ítem de catálogo",
                options=cat_vig_df["id_item"].tolist(),
                format_func=lambda i: (
                    f"{cat_vig_df.loc[cat_vig_df['id_item'] == i, 'nombre_catalogo'].iloc[0]} "
                    f"[{cat_vig_df.loc[cat_vig_df['id_item'] == i, 'presentacion'].iloc[0] or 'und'}] — "
                    f"{cat_vig_df.loc[cat_vig_df['id_item'] == i, 'distribuidor'].iloc[0]} "
                    f"(${float(cat_vig_df.loc[cat_vig_df['id_item'] == i, 'precio'].iloc[0]):,.0f})"
                ),
            )
        with c_cant:
            cant_cot = st.number_input("Cantidad", min_value=0.001, value=1.0, step=1.0, format="%.3f", key="cant_cot_in")
        with c_add:
            st.write("")
            st.write("")
            if st.button("➕ Agregar a cotización", use_container_width=True):
                r_item = cat_vig_df.loc[cat_vig_df["id_item"] == item_cot_id].iloc[0]
                st.session_state.cotizacion_compra.append(
                    {
                        "id_item": int(r_item["id_item"]),
                        "nit_empresa": r_item["nit_empresa"],
                        "distribuidor": r_item["distribuidor"],
                        "producto": r_item["nombre_catalogo"],
                        "presentacion": r_item["presentacion"] or "",
                        "sku": r_item["sku"],
                        "cantidad": float(cant_cot),
                        "precio_unitario": float(r_item["precio"]),
                        "subtotal": round(float(cant_cot) * float(r_item["precio"]), 2),
                    }
                )
                st.rerun()

    if st.session_state.cotizacion_compra:
        df_cot = pd.DataFrame(st.session_state.cotizacion_compra)
        st.dataframe(
            df_cot[["distribuidor", "producto", "presentacion", "sku", "cantidad", "precio_unitario", "subtotal"]],
            use_container_width=True,
            hide_index=True,
        )

        total_cot = float(df_cot["subtotal"].sum())
        presupuesto_disp = st.number_input(
            "Presupuesto / caja disponible para comparar ($)",
            min_value=0.0,
            value=0.0,
            step=10000.0,
        )

        k1, k2 = st.columns(2)
        k1.metric("Total estimado de la cotización", f"${total_cot:,.2f}")
        if presupuesto_disp > 0:
            restante = presupuesto_disp - total_cot
            k2.metric(
                "Diferencia vs. presupuesto",
                f"${restante:,.2f}",
                delta="Alcanza" if restante >= 0 else "Excede presupuesto",
            )

        csv_bytes = df_cot.to_csv(index=False).encode("utf-8-sig")
        b_dl, b_conv, b_clr = st.columns([2, 2, 1])

        with b_dl:
            st.download_button(
                "⬇️ Descargar cotización (.csv)",
                data=csv_bytes,
                file_name=f"cotizacion_compra_{date.today()}.csv",
                mime="text/csv",
                use_container_width=True,
            )

        with b_conv:
            # Solo se puede convertir directamente si todos los ítems tienen SKU emparejado y presentación de compra
            if st.button("🛒 Convertir en compra", type="primary", use_container_width=True):
                try:
                    nits_unicos = df_cot["nit_empresa"].unique().tolist()
                    if len(nits_unicos) != 1:
                        raise ValueError("Para convertir en una sola compra, todos los ítems deben ser del mismo distribuidor.")
                    if df_cot["sku"].isna().any():
                        raise ValueError("Todos los ítems deben tener un SKU emparejado en Catálogos antes de convertir en compra.")

                    conn = get_connection()
                    with conn.session as session:
                        # Busca proveedor de contacto asociado al distribuidor (si existe)
                        prov_row = session.execute(
                            text("SELECT id_persona FROM proveedor WHERE nit_empresa = :nit LIMIT 1;"),
                            {"nit": nits_unicos[0]},
                        ).fetchone()
                        if not prov_row:
                            raise ValueError("El distribuidor no tiene contacto de proveedor registrado ni factura creada.")

                        id_comp_conv = int(
                            session.execute(
                                text(
                                    """
                                    INSERT INTO compra (id_local, id_proveedor, fecha_compra)
                                    VALUES (:loc, :prov, CURRENT_DATE)
                                    RETURNING id_compra;
                                    """
                                ),
                                {"loc": int(id_local_sel), "prov": int(prov_row[0])},
                            ).scalar_one()
                        )

                        for _, fila_c in df_cot.iterrows():
                            pres_row = session.execute(
                                text(
                                    """
                                    SELECT id_presentacion FROM presentacion
                                    WHERE sku = :sku AND para_compra = TRUE
                                    ORDER BY cantidad_base ASC LIMIT 1;
                                    """
                                ),
                                {"sku": fila_c["sku"]},
                            ).fetchone()
                            if not pres_row:
                                raise ValueError(f"El SKU {fila_c['sku']} no tiene presentación habilitada para compra.")

                            session.execute(
                                text(
                                    """
                                    INSERT INTO compra_producto (id_compra, id_presentacion, cantidad_compra, valor_unitario)
                                    VALUES (:cid, :pid, :cant, :vu);
                                    """
                                ),
                                {
                                    "cid": id_comp_conv,
                                    "pid": int(pres_row[0]),
                                    "cant": float(fila_c["cantidad"]),
                                    "vu": float(fila_c["precio_unitario"]),
                                },
                            )

                        session.commit()

                    st.session_state.cotizacion_compra = []
                    st.success(f"Cotización convertida en la compra #{id_comp_conv}.")
                    st.rerun()
                except Exception as e:
                    st.error(f"No se pudo convertir en compra: {e}")

        with b_clr:
            if st.button("🗑️ Limpiar", use_container_width=True):
                st.session_state.cotizacion_compra = []
                st.rerun()
    else:
        st.info("Tu cotización en caché está vacía.")

# =====================================================================
# 3. FACTURAS PENDIENTES, ALERTAS Y ABONOS A PROVEEDORES
# =====================================================================
with tab_fac:
    st.subheader("Facturas de proveedores por pagar (alertas y prioridad)")
    fac_pend_df = run_query("SELECT * FROM v_facturas_por_pagar;")

    if fac_pend_df.empty:
        st.success("No hay facturas de proveedores con saldo pendiente.")
    else:
        n_venc = int((fac_pend_df["estado"] == "VENCIDA").sum())
        n_pronto = int((fac_pend_df["estado"] == "VENCE PRONTO").sum())
        saldo_total_prov = float(fac_pend_df["saldo"].sum())

        a1, a2, a3 = st.columns(3)
        a1.metric("Facturas vencidas", n_venc)
        a2.metric("Por vencer (<= 7 días)", n_pronto)
        a3.metric("Saldo total por pagar", f"${saldo_total_prov:,.2f}")

        if n_venc > 0:
            st.error(f"Alerta: tienes **{n_venc}** factura(s) vencida(s) con saldo pendiente.")
        elif n_pronto > 0:
            st.warning(f"Atención: tienes **{n_pronto}** factura(s) próximas a vencer en 7 días o menos.")

        st.dataframe(
            fac_pend_df.rename(
                columns={
                    "id_factura_prov": "ID Factura",
                    "distribuidor": "Distribuidor",
                    "numero_factura": "N.º Factura",
                    "fecha_vencimiento": "Vencimiento",
                    "prioridad": "Prioridad",
                    "total_f_p": "Total",
                    "abonado": "Abonado",
                    "saldo": "Saldo",
                    "dias_para_vencer": "Días",
                    "estado": "Estado",
                }
            ),
            use_container_width=True,
            hide_index=True,
        )

        st.divider()
        st.subheader("Registrar abono a factura de proveedor")
        with st.form("form_abono_prov"):
            fac_sel = st.selectbox(
                "Factura pendiente",
                options=fac_pend_df["id_factura_prov"].tolist(),
                format_func=lambda fid: (
                    f"{fac_pend_df.loc[fac_pend_df['id_factura_prov'] == fid, 'numero_factura'].iloc[0]} — "
                    f"{fac_pend_df.loc[fac_pend_df['id_factura_prov'] == fid, 'distribuidor'].iloc[0]} "
                    f"(Saldo: ${float(fac_pend_df.loc[fac_pend_df['id_factura_prov'] == fid, 'saldo'].iloc[0]):,.2f} · "
                    f"Prioridad {fac_pend_df.loc[fac_pend_df['id_factura_prov'] == fid, 'prioridad'].iloc[0]})"
                ),
            )
            saldo_fac = float(fac_pend_df.loc[fac_pend_df["id_factura_prov"] == fac_sel, "saldo"].iloc[0])
            ab1, ab2, ab3 = st.columns(3)
            valor_ab = ab1.number_input("Valor del abono ($)", min_value=0.01, max_value=saldo_fac, value=saldo_fac, step=1000.0)
            fecha_ab = ab2.date_input("Fecha del abono", value=date.today())
            medio_ab = ab3.selectbox("Medio de pago", ["EFECTIVO", "TRANSFERENCIA", "TARJETA", "OTRO"])
            nota_ab = st.text_input("Nota (opcional)")

            if st.form_submit_button("Registrar abono", type="primary"):
                try:
                    ejecutar_tx(
                        """
                        INSERT INTO abono_factura_proveedor (id_factura_prov, fecha_abono, valor, medio_pago, nota)
                        VALUES (:fid, :fec, :val, :mp, :nota);
                        """,
                        {
                            "fid": int(fac_sel),
                            "fec": fecha_ab,
                            "val": float(valor_ab),
                            "mp": medio_ab,
                            "nota": nota_ab.strip() or None,
                        },
                    )
                    st.success("Abono a proveedor registrado correctamente.")
                    st.rerun()
                except Exception as e:
                    st.error(f"No se pudo registrar el abono: {e}")

# =====================================================================
# 4. HISTORIAL DE COMPRAS
# =====================================================================
with tab_hist:
    hist_comp_df = run_query(
        """
        SELECT
            c.id_compra AS "Compra #",
            c.fecha_compra AS "Fecha",
            l.nombre_local AS "Local",
            COALESCE(fp.numero_factura, 'Sin factura') AS "Factura",
            COALESCE(d.razon_social, dp.razon_social, '—') AS "Distribuidor",
            COALESCE(pr.nombre || ' ' || pr.apellido, '—') AS "Contacto",
            COALESCE(SUM(cp.cantidad_compra * cp.valor_unitario), 0) AS "Valor neto"
        FROM compra c
        JOIN local l ON l.id_local = c.id_local
        LEFT JOIN factura_proveedor fp ON fp.id_factura_prov = c.id_factura_prov
        LEFT JOIN distribuidor d ON d.nit = fp.cc_nit_emisor
        LEFT JOIN proveedor pr ON pr.id_persona = c.id_proveedor
        LEFT JOIN distribuidor dp ON dp.nit = pr.nit_empresa
        LEFT JOIN compra_producto cp ON cp.id_compra = c.id_compra
        GROUP BY c.id_compra, c.fecha_compra, l.nombre_local, fp.numero_factura,
                 d.razon_social, dp.razon_social, pr.nombre, pr.apellido
        ORDER BY c.id_compra DESC
        LIMIT 50;
        """
    )
    if hist_comp_df.empty:
        st.info("No hay compras registradas todavía.")
    else:
        st.dataframe(hist_comp_df, use_container_width=True, hide_index=True)