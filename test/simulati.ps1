# Rami che su un PC sano non partono mai (disco rotto, antivirus spento, SQL fermo, Windows vecchio...):
# li faccio partire "fingendo" le risposte di Windows, e controllo che il file scriva l avviso giusto senza errori.
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$orig = Join-Path $root 'manutenzione_negozi.bat'
$righe = Get-Content $orig
function Blocco($n) { $s = [array]::IndexOf($righe, '#INIZIO_' + $n); $e = [array]::IndexOf($righe, '#FINE_' + $n); $righe[($s + 1)..($e - 1)] }
$script:falliti = 0
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:falliti++ } }
$vuota = Join-Path $env:TEMP 'manut_vuota'; New-Item -ItemType Directory -Force $vuota | Out-Null
# esegue COMUNE + finte + codice in un processo nuovo; alla fine stampa gli errori nascosti (ErrorAction SilentlyContinue)
function Prova($nome, [string[]]$finte, [string[]]$codice) {
    $f = Join-Path $env:TEMP ('s_' + $nome + '.ps1')
    $stampa = @'
foreach ($e in @($Error)) { $ii = $e.InvocationInfo; $riga = ''; if ($ii) { $riga = ([string]$ii.Line).Trim(); if ($riga.Length -gt 140) { $riga = $riga.Substring(0, 140) } }; Write-Host ('ERRORE_NASCOSTO: ' + $e.Exception.Message + ' | ' + $riga) }
'@
    $dopo = @('$Error.Clear()') + $codice + @($stampa)
    Set-Content $f -Value (@("`$env:LOGDIR = '$vuota'; `$env:LOG = '$vuota\log.txt'") + (Blocco 'COMUNE') + $finte + $dopo) -Encoding UTF8
    $o = @(& powershell -NoProfile -ExecutionPolicy Bypass -File $f 2>&1 | ForEach-Object { [string]$_ })
    $o | ForEach-Object { '   | ' + $_ } | Write-Host
    $o -join "`n"
}

Titolo 'CONTROLLO NOTTURNO: tutti gli avvisi insieme (disco malato, consumato, caldo, C pieno, database pieno, log SQL, antivirus spento, virus)'
$finte = @(
    'function Get-PhysicalDisk { [pscustomobject]@{ FriendlyName = "Disco finto"; HealthStatus = "Warning"; BusType = "SATA"; DeviceId = "0"; MediaType = "HDD"; Size = 500GB }, [pscustomobject]@{ FriendlyName = "Chiavetta"; HealthStatus = "Healthy"; BusType = "USB" } }',
    'function Get-StorageReliabilityCounter { [pscustomobject]@{ Wear = 85; Temperature = 80 } }',
    'function Get-PSDrive { [pscustomobject]@{ Used = 95GB; Free = 5GB; Root = "C:\" } }',
    'function DatabaseSpazio { [pscustomobject]@{ Limite = 10240; Database = @([pscustomobject]@{ Nome = "NegozioFinto"; MB = 9000; Perc = 88 }) } }',
    'function Istanze { [pscustomobject]@{ Nome = "SQLEXPRESS"; Server = ".\SQLEXPRESS"; Versione = "16.0" } }',
    'function Connetti { $o = New-Object psobject; $o | Add-Member -MemberType ScriptMethod -Name Close -Value { } -PassThru }',
    'function SqlRighe { , @(, @("NegozioFinto", "LOG_BACKUP", 4096)) }',
    'function Get-MpComputerStatus { [pscustomobject]@{ RealTimeProtectionEnabled = $false; AntivirusEnabled = $true; AntivirusSignatureAge = 10 } }',
    'function Get-CimInstance { if ($args -contains "root/SecurityCenter2") { return } ; CimCmdlets\Get-CimInstance @args }',
    'function Get-MpThreatDetection { [pscustomobject]@{ ThreatID = 7; InitialDetectionTime = (Get-Date) } }',
    'function Get-MpThreat { [pscustomobject]@{ ThreatID = 7; ThreatName = "Virus:Win32/Finto" } }')
$o = Prova 'controlli' $finte @('foreach ($x in @(Controlli)) { Write-Host ("AVVISO=" + $x.Chiave + " | " + $x.Testo) }')
foreach ($k in 'Disco da controllare', 'Disco consumato', 'Disco troppo caldo', 'Spazio su C quasi finito', 'Database quasi pieno', 'Log SQL troppo grande', 'Antivirus spento', 'Virus trovato') { Controlla ('avviso: ' + $k) ($o.Contains('AVVISO=' + $k + ' |')) }
Write-Host ('   (info) errori nascosti: ' + ([regex]::Matches($o, 'ERRORE_NASCOSTO').Count))

