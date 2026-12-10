# Guasti e casi limite provati direttamente sui pezzi del file:
# file temporanei recenti (cassa aperta), regole firewall senza buchi, orario dell aggiornamento automatico,
# Google che risponde male, nomi di negozio strani, file di impostazioni rovinati
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$orig = Join-Path $root 'manutenzione_negozi.bat'
$M = 'C:\Manutenzione'
New-Item -ItemType Directory -Force $M | Out-Null
$righe = Get-Content $orig
function Blocco($n) { $s = [array]::IndexOf($righe, '#INIZIO_' + $n); $e = [array]::IndexOf($righe, '#FINE_' + $n); $righe[($s + 1)..($e - 1)] }
$script:falliti = 0
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:falliti++ } }
function Esegui($nome, [string[]]$codice) {
    $f = Join-Path $env:TEMP ('g_' + $nome + '.ps1')
    Set-Content $f -Value (@("`$env:LOGDIR = '$M'; `$env:LOG = '$M\log_guasti.txt'") + (Blocco 'COMUNE') + $codice) -Encoding UTF8
    $o = @(& powershell -NoProfile -ExecutionPolicy Bypass -File $f 2>&1 | ForEach-Object { [string]$_ })
    $o | ForEach-Object { '   | ' + $_ } | Write-Host
    $o -join "`n"
}

Titolo 'PULIZIA: i file temporanei recenti restano (li usa la cassa aperta), quelli vecchi di 3 giorni vanno via'
$cart = @((Join-Path $env:SystemRoot 'Temp\prova_guasti'), (Join-Path $env:LOCALAPPDATA 'Temp\prova_guasti'))
foreach ($c in $cart) {
    New-Item -ItemType Directory -Force $c, "$c\vecchia_vuota", "$c\vecchia_con_nuovo" | Out-Null
    Set-Content "$c\nuovo.tmp" 'nuovo'; Set-Content "$c\vecchio.tmp" 'vecchio'; Set-Content "$c\vecchia_con_nuovo\dentro_nuovo.tmp" 'x'
    (Get-Item "$c\vecchio.tmp").LastWriteTime = (Get-Date).AddDays(-3)
    (Get-Item "$c\vecchia_vuota").LastWriteTime = (Get-Date).AddDays(-3)
    (Get-Item "$c\vecchia_con_nuovo").LastWriteTime = (Get-Date).AddDays(-3)
}
# un file tenuto aperto (come un programma acceso) e vecchio: non deve bloccare niente
$aperto = [IO.File]::Open("$($cart[0])\aperto.tmp", 'Create', 'ReadWrite', 'None'); $aperto.Close(); (Get-Item "$($cart[0])\aperto.tmp").LastWriteTime = (Get-Date).AddDays(-5)
$aperto = [IO.File]::Open("$($cart[0])\aperto.tmp", 'Open', 'ReadWrite', 'None')
$null = Esegui 'pulizia' (Blocco 'PULIZIA')
$aperto.Close()
foreach ($c in $cart) {
    Controlla ('recente resta: ' + $c) (Test-Path "$c\nuovo.tmp")
    Controlla ('vecchio tolto: ' + $c) (-not (Test-Path "$c\vecchio.tmp"))
    Controlla ('cartella vecchia vuota tolta: ' + $c) (-not (Test-Path "$c\vecchia_vuota"))
    Controlla ('cartella vecchia con un file nuovo resta (col file): ' + $c) (Test-Path "$c\vecchia_con_nuovo\dentro_nuovo.tmp")
}
Controlla 'file vecchio ma aperto: nessun blocco, resta' (Test-Path "$($cart[0])\aperto.tmp")
Remove-Item $cart -Recurse -Force -ErrorAction SilentlyContinue

