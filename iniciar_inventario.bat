@echo off
title KAI: Asistente de Inventario
cd /d "%~dp0"

REM Activa el entorno virtual si existe
if exist ".venv\Scripts\python.exe" (
    ".venv\Scripts\python.exe" -m streamlit run app.py --server.headless false
    exit
) else (
    echo No se encontro el entorno virtual ".venv" en esta carpeta.
    pause
    exit /b 1
)