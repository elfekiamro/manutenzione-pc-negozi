# prova: la variabile di sistema SPEGNI_PROVA arriva all attivita programmata dello spegnimento?
Write-Host ('ora del PC di prova: ' + (Get-Date).ToString('dd/MM/yyyy HH:mm') + ' ' + [TimeZoneInfo]::Local.Id)
Write-Host ('variabile di sistema: ' + [Environment]::GetEnvironmentVariable('SPEGNI_PROVA', 'Machine'))
& cmd.exe /c ".\manutenzione_negozi.bat 3"
Get-ScheduledTask -TaskName shutdown | ForEach-Object { Write-Host ('attivita: ' + $_.TaskName + ' ' + $_.Triggers[0].StartBoundary + ' -> prossima ' + ($_ | Get-ScheduledTaskInfo).NextRunTime) }
schtasks /Run /TN shutdown
Start-Sleep 40
Get-Content "C:\Manutenzione\log_$env:COMPUTERNAME.txt" -Tail 8
