# Aggiornare il registratore mentre quello vecchio gira (Torino, 30/12/2026: "installato ma non e partito")
$ErrorActionPreference = 'Continue'
$t = Get-Content '.\test\registratore.ps1' -Raw; . ([scriptblock]::Create($t.Substring(0, $t.IndexOf("Titolo 'Preparo"))))
$bat = Join-Path $root 'manutenzione_negozi.bat'; $orig = [IO.File]::ReadAllText($bat); $att = 'Registratore blocchi cassa'
function Gira { @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { [string]$_.CommandLine -match 'registratore\.ps1"?\s*$' }) }
function Installa($k) { [IO.File]::WriteAllText($bat, $orig.Replace("#INIZIO_REGISTRATORE`r`n", "#INIZIO_REGISTRATORE`r`n# variante $k`r`n")); $t0 = Get-Date; $x = @(Bat 27); $r = @($x | Where-Object { $_ -match 'OK - acceso|NO - |ERRORE' }) -join ' / '; Write-Host ('   variante ' + $k + ', ' + [int]((Get-Date) - $t0).TotalSeconds + ' s: ' + $r.Trim()); $r }
Titolo 'prima installazione'
$r = Installa 0; Controlla 'acceso' ($r -match 'OK - acceso'); Start-Sleep 25
$p0 = @(Gira | ForEach-Object { $_.ProcessId }); Write-Host ('   processi: ' + ($p0 -join ' ') + ', attivita ' + (Get-ScheduledTask $att).State)
Titolo 'aggiornamento mentre gira, 8 volte'
$male = 0
foreach ($k in 1..8) {
    $prima = @(Gira | ForEach-Object { $_.ProcessId }); $r = Installa $k
    Start-Sleep 4; $dopo = @(Gira | ForEach-Object { $_.ProcessId }); $i = Get-ScheduledTaskInfo $att
    $bene = $r -match 'OK - acceso' -and $dopo.Count -eq 1 -and $prima -notcontains $dopo[0]; if (-not $bene) { $male++ }
    Write-Host ('      prima ' + ($prima -join ' ') + ', dopo ' + ($dopo -join ' ') + ', attivita ' + (Get-ScheduledTask $att).State + ', ultimo esito 0x{0:X}' -f $i.LastTaskResult)
    if (-not $dopo.Count) { Start-ScheduledTask $att; Start-Sleep 5; Write-Host ('      partita a mano: ' + @(Gira).Count) }
    Start-Sleep $(if ($k % 2) { 2 } else { 20 })
}
Controlla 'ogni volta riparte quello nuovo, uno solo' ($male -eq 0) ([string]$male + ' volte male su 8')
Titolo 'rilanciato senza cambiare niente: resta quello che gira'
$prima = @(Gira | ForEach-Object { $_.ProcessId }); $r = Installa 8; Controlla 'lo stesso processo' ($r -match 'OK - acceso' -and (@(Gira | ForEach-Object { $_.ProcessId }) -join ' ') -eq ($prima -join ' '))
Titolo 'spento a mano: il file lo riaccende'
Gira | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; $r = Installa 8; Controlla 'riacceso' ($r -match 'OK - acceso' -and @(Gira).Count -eq 1)
Titolo 'si ferma da solo (memoria, antivirus): riparte entro 10 minuti, senza un nuovo accesso a Windows'
$ta = Get-ScheduledTask $att; Write-Host ('   partenze: ' + (@($ta.Triggers | ForEach-Object { $_.CimClass.CimClassName + ' ogni ' + $_.Repetition.Interval }) -join ', '))
Start-Sleep 5; Gira | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; $t0 = Get-Date
while (-not @(Gira).Count -and ((Get-Date) - $t0).TotalMinutes -lt 12) { Start-Sleep 5 }
Controlla 'ripartito da solo' (@(Gira).Count -eq 1) ('dopo ' + [int]((Get-Date) - $t0).TotalSeconds + ' secondi')
Get-Content "$blocchi\registro_*.txt" | Select-Object -Last 30 | ForEach-Object { Write-Host ('   ' + $_) }
Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-TaskScheduler/Operational'; Id = 322, 324, 101, 103, 203 } -MaxEvents 20 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ('   ' + $_.TimeCreated.ToString('HH:mm:ss') + ' ' + $_.Id + ' ' + ([string]$_.Message -replace '\s+', ' ').Substring(0, 160)) }
Write-Host ''; Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