Titolo 'VERIFICA con tutto rotto (attivita mancanti/spente/in errore/ferme, WU, antivirus, email, Google, SQL, AnyDesk, ora, dischi)'
$ora = Get-Date
$finte = @(
    "function CartellaManutenzione { '$vuota' }", 'function VersioneInstallata { "01/01/2020-1" }',
    'function Istanze { [pscustomobject]@{ Nome = "SQLEXPRESS"; Server = ".\SQLEXPRESS"; Versione = "16.0" } }',
    'function LeggiGoogle { "http://localhost:1/exec" }', 'function ChiamaGoogle { $script:ErroreGoogle = "finto: non risponde"; $null }',
    'function T($n, $st, $cod, $giorni) { [pscustomobject]@{ TaskName = $n; State = $st; Info = [pscustomobject]@{ LastTaskResult = $cod; LastRunTime = (Get-Date).AddDays(-$giorni); NextRunTime = (Get-Date).AddDays(1) } } }',
    'function Get-ScheduledTask { param($TaskName) switch ($TaskName) { "shutdown" { return } "Controllo giornaliero" { T $TaskName "Disabled" 0 1 } "Pulizia settimanale" { T $TaskName "Ready" 0 1 } "Manutenzione SQL" { T $TaskName "Ready" 1 1 } "Avvio PC" { T $TaskName "Ready" 0 10 } "File dall ufficio" { T $TaskName "Ready" 267009 0 } default { T $TaskName "Ready" 0 0 } } }',
    'function Get-ScheduledTaskInfo { foreach ($t in $input) { $t.Info } }',
    'function Get-ItemProperty { $p = [string]$args[0]; if ($p -like "*WindowsUpdate\AU") { return [pscustomobject]@{ ScheduledInstallTime = $null } }; if ($p -like "*Policies\Microsoft\Windows\WindowsUpdate") { return [pscustomobject]@{ ExcludeWUDriversInQualityUpdate = 0; TargetReleaseVersion = 1; TargetReleaseVersionInfo = "24H2" } }; Microsoft.PowerShell.Management\Get-ItemProperty @args }',
    'function Get-MpComputerStatus { [pscustomobject]@{ RealTimeProtectionEnabled = $false; AntivirusSignatureAge = 1 } }',
    'function LeggiEmail { [pscustomobject]@{ Negozio = "Finto"; Account = "a@gmail.com"; Avvisi = "b@example.com" } }',
    'function Get-Service { param($Name) if ($Name -like "AnyDesk*") { return [pscustomobject]@{ Name = "AnyDesk"; Status = "Stopped" } }; [pscustomobject]@{ Name = $Name; Status = "Stopped" } }',
    'function UltimaSQL { [pscustomobject]@{ Ok = $false; Data = "07/12/2026"; Esito = "ERRORE finto" } }',
    'function LeggiDispositivi { [pscustomobject]@{ Nome = "Stampante"; Ip = "10.255.255.1"; Porta = "" } }', 'function DispositivoRisponde { $false }',
    'function Get-PSDrive { [pscustomobject]@{ Used = 95GB; Free = 5GB } }',
    'function Get-PhysicalDisk { [pscustomobject]@{ FriendlyName = "Disco finto"; HealthStatus = "Unhealthy" } }',
    'function ContatoriOk { $false }', 'function UltimaRiparazione { [pscustomobject]@{ Ok = $false; Data = "08/12/2026"; Testo = "file rovinati (finto)" } }')
Set-Content (Join-Path $vuota 'log.txt') '[08/12/2026 01:00] Email di avviso NON inviata: finto'
$o = Prova 'verifica1' $finte @('foreach ($x in (Verifica)) { Write-Host ("V=" + $x.Esito + "|" + $x.Voce + "|" + $x.Dettaglio) }')
foreach ($t in @('V=NO|File di manutenzione', 'V=NO|Copia impostazioni originali', 'attivita "shutdown" mancante', 'attivita "Controllo giornaliero" disattivata', 'manca il file pulizia_settimanale.ps1',
        'V=NO|Windows Update|orario non impostato', 'V=NO|Versione di Windows', 'driver ANCORA', 'protezione in tempo reale SPENTA', 'ultima NON e partita', 'V=NO|Collegamento Google|non risponde: finto',
        'servizio SQL fermo', 'V=NO|Manutenzione SQL|ultima 07/12/2026', 'V=NO|AnyDesk|servizio fermo', 'servizio ora di Windows fermo', 'V=NO|Dispositivo Stampante', 'V=NO|Disco C|solo 5', 'V=NO|Salute dischi|Disco finto Unhealthy',
        'V=NO|Contatori prestazioni', 'V=NO|File di Windows|08/12/2026')) { Controlla ('verifica dice: ' + $t) ($o.Contains($t)) }
