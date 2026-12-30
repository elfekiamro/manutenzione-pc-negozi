# esperimento: le attivita di ogni giorno d estate (ora legale) partono alla stessa ora?
& tzutil /s 'W. Europe Standard Time'; [TimeZoneInfo]::ClearCachedData()
$az = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c exit'
$pr = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount
$t1 = New-ScheduledTaskTrigger -Daily -At '10:30'
$t2 = New-ScheduledTaskTrigger -Daily -At '10:30'; $t2.StartBoundary = (Get-Date -Format 'yyyy-MM-dd') + 'T10:30:00'
Register-ScheduledTask -TaskName 'Con fuso' -Action $az -Trigger $t1 -Principal $pr -Force | Out-Null
Register-ScheduledTask -TaskName 'Senza fuso' -Action $az -Trigger $t2 -Principal $pr -Force | Out-Null
function Prossime($quando) {
    foreach ($n in 'Con fuso', 'Senza fuso') {
        $r = @(& schtasks /Query /TN $n /FO LIST | Where-Object { $_ -match 'Next Run' }) -join ''
        Write-Host ('   ' + $quando + ' | ' + $n + ' (' + [string](Get-ScheduledTask -TaskName $n).Triggers[0].StartBoundary + ') -> ' + $r.Trim())
    }
}
Prossime ('inverno, ora del PC ' + (Get-Date).ToString('dd/MM/yyyy HH:mm'))
$sw = [Diagnostics.Stopwatch]::StartNew(); $vera = [DateTime]::UtcNow
Set-Date -Date ([datetime]'2027-07-01T09:00:00') | Out-Null
try { Prossime ('estate, ora del PC ' + (Get-Date).ToString('dd/MM/yyyy HH:mm')) }
finally { Set-Date -Date ($vera + $sw.Elapsed).ToLocalTime() | Out-Null; Start-Service w32time -ErrorAction SilentlyContinue; & w32tm /resync /force 2>&1 | Out-Null }
Prossime ('di nuovo adesso, ' + (Get-Date).ToString('dd/MM/yyyy HH:mm'))
