
param([switch]$Worker)

$ErrorActionPreference = "Stop"

if (Get-Variable PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue) {
    $PSNativeCommandUseErrorActionPreference = $false
}

$LogDirectory = Join-Path $env:LOCALAPPDATA "Browsers"
$LogFile = Join-Path $LogDirectory "log.txt"
$LockFile = Join-Path $LogDirectory "rust-install.lock"
$ScriptPath = [System.IO.Path]::GetFullPath($PSCommandPath)

New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null

function Write-Log {
    param([string]$Message)

    $Line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Add-Content -Path $LogFile -Value $Line
}

function Invoke-LoggedProcess {
    param(
        [Parameter(Mandatory)]
        [string]$Executable,

        [string[]]$Arguments = @(),

        [string]$Name = "Process"
    )

    $StdOut = Join-Path $LogDirectory "$Name-output.txt"
    $StdErr = Join-Path $LogDirectory "$Name-error.txt"

    Remove-Item $StdOut, $StdErr -Force -ErrorAction SilentlyContinue

    Write-Log "Starting $Name."

    $Process = Start-Process `
        -FilePath $Executable `
        -ArgumentList $Arguments `
        -Wait `
        -PassThru `
        -NoNewWindow `
        -RedirectStandardOutput $StdOut `
        -RedirectStandardError $StdErr

    foreach ($File in @($StdOut, $StdErr)) {
        if (Test-Path $File) {
            Get-Content $File | ForEach-Object {
                Write-Log $_
            }
        }
    }

    Write-Log "$Name exit code: $($Process.ExitCode)"

    if ($Process.ExitCode -ne 0) {
        throw "$Name failed with exit code $($Process.ExitCode)."
    }
}

function Get-LatestRustVersion {
    Write-Log "Checking latest stable Rust version."

    $Manifest = Invoke-RestMethod `
        -Uri "https://static.rust-lang.org/dist/channel-rust-stable.toml" `
        -TimeoutSec 60

    $RustSection = [regex]::Match(
        $Manifest,
        '(?ms)^\[pkg\.rustc\]\s*\r?\n(.*?)(?=^\[|\z)'
    )

    if (-not $RustSection.Success) {
        throw "Could not locate rustc package in the stable manifest."
    }

    $VersionMatch = [regex]::Match(
        $RustSection.Groups[1].Value,
        '(?m)^version\s*=\s*"([^"]+)"'
    )

    if (-not $VersionMatch.Success) {
        throw "Could not determine latest Rust version."
    }

    return $VersionMatch.Groups[1].Value
}

if (-not $Worker) {
    $LauncherMutex = [System.Threading.Mutex]::new(
        $false,
        "Local\RustInstallLauncher"
    )

    $HasMutex = $false

    try {
        try {
            $HasMutex = $LauncherMutex.WaitOne()
        }
        catch [System.Threading.AbandonedMutexException] {
            $HasMutex = $true
        }

        Write-Host "Checking for existing Rust installation processes..."

        $Processes = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'"

        foreach ($Existing in $Processes) {
            if ($Existing.ProcessId -eq $PID) {
                continue
            }

            $CommandLine = $Existing.CommandLine

            if (
                $CommandLine -and
                $CommandLine.Contains($ScriptPath) -and
                $CommandLine -match '(?i)(?:^|\s)-Worker(?:\s|$)'
            ) {
                Write-Host "Terminating previous worker PID $($Existing.ProcessId)..."

                & taskkill.exe /PID $Existing.ProcessId /T /F 2>&1 | Out-Null
            }
        }

        Start-Sleep -Milliseconds 1500

        Write-Host "Clearing previous installation logs..."

        Get-ChildItem -LiteralPath $LogDirectory -File |
            Where-Object {
                $_.Name -eq "log.txt" -or
                $_.Name -match '^rustup(?:-installer)?-(?:output|error)\.txt$'
            } |
            Remove-Item -Force

        Write-Host "Starting fresh Rust installation worker..."

        $Arguments = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$ScriptPath`" -Worker"

        $Process = Start-Process `
            -FilePath "powershell.exe" `
            -ArgumentList $Arguments `
            -WindowStyle Minimized `
            -PassThru

        Write-Host "Worker started. PID: $($Process.Id)"
        Write-Host "Log: $LogFile"
    }
    catch {
        Write-Error "Launcher failed: $($_.Exception.Message)"
        exit 1
    }
    finally {
        if ($HasMutex) {
            $LauncherMutex.ReleaseMutex()
        }

        $LauncherMutex.Dispose()
    }

    exit
}

$Lock = $null

try {
    try {
        $Lock = [System.IO.File]::Open(
            $LockFile,
            [System.IO.FileMode]::OpenOrCreate,
            [System.IO.FileAccess]::ReadWrite,
            [System.IO.FileShare]::None
        )
    }
    catch {
        Write-Log "Worker lock unavailable. Exiting."
        exit 1
    }

    Write-Log "========================================"
    Write-Log "Starting Rust installation/update."

    $CargoBin = Join-Path $env:USERPROFILE ".cargo\bin"
    $Rustup = Join-Path $CargoBin "rustup.exe"
    $Rustc = Join-Path $CargoBin "rustc.exe"

    $env:Path = "$CargoBin;$env:Path"

    $LatestVersion = Get-LatestRustVersion
    Write-Log "Latest stable Rust version: $LatestVersion"

    if (Test-Path $Rustup) {
        $InstalledVersion = if (Test-Path $Rustc) {
            (& $Rustc --version 2>&1 | Out-String).Trim()
        }
        else {
            "rustc unavailable"
        }

        Write-Log "Existing Rust installation: $InstalledVersion"

        Invoke-LoggedProcess `
            -Executable $Rustup `
            -Arguments @("update", "stable") `
            -Name "rustup"
    }
    else {
        Write-Log "Rustup not found. Downloading official installer."

        $Installer = Join-Path $LogDirectory "rustup-init.exe"

        Invoke-WebRequest `
            -Uri "https://win.rustup.rs/x86_64" `
            -OutFile $Installer `
            -TimeoutSec 120 `
            -UseBasicParsing

        if (-not (Test-Path $Installer)) {
            throw "Rustup installer download failed."
        }

        Invoke-LoggedProcess `
            -Executable $Installer `
            -Arguments @(
                "-y",
                "--default-toolchain", "stable",
                "--profile", "default"
            ) `
            -Name "rustup-installer"
    }

    if (-not (Test-Path $Rustc)) {
        throw "Rust installation finished, but rustc.exe was not found."
    }

    $FinalVersion = (& $Rustc --version 2>&1 | Out-String).Trim()

    Write-Log "Final Rust version: $FinalVersion"
    Write-Log "Installation/update completed successfully."
    Write-Log "========================================"
}
catch {
    Write-Log "ERROR: $($_.Exception.Message)"
    Write-Log "Installation/update failed."
    exit 1
}
finally {
    if ($null -ne $Lock) {
        $Lock.Dispose()
    }
}
