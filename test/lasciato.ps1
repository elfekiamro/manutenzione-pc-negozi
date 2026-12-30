# TS Retail manda l importo al POS e torna alla vendita senza l esito, come se nessuno avesse pagato, mentre il POS va avanti da solo (Amro, 30/12/2026: succede con i PAX).
# La cassa non si blocca: il registratore se ne accorge lo stesso? Dice chi ha chiuso il collegamento, e dopo quanto il POS ha risposto?
$ErrorActionPreference = 'Continue'
$tr = Get-Content '.\test\riapri.ps1' -Raw; . ([scriptblock]::Create($tr.Substring(0, $tr.IndexOf("Titolo '1) bloccata"))))
Add-Content 'C:\Manutenzione\dispositivi.txt' @('POS 17 perso|127.0.0.53|1470', 'POS 17 chiude|127.0.0.58|1470', 'POS 17 altro|127.0.0.59|1470', 'POS 17 nuovo|127.0.0.64|1470')
$cfg = 'C:\TeamSystem Software\Retail 6.2\FrontEnd\POSConfig'; New-Item -ItemType Directory -Force $cfg | Out-Null
Set-Content "$cfg\TSRetailPOSPayment.config" "HOST=127.0.0.57`r`nPORT=1470`r`nENABLE_LOG_FILE=false`r`nTHREAD_SLEEP=1500`r`nSTOPWATCH_TIMER=50000" -NoNewline
Set-Content "$blocchi\pos_con_esito.txt" @('127.0.0.53', '127.0.0.58', '127.0.0.59')   # da questi un esito lo ha gia visto nei giorni prima
Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $reg = AvviaRegistratore 'l'; Start-Sleep 25
function Casella2 { [string](Get-Content C:\Windows\Temp\casella.txt -ErrorAction SilentlyContinue) }
function Apri17($sec) {
    $p = Start-Process $exe -ArgumentList @([string]$sec, 'pos17') -PassThru; $null = $p.Handle; $h = [IntPtr]::Zero
    for ($i = 0; $i -lt 40 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep 1; $h = [T]::FindWindow([NullString]::Value, 'Cassa finta - vendita') }
    Start-Sleep 1; [void][T]::SetForegroundWindow($h); $w = [System.Windows.Automation.AutomationElement]::FromHandle($h); $d = @{}
    foreach ($n in 'POS17 fretta', 'POS17 perso') { $e = Trova $w $n; if ($e) { $d[$n] = @(Centro $e) } else { $script:no++; Write-Host ('   !!! NO pulsante ' + $n) } }
    Start-Sleep 36; @{ P = $p; B = $d }
}
function Paga($ip) { Set-Content C:\finto_pos.txt $ip -Encoding ASCII; Clic $c.B['POS17 fretta']; Start-Sleep 4 }
$vendita = '^torna alla vendita '; $manca = 'TS RETAIL, NON HA ASPETTATO IL POS'

Titolo '1) il POS risponde subito: pagamento normale'
$c = Apri17 60; $null = @(Nuove 1); Paga '127.0.0.57'; Start-Sleep 24
Controlla 'pagato' ((Casella2) -match '^pagato ') (Casella2); Controlla 'niente da segnare' (@(Nuove 4).Count -eq 0)
for ($i = 0; $i -lt 90 -and @(Get-Content "$blocchi\pos_con_esito.txt") -notcontains '127.0.0.57'; $i++) { Start-Sleep 1 }; Controlla 'ricorda che questo POS un esito lo manda' (@(Get-Content "$blocchi\pos_con_esito.txt") -contains '127.0.0.57') ("dopo $i secondi")

