
@echo off
setlocal EnableExtensions

set "PROJECT=%~dp0"
set "BIN=%PROJECT%bin/uacb"
set "SRC=%PROJECT%uac_bypass_src/src"
set "LOG=%PROJECT%build.log"
set "CC=x86_64-w64-mingw32-gcc"

if /i "%~1"=="build:uacb" goto build_uacb

echo Usage: kvtzye build:uacb
exit /b 1

:build_uacb
echo ========================================
echo         KVTZYE TEST BUILDER
echo ========================================

where %CC% >nul 2>&1
if errorlevel 1 (
    echo [ERROR] MinGW GCC not found.
    exit /b 1
)

if not exist "%SRC%\" (
    echo [ERROR] Source directory not found.
    exit /b 1
)

if not exist "%BIN%\" mkdir "%BIN%"

echo [BUILD] Starting test build...
echo Build started: %DATE% %TIME% > "%LOG%"
x86_64-w64-mingw32-gcc -std=c11 -O2 -Wall -Wextra -Werror -municode -o bin/uacb/ieaxi_uac-lab.exe uac_bypass_src/src/ieaxi_uac_lab.c -lkernel32 -ladvapi32
x86_64-w64-mingw32-gcc -shared -o bin/uacb/elevate_helper_lab.dll uac_bypass_src/src/elevate_helper.c -lole32 -loleaut32 -lkernel32 -lshell32 -Os -fno-ident -Wl,--kill-at,--enable-stdcall-fixup
x86_64-w64-mingw32-gcc -Os -fno-ident -fno-builtin -fno-stack-protector -nostdlib -Wl,--subsystem,windows -Wl,-e,entry -o bin/uacb/payload_token_probe.exe uac_bypass_src/src/payload_token_probe.c -lkernel32 -ladvapi32
x86_64-w64-mingw32-gcc -Os -fno-ident -fno-builtin -fno-stack-protector -nostdlib -Wl,--subsystem,windows -Wl,-e,entry -o bin/uacb/payload_shell_probe.exe uac_bypass_src/src/payload_shell_probe.c -lkernel32 -ladvapi32
x86_64-w64-mingw32-gcc -Os -fno-ident -fno-builtin -fno-stack-protector -nostdlib -Wl,--subsystem,windows -Wl,-e,entry -o bin/uacb/payload_ps_probe.exe uac_bypass_src/src/payload_ps_probe.c -lkernel32 -ladvapi32

for %%M in (POC SHELL PS) do (
    echo Building %%M...
    x86_64-w64-mingw32-gcc -Os -Wall -Wextra -Werror -fno-ident -fno-builtin -fno-stack-protector -nostdlib -Wl,--subsystem,windows -Wl,-e,entry -DSYSTEM_MODE_%%M -o "bin/uacb/payload_system_%%M.exe" uac_bypass_src/src/payload_system_launcher.c -lkernel32 -ladvapi32
)

if errorlevel 1 goto build_failed

echo [SUCCESS] Build completed.
echo Build completed: %DATE% %TIME% >> "%LOG%"

echo [BUILD] Extracting files...
set "ROOT=%~dp0"
set "SOURCE=%ROOT%bin\uacb"
set "PAYLOAD=%ROOT%payload"
set "OUTPUT=%PAYLOAD%\uacb.zip"
if not exist "%SOURCE%\" (
    echo [ERROR] Source folder not found:
    echo %SOURCE%
    exit /b 1
)

if not exist "%PAYLOAD%\" (
    mkdir "%PAYLOAD%"
    if errorlevel 1 (
        echo [ERROR] Failed to create payload folder.
        exit /b 1
    )
)

echo [INFO] Source: %SOURCE%
echo [INFO] Output: %OUTPUT%

if exist "%OUTPUT%" (
    echo [INFO] Removing previous archive...
    del /f /q "%OUTPUT%"
    if errorlevel 1 (
        echo [ERROR] Cannot remove existing archive.
        exit /b 1
    )
)

setlocal EnableExtensions

set "ROOT=%~dp0"
set "SOURCE=%ROOT%bin\uacb"
set "PAYLOAD=%ROOT%payload"
set "OUTPUT=%PAYLOAD%\uacb.zip"

echo ======================================
echo        UACB ZIP COMPILER
echo ======================================

if not exist "%SOURCE%\" (
    echo [ERROR] Source folder not found.
    exit /b 1
)

if not exist "%PAYLOAD%\" mkdir "%PAYLOAD%"

if exist "%OUTPUT%" (
    del /f /q "%OUTPUT%"
    if errorlevel 1 (
        echo [ERROR] Cannot remove existing archive.
        exit /b 1
    )
)

echo [INFO] Compressing uacb folder...

powershell.exe -NoProfile -NonInteractive -Command ^
    "Compress-Archive -Path '%SOURCE%' -DestinationPath '%OUTPUT%' -CompressionLevel Optimal -ErrorAction Stop"

if errorlevel 1 (
    echo [ERROR] Compression failed.
    exit /b 1
)

if not exist "%OUTPUT%" (
    echo [ERROR] ZIP file was not generated.
    exit /b 1
)

echo.
echo [SUCCESS] Compilation completed!
echo [OUTPUT] %OUTPUT%

for %%A in ("%OUTPUT%") do echo [SIZE] %%~zA bytes
exit /b 0

:build_failed
echo [ERROR] Build failed.
echo Build failed: %DATE% %TIME% >> "%LOG%"
exit /b 1