Titolo 'FIREWALL: due volte di fila, con la regola Ping del PC nuovo -> niente doppioni, Ping e porta SQL restano'
Get-NetFirewallRule -DisplayName 'Negozio - Ping' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName 'Negozio - Ping' -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -Action Allow -Profile Any | Out-Null
foreach ($giro in 1, 2) {
    $null = Esegui ('difesa' + $giro) (Blocco 'DIFESA')
    $r = @(Get-NetFirewallRule -DisplayName 'Negozio - *')
    $doppi = @($r | Group-Object DisplayName | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
    Controlla ('giro ' + $giro + ': nessuna regola doppia (' + $r.Count + ' regole) ' + ($doppi -join ', ')) ($doppi.Count -eq 0)
    Controlla ('giro ' + $giro + ': Ping c e') (@($r | Where-Object DisplayName -eq 'Negozio - Ping').Count -eq 1)
    Controlla ('giro ' + $giro + ': porta SQL 1433 aperta') (@($r | Where-Object DisplayName -eq 'Negozio - SQL TCP 1433').Count -eq 1)
}

Titolo 'AGGIORNAMENTO AUTOMATICO: a che ora si installa (mai di giorno, mai tardi prima dello spegnimento delle 04:00)'
$nuovoBat = Join-Path $env:TEMP 'bat_nuovo.bat'
[IO.File]::WriteAllText($nuovoBat, ((Get-Content $orig -Raw) -replace 'set "VERSIONE=[^"]+"', 'set "VERSIONE=31/12/2099-1"'), [Text.Encoding]::ASCII)
$oggi = (Get-Date).ToString('yyyy-MM-dd'); $domani = (Get-Date).AddDays(1).ToString('yyyy-MM-dd')
foreach ($caso in @(@('00:55', "$oggi 02:30"), @('02:45', "$oggi 02:47"), @('03:30', "$domani 02:30"), @('14:00', "$domani 02:30"), @('23:50', "$domani 02:30"))) {
    $o = Esegui 'agg' @(
        "function Get-Date { if (`$args.Count) { Microsoft.PowerShell.Utility\Get-Date @args } else { [datetime]::ParseExact('$oggi $($caso[0])', 'yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture) } }",
        'function LeggiGoogle { $true }', "function ChiamaGoogle { [IO.File]::ReadAllText('$nuovoBat') }", "function VersioneInstallata { '01/01/2020-1' }",
        'ControllaAggiornamento',
        '$t = Get-ScheduledTask -TaskName "Aggiornamento manutenzione"; if ($t) { Write-Host ("QUANDO=" + ([datetime]$t.Triggers[0].StartBoundary).ToString("yyyy-MM-dd HH:mm")) } else { Write-Host "QUANDO=nessuna" }',
        'Unregister-ScheduledTask -TaskName "Aggiornamento manutenzione" -Confirm:$false')
    $q = ''; if ($o -match 'QUANDO=([^\r\n]+)') { $q = $Matches[1].Trim() }
    Controlla ('controllo alle ' + $caso[0] + ' -> installazione ' + $q + ' (attesa ' + $caso[1] + ')') ($q -eq $caso[1])
}
Remove-Item (Join-Path $M 'aggiornamento') -Recurse -Force -ErrorAction SilentlyContinue

Titolo 'AGGIORNAMENTO AUTOMATICO: Google manda roba sbagliata -> niente installazione'
foreach ($caso in @(
        @('vuoto', ''), @('pagina di errore', '<html><body>Error 500</body></html>'),
        @('file tagliato a meta', ((Get-Content $nuovoBat -Raw).Substring(0, 40000))),
        @('versione piu vecchia', ((Get-Content $orig -Raw) -replace 'set "VERSIONE=[^"]+"', 'set "VERSIONE=01/01/2019-1"')),
        @('senza blocchi', ('@echo off' + "`r`n" + 'set "VERSIONE=31/12/2099-1"' + "`r`n" + ('rem x' * 20000))))) {
    $fx = Join-Path $env:TEMP 'google_risposta.txt'; [IO.File]::WriteAllText($fx, $caso[1])
    $o = Esegui 'aggsbagliato' @(
        'function LeggiGoogle { $true }', "function ChiamaGoogle { [IO.File]::ReadAllText('$fx') }", "function VersioneInstallata { '01/01/2020-1' }",
        'ControllaAggiornamento', 'Write-Host ("TASK=" + [bool](Get-ScheduledTask -TaskName "Aggiornamento manutenzione"))', 'Unregister-ScheduledTask -TaskName "Aggiornamento manutenzione" -Confirm:$false')
    Controlla ('Google manda ' + $caso[0] + ': non installa') ($o -match 'TASK=False')
}

Titolo 'GOOGLE NON RISPONDE / RISPONDE MALE ai file dall ufficio: nessun blocco, nessun file toccato'
foreach ($caso in @(@('niente', '$null'), @('errore', "'ERRORE: qualcosa'"), @('json rotto', "'{file: [ rotto'"), @('json senza file', "'{""altro"":1}'"), @('file con campi vuoti', "'{""file"":[{""id"":"""",""nome"":"""",""byte"":0,""md5"":"""",""ver"":"""",""dest"":""""}]}'"))) {
    $t0 = Get-Date
    $o = Esegui 'filesbagliati' @("function LeggiGoogle { `$true }", "function ChiamaGoogle { $($caso[1]) }", '$env:FILE_ATTESA = "1"', 'ScaricaFileUfficio', 'Write-Host "FINITO"')
    Controlla ('Google ' + $caso[0] + ': finisce senza errori rossi (' + [math]::Round(((Get-Date) - $t0).TotalSeconds) + ' s)') ($o -match 'FINITO' -and $o -notmatch 'CategoryInfo|Exception')
}

Titolo 'NOMI DI NEGOZIO STRANI (apostrofo, accenti, &, virgolette, /): arrivano a Google uguali'
$eco = Start-Job -ScriptBlock {
    $l = New-Object System.Net.HttpListener; $l.Prefixes.Add('http://localhost:8799/'); $l.Start()
    for ($i = 0; $i -lt 30; $i++) { $c = $l.GetContext(); $neg = ''; foreach ($kv in ($c.Request.RawUrl -split '\?', 2)[-1].Split('&')) { if ($kv.StartsWith('negozio=')) { $neg = [uri]::UnescapeDataString($kv.Substring(8)) } }; $b = [Text.Encoding]::UTF8.GetBytes('ECO=' + $neg + '=FINE'); $c.Response.ContentType = 'text/plain; charset=utf-8'; $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close() }
    $l.Stop()
}
Start-Sleep 3
foreach ($neg in @("Sant'Ambrogio", 'Citta & Co', 'Negozio "Nuovo"', 'Corso Lodi 5/7 #2', ('Pi' + [char]0xF9 + ' Bello ' + [char]0x20AC), 'a+b=c?d')) {
    $o = Esegui 'nomi' @("function LeggiGoogle { 'http://localhost:8799/exec' }", "`$r = ChiamaGoogle @{ tipo = 'prova'; negozio = '$($neg -replace "'", "''")' } 15", 'Write-Host ("RISPOSTA=" + $r)')
    Controlla ('nome ' + $neg + ' arriva uguale') ($o.Contains('RISPOSTA=ECO=' + $neg + '=FINE'))
}
Stop-Job $eco -ErrorAction SilentlyContinue; Remove-Job $eco -Force -ErrorAction SilentlyContinue

Titolo 'FILE DI IMPOSTAZIONI ROVINATI (vuoti o con spazzatura): il file non si blocca'
$salva = @{}
foreach ($n in 'google.txt', 'dispositivi.txt', 'versione.txt', 'file_ufficio\ricevuti.txt', 'file_ufficio\in_attesa.txt') {
    $p = Join-Path $M $n
    if (Test-Path $p) { $salva[$p] = [IO.File]::ReadAllBytes($p) }
    New-Item -ItemType Directory -Force (Split-Path $p) | Out-Null
}
foreach ($cont in @('', "spazzatura`t`t|||`r`n`0`0", ('x' * 100000))) {
    foreach ($n in 'google.txt', 'dispositivi.txt', 'versione.txt', 'file_ufficio\ricevuti.txt', 'file_ufficio\in_attesa.txt') { [IO.File]::WriteAllText((Join-Path $M $n), $cont) }
    $o = Esegui 'rovinati' @('$null = LeggiGoogle', '$null = VersioneInstallata', '$null = ControllaFileInAttesa', 'Write-Host "FINITO"')
    Controlla ('impostazioni rovinate (' + $cont.Length + ' caratteri): finisce') ($o -match 'FINITO')
}
foreach ($n in 'google.txt', 'dispositivi.txt', 'versione.txt', 'file_ufficio\ricevuti.txt', 'file_ufficio\in_attesa.txt') {
    $p = Join-Path $M $n
    if ($salva.ContainsKey($p)) { [IO.File]::WriteAllBytes($p, $salva[$p]) } else { Remove-Item $p -Force -ErrorAction SilentlyContinue }
}

Titolo ('RISULTATO GUASTI: ' + $script:falliti + ' controlli NO')
if ($script:falliti -gt 0) { exit 1 }
exit 0