Titolo '2) il POS dice "ricevuto" dopo 2,6 secondi: TS Retail ne aspetta 1,5'
Paga '127.0.0.57'; Controlla 'la cassa e tornata alla vendita' ((Casella2) -match $vendita) (Casella2)
$x = Atteso 'lo scrive' 45 'PAGAMENTO' $manca 'dopo 1,5 secondi ha chiuso il collegamento: il .ricevuto. del POS e arrivato dopo 2,[67] secondi, troppo tardi\..*Nell altro pagamento, riuscito, il .ricevuto. era arrivato dopo 0,\d secondi'
if ($x) {
    $r = Rapporto $x; Mostra $x.Cartella 45
    Controlla 'che cosa fare' ($r -match 'Cosa fare: guarda la ricevuta del POS.*senza mandare di nuovo l importo.*adesso 1500.*almeno 3[012]00: provalo su UNA cassa sola.*TeamSystem')
    Controlla 'in ordine: importo, chiusura, ricevuto' ($r -match '(?s)TS Retail --> POS carte[^\r\n]*170 byte.*TS Retail chiude il collegamento.*POS carte[^\r\n]*--> TS Retail: 3 byte \(= ricevuto\)')
    Controlla 'come finisce, e il programma' ($r -match 'Come finisce: +la vendita e rimasta aperta' -and $r -match 'TS Retail non e bloccato: e tornato alla pagina della vendita')
    Controlla 'la foto dello schermo' ((Test-Path "$blocchi\$($x.Cartella)\schermo.jpg") -and $r -match 'foto dello schermo poco dopo')
}
Titolo '2b) toccano il pulsante "!": la segnalazione dice perche'
$n = ApriNota; [void](Premi 'Pagamento con bancomat: POS ok'); [void](Premi '^SALVA$')
$x = Atteso 'segnalato' 60 'SEGNALATO' $manca 'segnalato da chi era alla cassa\. TS Retail ha mandato l importo .*arrivato dopo 2,[67] secondi'; if ($x) { Controlla 'con che cosa fare e la nota' ((Rapporto $x) -match '(?s)Chi era alla cassa dice:[^\r\n]*POS ok.*Cosa fare: guarda la ricevuta del POS') }
Titolo '2c) succede ancora: lo scrive, ma l email e una sola'
Paga '127.0.0.57'; $x = Atteso 'la seconda volta' 45 'PAGAMENTO' $manca 'troppo tardi'; Start-Sleep 5
$em = [string](Get-Content $env:REG_EMAIL -Raw -Encoding UTF8 -ErrorAction SilentlyContinue); $k = ([regex]::Matches($em, 'TS Retail torna alla vendita senza l esito del POS - causa probabile: TS RETAIL, NON HA ASPETTATO IL POS')).Count; Controlla 'una email sola' ($k -eq 1) ([string]$k)

Titolo '3) il POS non risponde per niente, e tiene aperto il collegamento'
Paga '127.0.0.57'; $x = Atteso 'lo scrive senza aspettare che il POS chiuda' 40 'PAGAMENTO' $manca 'dopo 1,5 secondi ha chiuso il collegamento: il POS non gli aveva risposto .ricevuto., e non lo ha fatto nemmeno dopo'
Titolo '4) il POS chiude lui, senza rispondere'
Paga '127.0.0.58'; Controlla 'la cassa e tornata alla vendita' ((Casella2) -match $vendita) (Casella2); $x = Atteso 'chi ha chiuso' 45 'PAGAMENTO' 'POS, HA CHIUSO IL COLLEGAMENTO' 'il POS ha chiuso il collegamento, senza rispondere .ricevuto.'
if ($x) { $r = Rapporto $x; Controlla 'che cosa fare' ($r -match 'THREAD_SLEEP in TS Retail non serve' -and $r -match 'il POS chiude il collegamento') }
Titolo '5) il POS risponde, ma non "ricevuto"'
Paga '127.0.0.59'; $x = Atteso 'risposta non capita' 45 'PAGAMENTO' 'POS, RISPOSTA NON CAPITA DA TS RETAIL' 'Il POS ha risposto dopo 0,\d secondi, ma non con il .ricevuto. che TS Retail si aspetta'
Titolo '6) un POS da cui non ha mai visto un esito: non sa come risponde, non lo segna'
Paga '127.0.0.64'; Start-Sleep 28; Controlla 'non lo segna' (@(Nuove 4).Count -eq 0); Controlla 'ma lo dice nel registro' ((Registro 'il collegamento con 127\.0\.0\.64 e finito senza un esito, ma da questo POS non ne ho mai visti') -eq 1)
Titolo '7) nel file del POS la riga THREAD_SLEEP manca: TS Retail aspetta solo 0,6 secondi. E dopo 5 volte nello stesso giorno basta una riga'
Set-Content "$cfg\TSRetailPOSPayment.config" "HOST=127.0.0.57`r`nPORT=1470`r`nENABLE_LOG_FILE=false" -NoNewline; Set-Content 'C:\Manutenzione\dispositivi.txt' (Get-Content 'C:\Manutenzione\dispositivi.txt'); Start-Sleep 15
Paga '127.0.0.57|600'; $x = Atteso 'la sesta volta' 45 'PAGAMENTO' $manca 'dopo 0,6 secondi ha chiuso il collegamento: il .ricevuto. del POS e arrivato dopo 2,[67] secondi, troppo tardi.*L importo precedente a questo POS era di '; if ($x) { Controlla 'senza cartella e senza foto' (-not $x.Cartella) ([string]$x.Cartella) }
Titolo '8) chiudono il programma mentre il cliente paga: non e questo il caso'
Clic $c.B['POS17 perso']; Start-Sleep 4; Stop-Process -Id $c.P.Id -Force; Start-Sleep 30; Controlla 'nessun pagamento lasciato a meta' (@(Nuove 4 | Where-Object { $_.Tipo -eq 'PAGAMENTO' }).Count -eq 0)

Titolo 'Errori del registratore'
Controlla 'registratore ancora acceso' (-not $reg.HasExited)
$e = @(Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue); Controlla 'nessun errore' ($e.Count -eq 0); $e | Select-Object -First 40 | Write-Host
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -notmatch 'debug:' } | Write-Host
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*C:\dito.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Stop-Process -Id $fin.Id -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
