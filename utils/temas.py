import streamlit as st

TEMAS = {
    "claro": {
        "bg_app": "#f0f1ec",
        "bg_card": "#FFFFFF",
        "bg_input": "#FFFFFF",
        "bg_sidebar": "#5c9ac5",
        "text_main": "#111827",
        "text_muted": "#475569",
        "placeholder": "#64748B",
        "text_sidebar": "#FFFFFF",
        "border": "#CBD5E1",
        "accent": "#5c9ac5",
        "accent_hover": "#1E4E8C",
        "yellow_brand": "#5c9ac5",
        "btn_text": "#FFFFFF",
        "sec_btn_bg": "#E2E8F0",
        "sec_btn_text": "#0F172A",
        "banner_bg": "#FFFFFF",
    },
    "oscuro": {
        "bg_app": "#0F172A",
        "bg_card": "#1E293B",
        "bg_input": "#162033",
        "bg_sidebar": "#132238",
        "text_main": "#F8FAFC",
        "text_muted": "#94A3B8",
        "placeholder": "#94A3B8",
        "text_sidebar": "#F8FAFC",
        "border": "#5c9ac5",
        "accent": "#ffff33",
        "accent_hover": "#E6E600",
        "yellow_brand": "#ffff33",
        "btn_text": "#0F172A",
        "sec_btn_bg": "#24344D",
        "sec_btn_text": "#F8FAFC",
        "banner_bg": "#1E293B",
    },
}


def init_tema():
    if "modo_tema" not in st.session_state:
        st.session_state.modo_tema = "claro"