Write-Host ('   (info) errori nascosti: ' + ([regex]::Matches($o, 'ERRORE_NASCOSTO').Count))

Titolo 'VERIFICA altri casi: attivita in errore e ferme da giorni, SQL acceso ma irraggiungibile, antivirus assente/vecchio, ora sbagliata'
foreach ($caso in 1, 2, 3) {
    $mp = @('$null', '[pscustomobject]@{ RealTimeProtectionEnabled = $true; AntivirusSignatureAge = 10 }', '[pscustomobject]@{ RealTimeProtectionEnabled = $true; AntivirusSignatureAge = 1 }')[$caso - 1]
    $scarto = @('$null', '500', '0.5')[$caso - 1]
    $finte = @(
        "function CartellaManutenzione { '$vuota' }",
        'function Istanze { [pscustomobject]@{ Nome = "SQLEXPRESS"; Server = ".\SQLEXPRESS"; Versione = "16.0" } }',
        'function T($n, $cod, $giorni) { [pscustomobject]@{ TaskName = $n; State = "Ready"; Info = [pscustomobject]@{ LastTaskResult = $cod; LastRunTime = (Get-Date).AddDays(-$giorni); NextRunTime = (Get-Date).AddDays(1) } } }',
        'function Get-ScheduledTask { param($TaskName) switch ($TaskName) { "shutdown" { T $TaskName 2147942405 1 } default { T $TaskName 0 30 } } }',
        'function Get-ScheduledTaskInfo { foreach ($t in $input) { $t.Info } }',
        "function Get-MpComputerStatus { $mp }",
        'function Get-Service { param($Name) if ($Name -like "AnyDesk*") { return [pscustomobject]@{ Name = "AnyDesk"; Status = "Running" } }; [pscustomobject]@{ Name = $Name; Status = "Running" } }',
        'function IdAnyDesk { "" }',
        "function ScartoOra { $scarto }")
    if ($caso -eq 1) { $finte += 'function Connetti { $null }' }
    if ($caso -eq 2) { $finte += @('function Connetti { $o = New-Object psobject; $o | Add-Member -MemberType ScriptMethod -Name Close -Value { } -PassThru }', '$script:nq = 0', 'function SqlValore { $script:nq++; if ($script:nq -eq 1) { 1 } else { 0 } }') }
    if ($caso -eq 3) { $finte += @('function Connetti { $o = New-Object psobject; $o | Add-Member -MemberType ScriptMethod -Name Close -Value { } -PassThru }', 'function SqlValore { 0 }') }
    foreach ($a in 'spegnimento.ps1', 'controllo_giornaliero.ps1', 'pulizia_settimanale.ps1', 'manutenzione_sql.ps1') { Set-Content (Join-Path $vuota $a) 'x' }
    $o = Prova ('verifica' + (1 + $caso)) $finte @('foreach ($x in (Verifica)) { Write-Host ("V=" + $x.Esito + "|" + $x.Voce + "|" + $x.Dettaglio) }')
    Controlla ('caso ' + $caso + ': spegnimento finito con errore 0x80070005') ($o.Contains('finita con errore 0x80070005'))
    Controlla ('caso ' + $caso + ': attivita ferme da 30 giorni') ($o.Contains('non parte da 30 giorni'))
    Controlla ('caso ' + $caso + ': AnyDesk acceso, ID non letto') ($o.Contains('V=OK|AnyDesk|acceso, ID non letto'))
    if ($caso -eq 1) { Controlla 'SQL acceso ma non raggiungibile' ($o.Contains('acceso ma non riesco a collegarmi')); Controlla 'antivirus non disponibile' ($o.Contains('V=--|Antivirus Defender|non disponibile')); Controlla 'ora non misurata' ($o.Contains('scarto non misurato')) }
    if ($caso -eq 2) { Controlla 'SYSTEM senza permessi SQL' ($o.Contains('SYSTEM non puo fare la manutenzione notturna')); Controlla 'definizioni antivirus vecchie' ($o.Contains('definizioni vecchie di 10 giorni')); Controlla 'ora sbagliata di 500 secondi' ($o.Contains('sbagliata di 500 secondi')) }
    if ($caso -eq 3) { Controlla 'permessi non verificabili (non SYSTEM)' ($o.Contains('permessi della manutenzione notturna non verificabili')); Controlla 'ora giusta' ($o.Contains('V=OK|Ora del PC')) }
    Write-Host ('   (info) errori nascosti: ' + ([regex]::Matches($o, 'ERRORE_NASCOSTO').Count))
}

