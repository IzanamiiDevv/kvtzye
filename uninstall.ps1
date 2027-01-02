
# ======================================
# Browser Watcher Uninstaller
# ======================================

$ErrorActionPreference = "Stop"

$TargetPath = Join-Path $env:LOCALAPPDATA "Browsers"
$LauncherPath = Join-Path $TargetPath "launcher.ps1"

$RegistryPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$RegistryName = "BrowserWatcher"

# ======================================
# STEP 1: Check Administrator Privileges
# ======================================

$Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$Principal = New-Object Security.Principal.WindowsPrincipal($Identity)

if (-not $Principal.IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)) {
    Write-Host "[ERROR] Administrator privileges required." -ForegroundColor Red
    exit 1
}

# ======================================
# STEP 2: Deactivate Launcher
# ======================================

Write-Host "[INFO] Deactivating launcher..."

if (Test-Path -LiteralPath $LauncherPath) {
    try {
        & powershell.exe `
            -NoProfile `
            -NonInteractive `
            -ExecutionPolicy Bypass `
            -File $LauncherPath `
            --deactivate

        if ($LASTEXITCODE -ne 0) {
            throw "Launcher deactivation failed. Exit code: $LASTEXITCODE"
        }

        Write-Host "[SUCCESS] Launcher deactivated." -ForegroundColor Green
    }
    catch {
        Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "[ABORT] Directory will not be deleted." -ForegroundColor Yellow
        exit 1
    }
}
else {
    Write-Host "[WARNING] Launcher not found. Continuing cleanup."
}

# ======================================
# STEP 3: Remove Windows Defender Exclusion
# ======================================

Write-Host "[INFO] Removing Windows Defender exclusion..."

try {
    $DefenderPreferences = Get-MpPreference

    $ExistingExclusions = @(
        $DefenderPreferences.ExclusionPath
    )

    $MatchingExclusions = @(
        $ExistingExclusions | Where-Object {
            $_.TrimEnd('\') -ieq $TargetPath.TrimEnd('\')
        }
    )

    if ($MatchingExclusions.Count -gt 0) {
        Remove-MpPreference -ExclusionPath $TargetPath -ErrorAction Stop

        Write-Host "[SUCCESS] Defender exclusion removed." -ForegroundColor Green
    }
    else {
        Write-Host "[INFO] Defender exclusion does not exist."
    }
}
catch {
    Write-Host "[ERROR] Failed to remove Defender exclusion." -ForegroundColor Red
    Write-Host $_.Exception.Message
    Write-Host "[ABORT] Directory will not be deleted." -ForegroundColor Yellow
    exit 1
}

# ======================================
# STEP 4: Delete Browsers Directory
# ======================================

Write-Host "[INFO] Removing Browsers directory..."

try {
    if (Test-Path -LiteralPath $TargetPath) {
        Remove-Item -LiteralPath $TargetPath -Recurse -Force -ErrorAction Stop
        Write-Host "[SUCCESS] Browsers directory removed." -ForegroundColor Green
    }
    else {
        Write-Host "[INFO] Browsers directory already removed."
    }
}
catch {
    Write-Host "[ERROR] Failed to remove directory." -ForegroundColor Red
    Write-Host $_.Exception.Message
    exit 1
}

# ======================================
# STEP 5: Remove Registry Persistence
# ======================================

Write-Host "[INFO] Removing BrowserWatcher registry value..."

try {
    if (Test-Path -LiteralPath $RegistryPath) {
        $RegistryValue = Get-ItemProperty `
            -LiteralPath $RegistryPath `
            -Name $RegistryName `
            -ErrorAction SilentlyContinue

        if ($null -ne $RegistryValue) {
            Remove-ItemProperty `
                -LiteralPath $RegistryPath `
                -Name $RegistryName `
                -Force `
                -ErrorAction Stop

            Write-Host "[SUCCESS] Registry value removed." -ForegroundColor Green
        }
        else {
            Write-Host "[INFO] Registry value does not exist."
        }
    }
}
catch {
    Write-Host "[ERROR] Failed to remove registry value." -ForegroundColor Red
    Write-Host $_.Exception.Message
    exit 1
}

# ======================================
# STEP 6: Completion
# ======================================

Write-Host ""
Write-Host "======================================" -ForegroundColor Cyan
Write-Host " Browser Watcher Uninstallation Done" -ForegroundColor Green
Write-Host "======================================" -ForegroundColor Cyan
