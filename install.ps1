
#requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$ForceUpdate
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$LogDirectory = Join-Path $env:LOCALAPPDATA "RustInstaller"
$LogFile = Join-Path $LogDirectory "install.log"

New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null

function Write-Log {
    param([string]$Message)

    $entry = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Add-Content -Path $LogFile -Value $entry
}

function Get-VersionNumber {
    param([string]$Text)

    if ($Text -match '(?<!\d)(\d+\.\d+\.\d+)(?!\d)') {
        return [version]$Matches[1]
    }

    throw "Could not parse Rust version."
}

function Get-LatestStableRustVersion {
    $url = "https://static.rust-lang.org/dist/channel-rust-stable.toml"

    $response = Invoke-WebRequest -Uri $url `
        -UseBasicParsing `
        -TimeoutSec 60

    $match = [regex]::Match(
        [string]$response.Content,
        '(?ms)^\[pkg\.rustc\]\s+.*?^version\s*=\s*"([^"]+)"'
    )

    if (-not $match.Success) {
        throw "Unable to retrieve latest Rust version."
    }

    return Get-VersionNumber $match.Groups[1].Value
}

function Get-InstalledRustVersion {
    $command = Get-Command rustc -ErrorAction SilentlyContinue

    if (-not $command) {
        return $null
    }

    $output = & $command.Source --version 2>$null

    if ($LASTEXITCODE -ne 0) {
        return $null
    }

    return Get-VersionNumber ($output -join " ")
}

function Invoke-HiddenProcess {
    param(
        [string]$FilePath,
        [string]$Arguments,
        [string]$Name
    )

    $stdout = Join-Path $env:TEMP "rust-$PID-out.log"
    $stderr = Join-Path $env:TEMP "rust-$PID-err.log"

    try {
        $process = Start-Process `
            -FilePath $FilePath `
            -ArgumentList $Arguments `
            -WindowStyle Hidden `
            -Wait `
            -PassThru `
            -RedirectStandardOutput $stdout `
            -RedirectStandardError $stderr

        if (Test-Path $stdout) {
            Get-Content $stdout | Add-Content $LogFile
        }

        if (Test-Path $stderr) {
            Get-Content $stderr | Add-Content $LogFile
        }

        if ($process.ExitCode -ne 0) {
            throw "$Name failed with exit code $($process.ExitCode)."
        }
    }
    finally {
        Remove-Item $stdout, $stderr -Force -ErrorAction SilentlyContinue
    }
}

function Install-Rustup {
    $architecture = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()

    switch ($architecture) {
        "X64"   { $target = "x86_64-pc-windows-msvc" }
        "Arm64" { $target = "aarch64-pc-windows-msvc" }
        "X86"   { $target = "i686-pc-windows-msvc" }
        default { throw "Unsupported architecture: $architecture" }
    }

    $url = "https://static.rust-lang.org/rustup/dist/$target/rustup-init.exe"
    $installer = Join-Path $env:TEMP "rustup-init-$PID.exe"

    Write-Log "Downloading Rustup for $architecture."

    Invoke-WebRequest `
        -Uri $url `
        -OutFile $installer `
        -UseBasicParsing `
        -TimeoutSec 120

    try {
        Write-Log "Installing Rust stable."

        Invoke-HiddenProcess `
            -FilePath $installer `
            -Arguments "-y --default-toolchain stable --profile default" `
            -Name "Rust installation"
    }
    finally {
        Remove-Item $installer -Force -ErrorAction SilentlyContinue
    }
}

try {
    Write-Log "Starting Rust installation check."

    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
        throw "Windows is required."
    }

    $latestVersion = Get-LatestStableRustVersion
    Write-Log "Latest stable Rust: $latestVersion"

    $rustup = Get-Command rustup -ErrorAction SilentlyContinue
    $installedVersion = Get-InstalledRustVersion

    if ($installedVersion) {
        Write-Log "Detected rustc: $installedVersion"
    }
    else {
        Write-Log "Rust compiler not detected."
    }

    $shouldUpdate = $true

    if (-not $rustup) {
        Install-Rustup
    }
    elseif ($installedVersion -and
        $installedVersion -ge $latestVersion -and
        -not $ForceUpdate) {

        Write-Log "Rust is already up to date."
        $shouldUpdate = $false
    }

    $cargoBin = Join-Path $env:USERPROFILE ".cargo\bin"

    if (Test-Path $cargoBin) {
        $env:PATH = "$cargoBin;$env:PATH"
    }

    $rustupPath = Join-Path $cargoBin "rustup.exe"

    if (-not (Test-Path $rustupPath)) {
        throw "Rustup executable not found."
    }

    if ($shouldUpdate) {
        Invoke-HiddenProcess `
            -FilePath $rustupPath `
            -Arguments "self update" `
            -Name "Rustup self-update"

        Invoke-HiddenProcess `
            -FilePath $rustupPath `
            -Arguments "update stable" `
            -Name "Rust stable update"
    }

    Invoke-HiddenProcess `
        -FilePath $rustupPath `
        -Arguments "default stable" `
        -Name "Setting stable toolchain"

    $env:PATH = "$cargoBin;$env:PATH"

    $finalVersion = Get-InstalledRustVersion

    if (-not $finalVersion) {
        throw "Rust verification failed."
    }

    if ($finalVersion -lt $latestVersion) {
        throw "Rust version is outdated after installation."
    }

    $cargo = Get-Command cargo -ErrorAction SilentlyContinue

    if (-not $cargo) {
        throw "Cargo was not found."
    }

    Write-Log "Rust installation/update completed successfully."
    Write-Log "Latest version: $latestVersion"
    Write-Log "Installed version: $finalVersion"

}
catch {
    Write-Log "ERROR: $($_.Exception.Message)"
    exit 1
}
