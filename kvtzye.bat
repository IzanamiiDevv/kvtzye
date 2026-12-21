@echo off
setlocal EnableExtensions
title KVTZYE CLI

set "ROOT=%~dp0"

if "%~1"=="" goto help

if /i "%~1"=="setup" goto setup
if /i "%~1"=="setup:payload" goto setup_payload
if /i "%~1"=="setup:listener" goto setup_listener
if /i "%~1"=="build" goto build
if /i "%~1"=="listen" goto listen
if /i "%~1"=="help" goto help

echo [ERROR] Unknown command: %~1
goto help

:setup
echo [KVTZYE] Installing all requirements...
call :install payload
if errorlevel 1 exit /b 1

call :install listener
if errorlevel 1 exit /b 1

echo [SUCCESS] Setup completed.
exit /b 0

:setup_payload
call :install payload
exit /b %errorlevel%

:setup_listener
call :install listener
exit /b %errorlevel%

:install
set "APP=%~1"

echo.
echo [SETUP] %APP%

if not exist "%ROOT%%APP%\.venv\Scripts\python.exe" (
    py -3 -m venv "%ROOT%%APP%\.venv"
    if errorlevel 1 exit /b 1
)

"%ROOT%%APP%\.venv\Scripts\python.exe" -m pip install --upgrade pip

if errorlevel 1 exit /b 1

"%ROOT%%APP%\.venv\Scripts\python.exe" -m pip install -r "%ROOT%%APP%\requirements.txt"

if errorlevel 1 exit /b 1

echo [SUCCESS] %APP% dependencies installed.
exit /b 0

:build
if "%~2"=="" (
    echo [ERROR] Hub URL is required.
    echo Usage: kvtzye build ^<hub-url^>
    exit /b 1
)

set "HUB_URL=%~2"
set "PYTHON=%ROOT%payload\.venv\Scripts\python.exe"

if not exist "%PYTHON%" (
    echo [ERROR] Payload environment missing.
    echo Run: kvtzye setup:payload
    exit /b 1
)

echo [BUILD] Preparing payload...

"%PYTHON%" -m pip install nuitka
if errorlevel 1 exit /b 1

"%PYTHON%" -c "import sys,pathlib; pathlib.Path(r'%ROOT%payload\build_config.py').write_text('HUB_URL = '+repr(sys.argv[1])+'\n')" "%HUB_URL%"

if errorlevel 1 exit /b 1

if not exist "%ROOT%dist" mkdir "%ROOT%dist"

pushd "%ROOT%payload"

"%PYTHON%" -m nuitka --onefile --output-dir="%ROOT%dist" --output-filename=payload.exe main.py

set "RESULT=%errorlevel%"
popd

if not "%RESULT%"=="0" (
    echo [ERROR] Payload compilation failed.
    exit /b %RESULT%
)

echo [SUCCESS] Payload compiled: dist\payload.exe
exit /b 0

:listen
if not exist "%ROOT%listener\.venv\Scripts\python.exe" (
    echo [ERROR] Listener environment missing.
    echo Run: kvtzye setup:listener
    exit /b 1
)

echo [LISTENER] Starting listener...
"%ROOT%listener\.venv\Scripts\python.exe" "%ROOT%listener\listener.py"
exit /b %errorlevel%

:help
echo.
echo KVTZYE CLI
echo.
echo Commands:
echo   kvtzye setup                 Install all requirements
echo   kvtzye setup:payload         Install payload requirements
echo   kvtzye setup:listener        Install listener requirements
echo   kvtzye build ^<hub-url^>      Build payload executable
echo   kvtzye listen                Start listener
echo   kvtzye help                  Show help
echo.
exit /b 0