def aplicar_tema(ocultar_sidebar: bool = False):
    init_tema()
    t = TEMAS[st.session_state.modo_tema]

    sidebar_css = (
        """
        [data-testid="stSidebar"] { display: none !important; }
        [data-testid="collapsedControl"] { display: none !important; }
        [data-testid="stSidebarCollapseButton"] { display: none !important; }
        """
        if ocultar_sidebar
        else f"""
        [data-testid="stSidebar"] {{
            background-color: {t["bg_sidebar"]} !important;
            border-right: 1px solid {t["border"]};
        }}
        [data-testid="stSidebar"] * {{
            color: {t["text_sidebar"]} !important;
        }}
        [data-testid="stSidebarCollapseButton"] button,
        [data-testid="collapsedControl"] button {{
            color: {t["text_main"]} !important;
        }}

        /* Mantener el header del sidebar en fila para alinear << y Salir */
        [data-testid="stSidebarHeader"] {{
            display: flex !important;
            align-items: center !important;
            justify-content: space-between !important;
            min-height: 3.5rem !important;
            padding-top: 0.25rem !important;
            padding-bottom: 0.25rem !important;
        }}

        /* Fijar el botón Salir en la parte superior del sidebar, junto a << */
        .st-key-btn_logout_sidebar {{
            position: fixed !important;
            top: 0.55rem !important;
            left: 4.2rem !important;
            z-index: 100 !important;
            width: auto !important;
        }}

        .st-key-btn_logout_sidebar button {{
            padding: 0.2rem 0.65rem !important;
            min-height: 2rem !important;
            font-size: 0.82rem !important;
            line-height: 1.2 !important;
            white-space: nowrap !important;
        }}
        """
    )

    st.markdown(
        f"""
        <style>
            /* Fondo general y textos */
            .stApp {{
                background-color: {t["bg_app"]} !important;
                color: {t["text_main"]} !important;
            }}
            h1, h2, h3, h4, label, .stMarkdown p {{
                color: {t["text_main"]} !important;
            }}
            .stCaption, [data-testid="stCaptionContainer"] {{
                color: {t["text_muted"]} !important;
            }}

            /* Header nativo transparente para que no tape ni haga flashear el banner */
            header[data-testid="stHeader"] {{
                background: transparent !important;
                border-bottom: none !important;
                height: 3.5rem !important;
                z-index: 100 !important;
            }}
            header[data-testid="stHeader"] > div:first-child {{
                background: transparent !important;
            }}

            /* Banner fijo siempre visible, al lado del botón >> / << */
            .top-banner-ferreteria {{
                position: fixed;
                top: 0;
                left: 0;
                right: 0;
                height: 3.5rem;
                z-index: 90;
                display: flex;
                align-items: center;
                justify-content: space-between;
                padding: 0 8rem 0 3.75rem;
                background-color: {t["banner_bg"]} !important;
                border-bottom: 1px solid {t["border"]};
                box-sizing: border-box;
            }}
            .top-banner-left {{
                display: flex;
                align-items: center;
                gap: 0.65rem;
                font-weight: 700;
                font-size: 0.98rem;
                color: {t["text_main"]} !important;
                white-space: nowrap;
            }}
            .top-banner-user {{
                font-weight: 500;
                font-size: 0.88rem;
                color: {t["text_muted"]} !important;
                white-space: nowrap;
            }}
            .block-container {{
                padding-top: 4.5rem !important;
            }}

            /* Tarjetas y formularios */
            [data-testid="stForm"], [data-testid="stVerticalBlockBorderWrapper"] {{
                background-color: {t["bg_card"]} !important;
                border-color: {t["border"]} !important;
                border-radius: 12px !important;
            }}

            /* Inputs de texto y número */
            [data-testid="stTextInput"] input,
            [data-testid="stNumberInput"] input {{
                background-color: {t["bg_input"]} !important;
                color: {t["text_main"]} !important;
                -webkit-text-fill-color: {t["text_main"]} !important;
                border: 1px solid {t["border"]} !important;
                border-radius: 8px !important;
            }}
            [data-testid="stTextInput"] input::placeholder,
            [data-testid="stNumberInput"] input::placeholder {{
                color: {t["placeholder"]} !important;
                -webkit-text-fill-color: {t["placeholder"]} !important;
                opacity: 1 !important;
            }}

            /* Botones - y + dentro de st.number_input */
            [data-testid="stNumberInput"] button {{
                background-color: {t["sec_btn_bg"]} !important;
                color: {t["sec_btn_text"]} !important;
                border-color: {t["border"]} !important;
            }}
            [data-testid="stNumberInput"] button svg {{
                fill: {t["sec_btn_text"]} !important;
            }}

            /* Selectbox (valor seleccionado y menú desplegable) */
            [data-testid="stSelectbox"] [data-baseweb="select"] > div {{
                background-color: {t["bg_input"]} !important;
                border-color: {t["border"]} !important;
                border-radius: 8px !important;
            }}
            [data-testid="stSelectbox"] [data-baseweb="select"] span,
            [data-testid="stSelectbox"] [data-baseweb="select"] div {{
                color: {t["text_main"]} !important;
                -webkit-text-fill-color: {t["text_main"]} !important;
            }}
            [data-testid="stSelectbox"] svg {{
                fill: {t["text_main"]} !important;
            }}
            div[data-baseweb="popover"] ul[role="listbox"] {{
                background-color: {t["bg_card"]} !important;
                border: 1px solid {t["border"]} !important;
            }}
            div[data-baseweb="popover"] li[role="option"] {{
                color: {t["text_main"]} !important;
            }}
            div[data-baseweb="popover"] li[role="option"]:hover,
            div[data-baseweb="popover"] li[aria-selected="true"] {{
                background-color: {t["yellow_brand"]} !important;
                color: #0F172A !important;
            }}

            /* Pestañas (st.tabs) con amarillo al pasar el mouse y seleccionada */
            [data-testid="stTabs"] button[data-baseweb="tab"],
            [data-testid="stTabs"] button[data-baseweb="tab"] * {{
                color: {t["text_muted"]} !important;
                font-weight: 600 !important;
                opacity: 1 !important;
            }}

            [data-testid="stTabs"] button[data-baseweb="tab"]:hover,
            [data-testid="stTabs"] button[data-baseweb="tab"]:hover * {{
                color: {t["yellow_brand"]} !important;
            }}

            [data-testid="stTabs"] button[data-baseweb="tab"][aria-selected="true"],
            [data-testid="stTabs"] button[data-baseweb="tab"][aria-selected="true"] * {{
                color: {t["yellow_brand"]} !important;
            }}

            /* Línea indicadora debajo de la pestaña activa */
            [data-testid="stTabs"] [data-baseweb="tab-highlight"],
            [data-testid="stTabs"] div[data-baseweb="tab-border"] ~ div {{
                background-color: {t["yellow_brand"]} !important;
            }}

            /* Botones secundarios ("Añadir", "Vaciar carrito", etc.) */
            .stButton > button:not([kind="primary"]),
            .stFormSubmitButton > button:not([kind="primary"]) {{
                background-color: {t["sec_btn_bg"]} !important;
                color: {t["sec_btn_text"]} !important;
                border: 1px solid {t["border"]} !important;
                border-radius: 8px !important;
                font-weight: 600 !important;
            }}
            .stButton > button:not([kind="primary"]):hover,
            .stFormSubmitButton > button:not([kind="primary"]):hover {{
                background-color: {t["yellow_brand"]} !important;
                color: #0F172A !important;
                border-color: {t["yellow_brand"]} !important;
            }}

            /* Botones primarios ("Entrar", "Registrar y cerrar venta", etc.) */
            .stButton > button[kind="primary"],
            .stFormSubmitButton > button[kind="primary"] {{
                background-color: {t["accent"]} !important;
                color: {t["btn_text"]} !important;
                border: none !important;
                border-radius: 8px !important;
                font-weight: 700 !important;
            }}
            .stButton > button[kind="primary"]:hover,
            .stFormSubmitButton > button[kind="primary"]:hover {{
                background-color: {t["accent_hover"]} !important;
            }}

            {sidebar_css}
        </style>
        """,
        unsafe_allow_html=True,
    )
