# esperimento: un attivita creata PRIMA di cambiare il fuso orario a che ora parte davvero?
function Crea($n, $minuti) {
    $st = (Get-Date).AddMinutes($minuti).ToString('HH:mm')
    & cmd.exe /c ('schtasks /Create /TN "' + $n + '" /TR "cmd.exe /c echo %TIME% >> C:\prova_' + $n + '.txt" /SC DAILY /ST ' + $st + ' /RU SYSTEM /RL HIGHEST /F') | Out-Null
    Write-Host ('   creata ' + $n + ' per le ' + $st + ' (ora UTC ' + [DateTime]::UtcNow.ToString('HH:mm:ss') + ', fuso ' + (& tzutil /g) + ')')
}
function Stato {
    foreach ($n in 'A', 'B', 'C', 'D') {
        $t = Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue; if (-not $t) { continue }
        $i = $t | Get-ScheduledTaskInfo
        $f = 'C:\prova_' + $n + '.txt'
        Write-Host ('   ' + $n + ': esito ' + $i.LastTaskResult + ' | file ' + $(if (Test-Path $f) { (Get-Item $f).LastWriteTimeUtc.ToString('HH:mm:ss') + ' UTC' } else { 'non scritto' }) + ' | prossima (come la vede Windows) ' + ((& schtasks /Query /TN $n /FO LIST) -match 'Next Run|Prossima' -join ''))
    }
}
Write-Host ('fuso iniziale: ' + (& tzutil /g) + '  ora ' + (Get-Date).ToString('HH:mm:ss'))
# A: come lo spegnimento adesso (creata, poi cambia il fuso). Deve partire tra 4 minuti di orologio vero?
Crea 'A' 4
# C: ora che nel fuso nuovo cade tra 6 minuti (cioe 60 minuti in piu di adesso): se Windows rifa il conto parte tra 6 minuti
Crea 'C' 66
& tzutil /s 'W. Europe Standard Time'
[TimeZoneInfo]::ClearCachedData()
Write-Host ('fuso cambiato: ' + (& tzutil /g) + '  ora ' + (Get-Date).ToString('HH:mm:ss') + '  UTC ' + [DateTime]::UtcNow.ToString('HH:mm:ss'))
# B: creata dopo il cambio, tra 4 minuti
Crea 'B' 4
Stato
for ($k = 0; $k -lt 10; $k++) { Start-Sleep 60; Write-Host ('--- UTC ' + [DateTime]::UtcNow.ToString('HH:mm:ss')); Stato }
Write-Host 'Eventi del Task Scheduler:'
Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-TaskScheduler/Operational'; StartTime = (Get-Date).AddMinutes(-20) } -ErrorAction SilentlyContinue | Where-Object { $_.Message -match '\\(A|B|C)\b' } | Sort-Object TimeCreated | ForEach-Object { '   ' + $_.TimeCreated.ToUniversalTime().ToString('HH:mm:ss') + ' UTC  ' + $_.Id + ' ' + ($_.Message -split "`n")[0] } | Write-Host
