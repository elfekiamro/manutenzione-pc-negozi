# Installazione VERA di SQL Server 2025 Express e SSMS 22 (opzione 10, PC nuovo principale) con il firewall ACCESO
# Domanda: serve spegnere il firewall per installare SQL e SSMS?
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$bat = Join-Path $root 'manutenzione_negozi.bat'
$script:falliti = 0
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:falliti++ } }
function StatoFw { (Get-NetFirewallProfile | ForEach-Object { $_.Name + '=' + $_.Enabled + '(in:' + $_.DefaultInboundAction + ' out:' + $_.DefaultOutboundAction + ')' }) -join '  ' }

Titolo 'PRIMA'
# Chrome c e gia sui PC di prova: lo tolgo, cosi l opzione 10 lo deve installare davvero
$ch = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq 'Google Chrome' })
foreach ($c in $ch) {
    Write-Host ('   tolgo Chrome: ' + $c.UninstallString)
    if ($c.UninstallString -match 'MsiExec.*(\{[0-9A-Fa-f-]+\})') { Start-Process msiexec.exe -ArgumentList '/x', $Matches[1], '/qn', '/norestart' -Wait }
    elseif ($c.UninstallString -match '^"?([^"]+setup\.exe)"?\s*(.*)$') { Start-Process $Matches[1] -ArgumentList ($Matches[2] + ' --force-uninstall') -Wait }
}
Start-Sleep 5
Write-Host ('   Chrome ancora presente: ' + ((Test-Path 'C:\Program Files\Google\Chrome\Application\chrome.exe') -or (Test-Path 'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe')))
netsh advfirewall set allprofiles state on | Out-Null
Write-Host ('   firewall: ' + (StatoFw))
Write-Host ('   SQL gia presente: ' + [bool](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue))
Write-Host ('   Defender tempo reale: ' + (Get-MpComputerStatus -ErrorAction SilentlyContinue).RealTimeProtectionEnabled)

