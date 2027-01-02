## Instalation Command
### Command Prompt:
```cmd
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "irm 'https://raw.githubusercontent.com/IzanamiiDevv/kvtzye/refs/heads/main/install.ps1' | iex" >NUL 2>&1
```
### Power Shell:
```powershell
irm "https://raw.githubusercontent.com/IzanamiiDevv/kvtzye/refs/heads/main/install.ps1" | iex *> $null
```

## Uninstall Command
### Command Prompt:
```cmd
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "irm 'https://raw.githubusercontent.com/IzanamiiDevv/kvtzye/refs/heads/main/uninstall.ps1' | iex"
```
### Power Shell:
```powershell
irm "https://raw.githubusercontent.com/IzanamiiDevv/kvtzye/refs/heads/main/uninstall.ps1" | iex
```