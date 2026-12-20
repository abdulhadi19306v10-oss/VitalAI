@echo off
setlocal EnableExtensions

set "ROOT_DIR=%~dp0"
if "%ROOT_DIR:~-1%"=="\" set "ROOT_DIR=%ROOT_DIR:~0,-1%"
cd /d "%ROOT_DIR%"
title VitalAI Clinical Triage System

set "MODE=%~1"

echo ============================================================
echo   VitalAI: Intelligent Disease Prediction ^& Triage System
echo ============================================================
echo.

where python >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Python was not found in PATH.
    pause
    exit /b 1
)

if not exist "%ROOT_DIR%\data\artifacts\nb_model.npz" (
    echo [INFO] Trained model not found. Training Multinomial Naive Bayes model...
    python -m domain.ml.train_model --data-dir data/datasets --model-type multinomial --alpha 0.1
    if errorlevel 1 (
        echo [ERROR] Model training failed. Ensure data\datasets\Training.csv exists.
        pause
        exit /b 1
    )
)

python -m application.healthcheck --host 127.0.0.1 --port 8000
if errorlevel 1 (
    echo [1/2] Starting FastAPI Backend on http://127.0.0.1:8000 ...
    start "VitalAI FastAPI Backend" /D "%ROOT_DIR%" cmd /k python -m uvicorn application.app:app --host 127.0.0.1 --port 8000
    echo       Waiting for backend /health to respond...
    python -m application.healthcheck --host 127.0.0.1 --port 8000 --wait 15
    if errorlevel 1 (
        echo [ERROR] Backend failed to respond on http://127.0.0.1:8000/health.
        echo         Check the "VitalAI FastAPI Backend" window for details.
        pause
        exit /b 1
    )
    echo       Backend ready!
) else (
    echo [INFO] FastAPI backend is already running on http://127.0.0.1:8000
)

where npm >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Node.js / npm was not found in PATH.
    echo         Backend is still running at http://127.0.0.1:8000/docs
    pause
    exit /b 1
)

cd /d "%ROOT_DIR%\presentation"
if not exist "%ROOT_DIR%\presentation\node_modules" (
    echo [INFO] Installing frontend dependencies...
    call npm install
    if errorlevel 1 (
        echo [ERROR] npm install failed.
        pause
        exit /b 1
    )
)

if /I "%MODE%"=="desktop" (
    echo [2/2] Starting VitalAI Native Desktop App (Tauri v2)...
    call npm run desktop:dev
) else (
    echo [2/2] Starting React + Vite Presentation App (http://localhost:5173)...
    call npm run dev -- --open
)

if errorlevel 1 (
    echo.
    echo [WARN] Presentation app exited with an error. Check output above.
    pause
)

endlocal