function Opzione10($titolo) {
    Titolo $titolo
    Write-Host ('   firewall: ' + (StatoFw))
    $amb = @{ NUOVO_RUOLO = 'P'; NUOVO_NEGOZIO = 'Tartini'; NUOVO_NOMEPC = $env:COMPUTERNAME; NUOVO_UTENTE = 'negozio'; NUOVO_PASSWORD = 'Cassa#Rete2026x'; NUOVO_IPFISSO = 'NO'; NUOVO_SAPW = 'Sa.Prova.2026!x'; NUOVO_SALTA_NET35 = '1' }
    foreach ($k in $amb.Keys) { [Environment]::SetEnvironmentVariable($k, $amb[$k], 'Process') }
    $t0 = Get-Date
    $out = Join-Path $env:TEMP 'fw_installa.txt'
    & cmd.exe /c "`"$bat`" 24" *> $out
    $t = Get-Content $out
    $t | Where-Object { $_ -ne '' } | ForEach-Object { '   | ' + ($_ -replace [char]12, '') } | Write-Host
    Write-Host ('   (' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min)')
    Write-Host '   --- log di installazione SQL ---'
    Get-ChildItem 'C:\Program Files\Microsoft SQL Server' -Recurse -Filter 'Summary*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 2 | ForEach-Object {
        Write-Host ('   file: ' + $_.FullName)
        Get-Content $_.FullName -TotalCount 60 | Where-Object { $_.Trim() } | ForEach-Object { '   summary| ' + $_ } | Write-Host
    }
    Get-ChildItem 'C:\Program Files\Microsoft SQL Server' -Recurse -Filter 'Detail.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1 | ForEach-Object {
        Select-String -Path $_.FullName -Pattern 'error|exception|firewall|fail' -SimpleMatch:$false | Select-Object -Last 40 | ForEach-Object { '   detail| ' + $_.Line.Substring(0, [math]::Min(250, $_.Line.Length)) } | Write-Host
    }
    if (-not (SqlCe)) {
        & fsutil fsinfo sectorinfo C: | Where-Object { $_ -match 'Sector|Atomicity' } | ForEach-Object { '   disco| ' + $_.Trim() } | Write-Host
        Get-ChildItem 'C:\Program Files\Microsoft SQL Server' -Recurse -Filter 'ERRORLOG' -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { Get-Content $_.FullName -Tail 25 | ForEach-Object { '   errorlog| ' + $_ } | Write-Host }
    }
    Get-ChildItem $env:TEMP -Filter 'SqlSetup*.log' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 2 | ForEach-Object { Get-Content $_.FullName -Tail 15 | ForEach-Object { '   sqlsetup| ' + $_ } | Write-Host }
    $t
}
function SqlCe { [bool](@(Get-Service 'MSSQL$*' -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' }).Count) }
$testo = Opzione10 'OPZIONE 10 con firewall ACCESO (1a volta)'
$primaOk = SqlCe
Controlla 'SQL installato al primo colpo col firewall ACCESO' $primaOk
if (-not $primaOk) {
    $testo = Opzione10 'OPZIONE 10 con firewall ACCESO (2a volta, per vedere se e sempre cosi)'
    $secondaOk = SqlCe
    Write-Host ('   2a volta col firewall acceso: ' + $secondaOk)
    if (-not $secondaOk) {
        netsh advfirewall set allprofiles state off | Out-Null
        $testo = Opzione10 'OPZIONE 10 con firewall SPENTO (come fa Amro)'
        Write-Host ('   col firewall spento: ' + (SqlCe))
        netsh advfirewall set allprofiles state on | Out-Null
    }
}

Titolo 'DOPO'
Write-Host ('   firewall: ' + (StatoFw))
$ist = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue)
$nomi = @($ist.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { $_.Name + '=' + $_.Value })
Write-Host ('   istanze: ' + ($nomi -join ', '))
$svc = @(Get-Service 'MSSQL$*' -ErrorAction SilentlyContinue)
Write-Host ('   servizi: ' + (($svc | ForEach-Object { $_.Name + ' ' + $_.Status }) -join ', '))
$ssms = @(Get-ChildItem 'C:\Program Files\Microsoft SQL Server Management Studio 22' -Recurse -Filter 'Ssms.exe' -ErrorAction SilentlyContinue)
$sum = Get-ChildItem 'C:\Program Files\Microsoft SQL Server\*\Setup Bootstrap\Log\Summary.txt' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($sum) { Get-Content $sum.FullName -TotalCount 12 | ForEach-Object { '   summary| ' + $_ } | Write-Host; Select-String -Path $sum.FullName -Pattern 'Firewall' -Context 0, 2 | ForEach-Object { '   regola setup| ' + $_.Line.Trim() + ' ' + (($_.Context.PostContext | ForEach-Object { $_.Trim() }) -join ' ') } | Write-Host }
Get-ChildItem 'C:\Program Files\Microsoft SQL Server\*\Setup Bootstrap\Log' -Recurse -Filter 'SystemConfigurationCheck_Report.htm' -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { $h = Get-Content $_.FullName -Raw; if ($h -match '(?s)FirewallRule.{0,600}') { '   check firewall| ' + (($Matches[0] -replace '<[^>]+>', ' ' -replace '\s+', ' ').Substring(0, [math]::Min(400, ($Matches[0] -replace '<[^>]+>', ' ' -replace '\s+', ' ').Length))) } } | Write-Host
Controlla 'SQL Server installato' ($nomi.Count -gt 0)
$lng = ''; $sal = ''
try {
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=.\RETAIL;Database=master;Integrated Security=True;Connect Timeout=30'; $cn.Open(); $c = $cn.CreateCommand()
    $c.CommandText = "SELECT CAST(value_in_use AS int) FROM sys.configurations WHERE name = 'default language'"; $lng = [string]$c.ExecuteScalar()
    $c.CommandText = "SELECT default_language_name FROM sys.server_principals WHERE name = 'sa'"; $sal = [string]$c.ExecuteScalar(); $cn.Close()
} catch { $lng = 'ERRORE ' + $_.Exception.Message }
Write-Host ('   lingua predefinita server (id): ' + $lng + '   lingua di sa: ' + $sal + '   Windows: ' + (Get-UICulture).Name)
Controlla 'lingua predefinita di SQL = Italiano anche su Windows inglese (come i negozi)' ($sal -eq 'Italiano')
Controlla 'firewall acceso alla fine' (@(Get-NetFirewallProfile | Where-Object { -not $_.Enabled }).Count -eq 0)
Controlla 'SQL Server acceso' (@($svc | Where-Object { $_.Status -eq 'Running' }).Count -gt 0)
Controlla 'SQL e 2025 (MSSQL17)' (($nomi -join ' ') -match 'MSSQL17')
Controlla 'SSMS 22 installato' ($ssms.Count -gt 0)
foreach ($x in @(@('Chrome', 'Google\Chrome\Application\chrome.exe'), @('TeamViewer', 'TeamViewer\TeamViewer.exe'), @('WinRAR', 'WinRAR\WinRAR.exe'), @('AnyDesk', 'AnyDesk\AnyDesk.exe'))) {
    Controlla ($x[0] + ' installato') ((Test-Path (Join-Path $env:ProgramFiles $x[1])) -or (Test-Path (Join-Path ${env:ProgramFiles(x86)} $x[1])))
}
Write-Host ('   WinRAR lingua: ' + ((Get-ChildItem 'C:\Program Files\WinRAR' -Filter '*.lng' -ErrorAction SilentlyContinue | ForEach-Object Name) -join ', ') + ' | ' + ((Get-Item 'C:\Program Files\WinRAR\WinRAR.exe' -ErrorAction SilentlyContinue).VersionInfo.Language))
Controlla 'nessun ERRORE nell installazione' (-not (($testo -join "`n") -match 'ERRORE|non installato|NON installato|NON riuscita'))
Titolo ('RISULTATO INSTALLAZIONE CON FIREWALL: ' + $script:falliti + ' controlli NO')
if ($script:falliti -gt 0) { exit 1 }
exit 0