Titolo 'INFO PC: Windows Home, versioni finite, Windows 10, poca RAM, disco HDD, aggiornamento cumulativo vecchio'
$casi = @(
    @{ N = 'Win11 Home 23H2 (finita)'; Cap = 'Microsoft Windows 11 Home'; Build = 22631; Dv = '23H2'; Attesi = @('Windows Home: TeamSystem chiede Pro', 'aggiornamenti di sicurezza FINITI il 11/11/2025', 'RAM 4 GB', 'disco meccanico (HDD)', 'nessun aggiornamento cumulativo di Windows da', 'KB5099999') },
    @{ N = 'Win10 Pro 22H2'; Cap = 'Microsoft Windows 10 Pro'; Build = 19045; Dv = '22H2'; Attesi = @('Windows 10: supporto finito il 14/10/2025') },
    @{ N = 'Win11 Pro 25H2'; Cap = 'Microsoft Windows 11 Pro'; Build = 26200; Dv = '25H2'; Attesi = @('aggiornamenti di sicurezza fino al 12/10/2027') },
    @{ N = 'Win11 IoT Enterprise'; Cap = 'Microsoft Windows 11 IoT Enterprise LTSC'; Build = 26100; Dv = '24H2'; Attesi = @('Windows: Microsoft Windows 11 IoT Enterprise LTSC 24H2') })
foreach ($c in $casi) {
    $finte = @(
        ('function Get-CimInstance { $cl = [string]$args[0]; if ($cl -eq "Win32_OperatingSystem") { return [pscustomobject]@{ Caption = "' + $c.Cap + '"; BuildNumber = "' + $c.Build + '"; TotalVisibleMemorySize = 4194304; FreePhysicalMemory = 1000000 } }; if ($cl -eq "Win32_ComputerSystem") { return [pscustomobject]@{ TotalPhysicalMemory = 4GB; NumberOfLogicalProcessors = 2 } }; CimCmdlets\Get-CimInstance @args }'),
        ('function Get-ItemProperty { $p = [string]$args[0]; if ($p -like "*Windows NT\CurrentVersion") { return [pscustomobject]@{ DisplayVersion = "' + $c.Dv + '"; CurrentBuild = "' + $c.Build + '"; ReleaseId = "2009" } }; Microsoft.PowerShell.Management\Get-ItemProperty @args }'),
        'function Get-Partition { [pscustomobject]@{ DiskNumber = 0 } }',
        'function Get-PhysicalDisk { [pscustomobject]@{ FriendlyName = "WDC finto"; HealthStatus = "Healthy"; BusType = "SATA"; DeviceId = "0"; MediaType = "HDD"; Size = 500GB } }',
        'function New-Object { if ($args -contains "-ComObject") { $s = New-Object psobject; $s | Add-Member ScriptMethod GetTotalHistoryCount { 2 }; $s | Add-Member ScriptMethod QueryHistory { @([pscustomobject]@{ ResultCode = 2; Title = "2026-08 Aggiornamento cumulativo per Windows 11 (KB5099999)"; Date = (Get-Date).ToUniversalTime().AddDays(-120) }, [pscustomobject]@{ ResultCode = 2; Title = "Aggiornamento cumulativo per .NET Framework (KB5011111)"; Date = (Get-Date).ToUniversalTime().AddDays(-2) }) }; $u = New-Object psobject; $u | Add-Member ScriptMethod CreateUpdateSearcher { $s }.GetNewClosure(); return $u }; Microsoft.PowerShell.Utility\New-Object @args }')
    $o = Prova 'infopc' $finte @('$x = InfoPC; $x.Righe | ForEach-Object { Write-Host ("R=" + $_) }; Write-Host ("BREVE=" + $x.Breve)')
    foreach ($a in $c.Attesi) { Controlla ($c.N + ': ' + $a) ($o.Contains($a)) }
    Write-Host ('   (info) errori nascosti: ' + ([regex]::Matches($o, 'ERRORE_NASCOSTO').Count))
}

