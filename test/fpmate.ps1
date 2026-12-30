# Scontrini che passano da EpsonFpMate (cassa, EpsonFpMate, POS e stampante finti): il registratore deve dire dove si e fermato lo scontrino
$ErrorActionPreference = 'Continue'
$conf = 'C:\ProgramData\EPSON\EpsonFpMate\Settings.xml'; $fpExe = 'C:\Program Files (x86)\EpsonFpMate\EpsonFpMate.exe'
New-Item -ItemType Directory -Force 'C:\Scontrini\IN', 'C:\Scontrini\OUT', 'C:\Scontrini\LOG', (Split-Path $conf), (Split-Path $fpExe) | Out-Null
$stili = [ordered]@{
    'voci'     = '<?xml version="1.0" encoding="utf-8"?><EpsonFpMate><Technology><IpAddress>127.0.0.60</IpAddress><InputFolder>C:\Scontrini\IN</InputFolder><OutputFolder>C:\Scontrini\OUT\</OutputFolder><LogFolder>C:\Scontrini\LOG</LogFolder><Exe>C:\Program Files (x86)\EpsonFpMate\EpsonFpMate.exe</Exe></Technology></EpsonFpMate>'
    'setting'  = '<configuration><setting name="FreeRunInput" serializeAs="String"><value>C:\Scontrini\IN</value></setting><setting name="FreeRunOutput" serializeAs="String"><value>C:\Scontrini\OUT</value></setting><setting name="LogDir" serializeAs="String"><value>C:\Scontrini\LOG</value></setting></configuration>'
    'add'      = '<c><add key="InputDir" value="C:\Scontrini\IN"/><add key="ResultFile" value="C:\Scontrini\OUT\esito.out"/><add key="LogDir" value="C:\Scontrini\LOG"/></c>'
    'annidati' = '<s><Input><Path>C:\Scontrini\IN</Path></Input><Output><Path>C:\Scontrini\OUT</Path></Output><Log><Path>C:\Scontrini\LOG</Path></Log></s>'
}
Set-Content $conf $stili['voci'] -Encoding UTF8
function Modo($m) { Set-Content 'C:\Scontrini\modo.txt' $m -Encoding ASCII; Start-Sleep 1 }
Modo 'normale'
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /target:winexe "/out:$fpExe" /r:System.Windows.Forms.dll /r:System.Xml.dll "$((Get-Location).Path)\test\fpmate_finto.cs"
$env:REG_FPVITA = '20'
function AvviaFp { $script:fp = Start-Process $fpExe -PassThru; $null = $script:fp.Handle }
function FermaFp { if ($script:fp -and -not $script:fp.HasExited) { Stop-Process -Id $script:fp.Id -Force; Start-Sleep 1 } }
AvviaFp
# la parte comune con l altra prova: cassa finta, apparecchi finti, registratore installato e acceso
$t = Get-Content '.\test\registratore.ps1' -Raw; . ([scriptblock]::Create($t.Substring(0, $t.IndexOf("Titolo 'A) pagamento normale"))))
Add-Content 'C:\Manutenzione\dispositivi.txt' 'Stampante 4|127.0.0.63|9100'
function CassaFile($sec = 20) {
    $p = Start-Process $exe -ArgumentList ([string]$sec), 'file' -PassThru; $null = $p.Handle; $h = [IntPtr]::Zero
    for ($i = 0; $i -lt 40 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep 1; $h = [T]::FindWindow([NullString]::Value, 'Cassa finta - vendita') }
    Start-Sleep 1; [void][T]::SetForegroundWindow($h); $w = [System.Windows.Automation.AutomationElement]::FromHandle($h); $d = @{}
    foreach ($n in 'Carta', 'Contanti', 'Carta e poi ferma', 'Carta senza scontrino', 'Lascia e va avanti') { $e = Trova $w $n; if ($e) { $d[$n] = @(Centro $e) } else { $script:no++; Write-Host ('   !!! pulsante non trovato: ' + $n) } }
    Start-Sleep 5; [pscustomobject]@{ P = $p; B = $d }
}
function Rapporto($x) { [string](Get-Content ("$blocchi\" + $x.Cartella + '\RAPPORTO.txt') -Raw -Encoding UTF8) }
function Registro($rx) { @(Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match $rx }).Count }
Set-Content "$blocchi\fpmate_no.txt" 'x'   # prima provo che cosa dice quando resta chiuso; che lo riapra da solo lo provo dopo
Controlla 'cartelle lette dalla configurazione' ((Registro 'EpsonFpMate: scontrini in C:\\Scontrini\\IN, esiti in C:\\Scontrini\\OUT  ') -ge 1)

Titolo '1) vendite normali: niente da salvare'
$c = CassaFile
Normale 'carta' 'Carta' 'POS' 3
foreach ($i in 1..3) { Clic $c.B['Contanti']; Start-Sleep 4 }; Controlla 'contanti: niente da salvare' (@(Nuove 2).Count -eq 0)
Modo 'piano'
Normale 'carta e poi 9 secondi di stampa' 'Carta' 'POS' 2 32
Normale 'contanti, 9 secondi di stampa' 'Contanti' 'STAMPANTE' 2
Clic $c.B['Lascia e va avanti']; Start-Sleep 34; Controlla 'stampa lunga senza cassa ferma: niente da salvare' (@(Nuove 2).Count -eq 0)
Modo 'normale'
Write-Host ('   ricordato: ' + (Get-Content "$blocchi\fpmate.txt" -ErrorAction SilentlyContinue))
Controlla 'ha imparato come passano gli scontrini' ([string](Get-Content "$blocchi\fpmate.txt" -ErrorAction SilentlyContinue) -eq 'C:\Scontrini\IN|1|1|1')

Titolo '2) EpsonFpMate ha finito, TS Retail resta fermo'
Clic $c.B['Carta e poi ferma']
$x = Atteso 'colpa a TS Retail, con gli orari di EpsonFpMate' 70 'BLOCCO' 'TS RETAIL' 'passato a EpsonFpMate alle [\d:]+, che lo ha finito alle [\d:]+'
if ($x) { $r = Rapporto $x; Controlla 'cronologia con lo scontrino e l esito' ($r -match 'SCONTR .*lascia a EpsonFpMate: sco\d+\.txt' -and $r -match 'SCONTR .*EpsonFpMate scrive l esito: sco\d+\.out' -and $r -notmatch '\.tmp' -and $r -match 'EpsonFpMate --> Stampante'); Controlla 'come sta EpsonFpMate' ($r -match '--- EpsonFpMate' -and $r -match 'aperto dalle' -and $r -match 'cartella degli scontrini: C:\\Scontrini\\IN') }

Titolo '3) il POS dice si, ma nessuno scontrino arriva a EpsonFpMate'
Clic $c.B['Carta senza scontrino']
$x = Atteso 'colpa a TS Retail, nessuno scontrino' 70 'BLOCCO' 'TS RETAIL' 'nessuno scontrino nemmeno a EpsonFpMate'

Titolo '4) la stampante non risponde a EpsonFpMate'
Modo 'muta'; Clic $c.B['Carta']
$x = Atteso 'colpa alla stampante' 80 'BLOCCO' 'STAMPANTE' 'EpsonFpMate lo ha mandato alla stampante alle [\d:]+ e lei non ha risposto.*Il POS aveva mandato l esito'
if ($x) { Controlla 'cosa fare: la stampante' ((Rapporto $x) -match 'Cosa fare: .*stampante') }
FermaFp; Remove-Item 'C:\Scontrini\IN\*' -Force; Modo 'ignora'; AvviaFp; Start-Sleep 5

Titolo '5) EpsonFpMate e aperto ma non prende lo scontrino'
Clic $c.B['Contanti']
$x = Atteso 'colpa a EpsonFpMate' 80 'BLOCCO' 'EPSONFPMATE' 'EpsonFpMate e aperto ma non lo ha mandato alla stampante'
if ($x) { $r = Rapporto $x; Controlla 'cosa fare: EpsonFpMate' ($r -match 'Cosa fare: guarda EpsonFpMate'); Controlla 'registro di EpsonFpMate copiato' ([string](Get-Content ("$blocchi\" + $x.Cartella + '\log_programma.txt') -Raw -ErrorAction SilentlyContinue) -match 'EpsonFpMateLog') }
Start-Sleep 35; Controlla 'lo stesso scontrino non lo dice due volte' (@(Nuove 1).Count -eq 0)
Modo 'normale'; Start-Sleep 6; Controlla 'EpsonFpMate riparte: cartella vuota' (@(Get-ChildItem 'C:\Scontrini\IN').Count -eq 0)

Titolo '6) EpsonFpMate ha aperto un messaggio dietro la cassa'
Modo 'messaggio'; Clic $c.B['Carta']
$x = Atteso 'il messaggio' 40 'ERRORE' 'STAMPANTE' 'Stampante fiscale non collegata'
$x = Atteso 'colpa a EpsonFpMate, con il messaggio' 60 'BLOCCO' 'EPSONFPMATE' 'forse nascosto dietro la cassa: .Stampante fiscale non collegata'
FermaFp; Remove-Item 'C:\Scontrini\IN\*' -Force; Modo 'normale'; AvviaFp; Start-Sleep 30
Controlla 'EpsonFpMate chiuso e riaperto subito: niente da salvare' (@(Nuove 1).Count -eq 0)

Titolo '7) EpsonFpMate va in errore e poi viene chiuso a mano, mentre la cassa lavora'
Modo 'errore'
$x = Atteso 'errore di EpsonFpMate' 90 'PROGRAMMA CHIUSO' 'EPSONFPMATE' 'si e chiuso per errore \((System\.)?InvalidOperationException'
Get-Process WerFault, WerFaultSecure -ErrorAction SilentlyContinue | Stop-Process -Force; Modo 'normale'; AvviaFp; Start-Sleep 30
Controlla 'riaperto: niente altro da salvare' (@(Nuove 1).Count -eq 0)
FermaFp
$x = Atteso 'lo dice subito' 60 'PROGRAMMA CHIUSO' 'EPSONFPMATE' 'si e chiuso e non si e riaperto'
Titolo '8) pagamento con EpsonFpMate chiuso'
Clic $c.B['Carta']
$x = Atteso 'colpa a EpsonFpMate chiuso' 80 'BLOCCO' 'EPSONFPMATE' 'EpsonFpMate si era chiuso alle [\d:]+: senza lui gli scontrini non arrivano'
Titolo '9) come sopra, chiusa con Task Manager'
Clic $c.B['Carta']; Start-Sleep 17; Start-Process taskmgr.exe; Start-Sleep 9; & taskkill.exe /F /PID $c.P.Id | Write-Host
$x = Atteso 'chiusura da Task Manager' 90 'BLOCCO CHIUSO A MANO' 'EPSONFPMATE' 'si era chiuso alle'
Get-Process Taskmgr -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 22
Controlla 'email subito' ([string](Get-Content $env:REG_EMAIL -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) -match 'causa probabile: EPSONFPMATE')
Remove-Item 'C:\Manutenzione\email.json', 'C:\Manutenzione\email.dat' -Force; Remove-Item 'C:\Scontrini\IN\*' -Force

Titolo '10) la cassa va avanti ma lo scontrino resta nella cartella'
Modo 'ignora'; AvviaFp; $c = CassaFile; Clic $c.B['Lascia e va avanti']
$x = Atteso 'scontrino fermo' 60 'SCONTRINO FERMO' 'EPSONFPMATE' 'e ancora li dopo \d+ secondi. EpsonFpMate e aperto ma non lo ha mandato'
Start-Sleep 20; Controlla 'detto una volta sola' (@(Nuove 1).Count -eq 0)
Modo 'normale'

Titolo '11) dopo un riavvio del registratore ricorda come passano gli scontrini'
Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $reg = AvviaRegistratore '2'; Start-Sleep 35; [void][T]::SetForegroundWindow([T]::FindWindow([NullString]::Value, 'Cassa finta - vendita'))
Clic $c.B['Carta senza scontrino']
$x = Atteso 'nessuno scontrino, senza averne visti passare prima' 70 'BLOCCO' 'TS RETAIL' 'nessuno scontrino nemmeno a EpsonFpMate'

Titolo '11b) EpsonFpMate si chiude: lo riapre il registratore'
Remove-Item "$blocchi\fpmate_no.txt" -Force
function FpVivo { Get-Process EpsonFpMate -ErrorAction SilentlyContinue | Select-Object -First 1 }
function ChiudiFp { $p = FpVivo; if ($p) { Start-Sleep ([math]::Max(0, 25 - ((Get-Date) - $p.StartTime).TotalSeconds)); Stop-Process -Id $p.Id -Force } }   # aperto da poco non conta (REG_FPVITA)
ChiudiFp
$x = Atteso 'riaperto da solo' 60 'PROGRAMMA CHIUSO' 'EPSONFPMATE' 'si e chiuso: l ho riaperto io alle [\d:]+'
$p = FpVivo; Controlla 'di nuovo aperto, con la priorita di prima' ($p -and $p.PriorityClass -eq 'Normal') ([string]$p.PriorityClass)
Start-Sleep 4; Clic $c.B['Carta']; Start-Sleep 16; Controlla 'le vendite funzionano: niente da salvare' (@(Nuove 2).Count -eq 0)
Write-Host '   va in errore da solo'
Start-Sleep 12; Modo 'errore'; for ($i = 0; $i -lt 60 -and (FpVivo); $i++) { Start-Sleep 1; Get-Process WerFault, WerFaultSecure -ErrorAction SilentlyContinue | Stop-Process -Force }; Modo 'normale'
$x = Atteso 'errore: riaperto da solo' 90 'PROGRAMMA CHIUSO' 'EPSONFPMATE' 'si e chiuso per errore \(.*InvalidOperationException.*\): l ho riaperto io'
Start-Sleep 3
Write-Host '   nella cartella c e uno scontrino vecchio'
if (-not (FpVivo)) { AvviaFp }; Modo 'ignora'; Clic $c.B['Contanti']; Start-Sleep 66; $null = @(Nuove 1)
ChiudiFp
$x = Atteso 'scontrino vecchio: non lo riapre' 60 'PROGRAMMA CHIUSO' 'EPSONFPMATE' 'non si e riaperto: finche e chiuso gli scontrini non escono. Non lo riapro da solo: nella sua cartella c e uno scontrino delle .* mai stampato'
Start-Sleep 5; Controlla 'resta chiuso' (-not (FpVivo))
Remove-Item 'C:\Scontrini\IN\*' -Force; Modo 'normale'; AvviaFp; Start-Sleep 3
ChiudiFp
$x = Atteso 'terza volta: riaperto' 60 'PROGRAMMA CHIUSO' 'EPSONFPMATE' 'l ho riaperto io'
ChiudiFp
$x = Atteso 'dopo tre volte al giorno basta' 60 'PROGRAMMA CHIUSO' 'EPSONFPMATE' 'Non lo riapro da solo: oggi l ho gia riaperto 3 volte'
Controlla 'resta chiuso (3 volte)' (-not (FpVivo))
Set-Content "$blocchi\fpmate_no.txt" 'x'; AvviaFp; Start-Sleep 3

Titolo '12) configurazione scritta in altri modi, rovinata, cartella sparita'
$rx = 'EpsonFpMate: scontrini in C:\\Scontrini\\IN, esiti in C:\\Scontrini\\OUT  '
foreach ($k in 'setting', 'add', 'annidati') {
    $n1 = Registro 'cartella non trovata'; Set-Content $conf '<vuota/>' -Encoding UTF8; for ($i = 0; $i -lt 50 -and (Registro 'cartella non trovata') -le $n1; $i++) { Start-Sleep 1 }
    $n0 = Registro $rx; Set-Content $conf $stili[$k] -Encoding UTF8
    for ($i = 0; $i -lt 50 -and (Registro $rx) -le $n0; $i++) { Start-Sleep 1 }
    Controlla ('configurazione "' + $k + '"') ((Registro $rx) -gt $n0) ([string]$i + ' s')
}
Set-Content $conf '<rovinato><InputFolder>C:\Scontrini\IN'; for ($i = 0; $i -lt 50 -and -not (Registro 'configurazione non letta'); $i++) { Start-Sleep 1 }
Controlla 'configurazione rovinata: solo una riga nel registro' ((Registro 'configurazione non letta') -eq 1)
Clic $c.B['Carta']; Start-Sleep 14; Controlla 'le vendite vanno avanti come prima' (@(Nuove 2).Count -eq 0)
Set-Content $conf $stili['voci'] -Encoding UTF8; Start-Sleep 35
FermaFp; Remove-Item 'C:\Scontrini\IN' -Recurse -Force; Start-Sleep 40; $script:viste = @(Righe).Count   # (qui dice giustamente che EpsonFpMate si e chiuso)
Controlla 'cartella sparita: non prende quella sopra' ((Registro 'scontrini in C:\\Scontrini,') -eq 0 -and [string](Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'EpsonFpMate: scontrini in' } | Select-Object -Last 1) -match 'cartella non trovata')
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'EpsonFpMate' } | Select-Object -Last 8 | Write-Host
$c.P.CloseMainWindow() | Out-Null; Start-Sleep 5; if (-not $c.P.HasExited) { $c.P.Kill() }

Titolo 'Errori del registratore'
Controlla 'registratore ancora acceso' (-not $reg.HasExited)
$e = @(Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue); Controlla 'nessun errore' ($e.Count -eq 0); $e | Select-Object -First 40 | Write-Host
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -notmatch 'debug:' } | Write-Host
Titolo 'Elenco dei problemi (31)'
Bat 31 | Write-Host
Stop-Process -Id $reg.Id -Force; Bat 30 | Write-Host
Stop-Process -Id $fin.Id -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force risultati | Out-Null; Copy-Item $blocchi -Destination risultati -Recurse -Force; Get-ChildItem risultati -Recurse -Include '*.dmp', 'procdump*' | Remove-Item -Force
Write-Host ''
Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