Titolo 'DESTINAZIONE DEI FILE DALL UFFICIO: percorsi pericolosi o sbagliati rifiutati'
New-Item -ItemType Directory -Force 'C:\ProvaDest\Sotto' | Out-Null
$casi = @(
    @('', $true), @('C:\ProvaDest', $true), @('C:\ProvaDest\altro_nome.ini', $true), @('"C:\ProvaDest\"', $true),
    @('ProvaDest', $false), @('C:ProvaDest', $false), @('\\server\condivisa', $false), @('C:\Prova*Dest', $false), @('C:\ProvaDest\..\Windows', $false),
    @('C:\', $false), @('C:\Windows', $false), @('c:\windows\system32\drivers', $false), @('C:\ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp', $false),
    @('C:\Manutenzione', $false), @('C:\NonEsiste\x', $false), @(('C:\' + ('a' * 250)), $false), @('C:\ProvaDest\Sotto\..\..\Windows\System32', $false), @('D:\', $false))
$codice = @(('$casi = @(' + (($casi | ForEach-Object { "'" + ($_[0] -replace "'", "''") + "'" }) -join ',') + ')'), '$env:LOGDIR = "C:\Manutenzione"',
    'foreach ($d in $casi) { $r = DestinazioneFileUfficio ([pscustomobject]@{ nome = "prova.ini"; dest = $d }); Write-Host ("D=" + $d + "=>" + $r.Ok + "|" + $r.File + $r.Motivo) }')
$o = Prova 'destinazioni' @('$null = 0') $codice
foreach ($c in $casi) { Controlla ('"' + $c[0] + '" -> ' + $(if ($c[1]) { 'accettato' } else { 'rifiutato' })) ($o.Contains('D=' + $c[0] + '=>' + $c[1] + '|')) }
Remove-Item 'C:\ProvaDest' -Recurse -Force

Titolo 'FILE APERTO DALLA CASSA: se Windows accetta solo meta dello scambio all accensione, il vecchio torna al suo posto'
New-Item -ItemType Directory -Force 'C:\ProvaLock' | Out-Null
Set-Content 'C:\ProvaLock\config.ini' 'vecchio'
$nuovoTesto = 'nuovo contenuto ' + (Get-Date).Ticks
$bytes = [Text.Encoding]::ASCII.GetBytes($nuovoTesto)
$md5 = ([BitConverter]::ToString((New-Object Security.Cryptography.MD5CryptoServiceProvider).ComputeHash($bytes)) -replace '-', '').ToLower()
$b64 = [Convert]::ToBase64String($bytes)
$blocco = [IO.File]::Open('C:\ProvaLock\config.ini', 'Open', 'ReadWrite', 'None')
$finte = @(
    'function LeggiGoogle { "http://finto/exec" }',
    ('function ChiamaGoogle($p, $s) { if ($p.tipo -eq "file") { return ''{"file":[{"id":"lock1","nome":"config.ini","byte":' + $bytes.Length + ',"md5":"' + $md5 + '","ver":"v1","dest":"C:\\ProvaLock"}]}'' }; if ($p.tipo -eq "pezzo") { return "' + $b64 + '" }; "OK" }'),
    '$script:chiamate = @()',
    'function SpostaAllAccensione($da, $a) { $script:chiamate += ($da + " -> " + $a); if ($script:chiamate.Count -eq 2) { throw "finto: Windows rifiuta il secondo spostamento" } }')
$o = Prova 'lock' $finte @('$env:FILE_MINUTI = "5"', 'ScaricaFileUfficio', '$script:chiamate | ForEach-Object { Write-Host ("SPOSTA=" + $_) }', 'Write-Host ("ATTESA=" + (Test-Path (Join-Path (CartellaManutenzione) "file_ufficio\in_attesa.txt")))', 'Get-Content $env:LOG | Select-Object -Last 3 | ForEach-Object { Write-Host ("LOG=" + $_) }')
$blocco.Close()
$sp = @([regex]::Matches($o, 'SPOSTA=([^\r\n]+)') | ForEach-Object { $_.Groups[1].Value })
Controlla ('tre spostamenti chiesti (vecchio via, nuovo rifiutato, vecchio di nuovo al suo posto): ' + ($sp -join ' | ')) ($sp.Count -eq 3 -and $sp[0] -like 'C:\ProvaLock\config.ini -> *' -and $sp[2] -like '* -> C:\ProvaLock\config.ini' -and $sp[2].StartsWith(($sp[0] -split ' -> ')[1]))
Controlla 'non segnato come in attesa' ($o.Contains('ATTESA=False'))
Controlla 'il log dice che non e stato preparato' ($o -match 'non preparato per l accensione')
Controlla 'il file .nuovo tolto' (-not (Test-Path 'C:\ProvaLock\config.ini.nuovo'))
Remove-Item 'C:\ProvaLock' -Recurse -Force -ErrorAction SilentlyContinue

Titolo ('RISULTATO SIMULATI: ' + $script:falliti + ' controlli NO')
if ($script:falliti -gt 0) { exit 1 }
exit 0
