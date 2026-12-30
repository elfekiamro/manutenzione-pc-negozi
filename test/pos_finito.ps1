# Il cliente ha pagato, il POS ha dato il suo scontrino, ma TS Retail resta ad aspettare: l esito e arrivato al PC o no? Con un POS come quelli italiani (avvisi da 22 byte, esito da 74)
$ErrorActionPreference = 'Continue'
$tr = Get-Content '.\test\riapri.ps1' -Raw; . ([scriptblock]::Create($tr.Substring(0, $tr.IndexOf("Titolo '1) bloccata"))))
Add-Content 'C:\Manutenzione\dispositivi.txt' @('POS 17|127.0.0.52|1470', 'POS 17 perso|127.0.0.53|1470', 'POS 17 valuta|127.0.0.55|1470', 'POS 17 lento|127.0.0.56|1470', 'POS 17 tardi|127.0.0.57|1470')
# questo POS non e in elenco: sta solo nelle impostazioni di TS Retail, con il suo tempo massimo
$cfg = 'C:\TeamSystem Software\Retail 6.2\FrontEnd\POSConfig'; New-Item -ItemType Directory -Force $cfg | Out-Null
Set-Content "$cfg\TSRetailPOSPayment.config" "HOST=127.0.0.54`r`nPORT=1470`r`nSEND_TIMEOUT=10000`r`nRECEIVE_TIMEOUT=10000`r`nENABLE_PRINT_ECR=false`r`nENABLE_LOG_FILE=false`r`nTHREAD_SLEEP=1500`r`nSTOPWATCH_TIMER=45000" -NoNewline
# un POS che non risponde al ping ma in rete c e (scheda Ingenico), e uno che non c e proprio. (Il router di queste macchine non risponde al ping)
$rt = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -AddressFamily IPv4 | Sort-Object RouteMetric | Select-Object -First 1; $b3 = $rt.NextHop -replace '\.\d+$', '.'
New-NetNeighbor -InterfaceIndex $rt.ifIndex -IPAddress ($b3 + '78') -LinkLayerAddress 'B400164C0472' -State Permanent | Out-Null
Add-Content 'C:\Manutenzione\dispositivi.txt' @(('POS senza ping|' + $b3 + '78|'), ('POS spento|' + $b3 + '79|'))
# una pagina di Chrome aperta sulla cassa automatica, che le parla ogni secondo (cosi e a Torino): non e TS Retail
New-Item -ItemType Directory -Force C:\finto | Out-Null
Set-Content C:\finto\chrome.cs 'using System.Net.Sockets; using System.Threading; class C { static void Main() { while (true) { try { using (var c = new TcpClient()) { c.Connect("127.0.0.71", 8080); var s = c.GetStream(); while (true) { s.Write(new byte[69], 0, 69); if (s.Read(new byte[500], 0, 500) == 0) break; Thread.Sleep(1000); } } } catch { } Thread.Sleep(1000); } } }'
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /target:winexe '/out:C:\finto\chrome.exe' C:\finto\chrome.cs; $chr = Start-Process C:\finto\chrome.exe -PassThru
Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $reg = AvviaRegistratore 'p'; Start-Sleep 25
function Cassa17($sec) {
    $p = Start-Process $exe -ArgumentList @([string]$sec, 'pos17') -PassThru; $null = $p.Handle; $h = [IntPtr]::Zero
    for ($i = 0; $i -lt 40 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep 1; $h = [T]::FindWindow([NullString]::Value, 'Cassa finta - vendita') }
    Start-Sleep 1; [void][T]::SetForegroundWindow($h); $w = [System.Windows.Automation.AutomationElement]::FromHandle($h); $d = @{}
    foreach ($n in 'POS17 normale', 'POS17 perso', 'POS17 con tempo', 'POS17 non legge', 'POS17 ok e poi ferma', 'Cifra', 'POS17 perso e poi ferma', 'POS17 ignora l esito', 'POS17 ciclo', 'POS17 ciclo buono', 'POS17 ciclo sordo', 'POS17 ciclo imprevisto', 'POS17 ciclo valuta', 'POS17 ciclo lento', 'POS17 fretta') { $e = Trova $w $n; if ($e) { $d[$n] = @(Centro $e) } else { $script:no++; Write-Host ('   !!! NO pulsante non trovato: ' + $n) } }
    Start-Sleep 36; @{ P = $p; B = $d }
}
$perso = 'Il POS ha finito e ha dato il suo scontrino.*l esito non .*arrivato.*solo un avviso, non l esito.*si e perso tra il POS e questo PC'

Titolo '1) pagamento normale con gli avvisi: niente da segnalare'
$c = Cassa17 30; foreach ($i in 1, 2) { Clic $c.B['POS17 normale']; Start-Sleep 14 }
Controlla 'nessun problema registrato' (@(Nuove 4).Count -eq 0); Controlla 'li conta come attese normali' ((Registro 'attesa normale: .*POS 17') -ge 1) ([string](Registro 'attesa normale: .*POS 17'))

Titolo '2) il POS finisce ma l esito non arriva mai: toccano la cassa, e la finestra si apre da sola'
$domanda = 'TS Retail aspetta ancora la risposta di "POS 17 perso" dalle [\d:]+\. Guarda il POS: ha gia finito e dato il suo scontrino'
Chiudi2; $c = Cassa17 120; $v = $c.P.Id; $t1 = Get-Date; Clic $c.B['POS17 perso']; Start-Sleep 14
foreach ($i in 1..3) { [void](Tocco $c.B['Cifra']); Start-Sleep -Milliseconds 1500 }; $t3 = Get-Date
for ($i = 0; $i -lt 120 -and -not (Finestra); $i++) { Start-Sleep -Milliseconds 100 }
Controlla 'toccano mentre aspetta il POS: la finestra si apre da sola' ([bool](Finestra)) ('dopo ' + [math]::Round(((Get-Date) - $t3).TotalSeconds, 1) + ' secondi'); $spenti = Pulsante 'STA ANCORA PAGANDO' 0.5; Controlla 'appena aperta i pulsanti sono spenti' (-not $spenti)
Controlla 'che cosa chiede' ([bool](Aspetta ($domanda + '[\s\S]*NON chiudere il programma dalla finestra di Windows') 6)); FotoSchermo 'pos0'
[void](Premi 'STA ANCORA PAGANDO'); Start-Sleep 1; Controlla 'sta ancora pagando: si chiude e non tocca niente' (-not (Finestra) -and -not $c.P.HasExited); Start-Sleep 10; Controlla 'se non toccano piu non si riapre' (-not (Finestra))
foreach ($i in 1..3) { [void](Tocco $c.B['Cifra']); Start-Sleep -Milliseconds 1500 }
$cart = $null; for ($i = 0; $i -lt 16 -and -not $cart; $i++) { Start-Sleep 1; $cart = Get-ChildItem $blocchi -Directory -Filter 'blocco_*' | Where-Object { $_.CreationTime -gt $t1 } | Select-Object -First 1 }
Controlla 'toccano mentre aspetta il POS: raccoglie subito le prove' ([bool]$cart) ('dopo ' + [int]((Get-Date) - $t1).TotalSeconds + ' secondi')
if ([bool](Aspetta $domanda 15)) {
    Controlla 'toccano ancora: chiede di nuovo se il POS ha finito' $true; Start-Sleep 3; FotoSchermo 'pos1'
    $r = (Finestra).Current.BoundingRectangle; Controlla 'sta nello schermo' ($r.Top -ge 0 -and $r.Bottom -le [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Height) ([string]$r)
    Controlla 'si puo sbloccare anche se il pagamento e annullato' ([bool](Pulsante 'PAGAMENTO ANNULLATO O POS SPENTO' 3))
    $t2 = Get-Date; [void](Premi 'SI, IL POS HA FINITO')
    $x = Aspetta 'ripartito senza chiuderlo: la vendita dovrebbe essere ancora aperta.*il cliente HA GIA PAGATO: chiudi la vendita senza mandare di nuovo l importo al POS' 60; Controlla 'sbloccata senza chiuderla' ([bool]$x -and -not $c.P.HasExited -and $c.P.Responding) ('dopo ' + [int]((Get-Date) - $t2).TotalSeconds + ' secondi'); FotoSchermo 'pos2'
    Start-Sleep 8; Controlla 'l avviso resta finche non lo toccano' ([bool](Finestra)); [void](Premi '^OK$'); Start-Sleep 4; Controlla 'la cassa torna davanti' ([T]::FindWindow([NullString]::Value, 'Cassa finta - vendita') -eq [Fin2]::GetForegroundWindow())
} else { Controlla 'toccano ancora: chiede di nuovo se il POS ha finito' $false; $n = ApriNota; [void](Premi '^SBLOCCA TS RETAIL'); [void](Premi 'SI, IL POS HA FINITO') }
$x = Atteso 'l esito non e arrivato' 60 'SEGNALATO' 'POS, ESITO NON ARRIVATO' $perso
if ($x) {
    $r = Rapporto $x; Controlla 'la frase di chi era alla cassa' ($r -match 'Chi era alla cassa dice:.*Il POS ha finito ed e uscito il suo scontrino'); Controlla 'che cosa fare' ($r -match 'Cosa fare: chiama l assistenza del POS.*TeamSystem')
    Controlla 'gli avvisi nella cronologia' ($r -match '44 byte \(= avviso, non e l esito\)' -and $r -match '3 byte \(= ricevuto\)'); Controlla 'i tocchi dati mentre era bloccata' (([regex]::Matches($r, 'toccano lo schermo, ma la finestra e bloccata')).Count -ge 2) ([string]([regex]::Matches($r, 'toccano lo schermo, ma la finestra e bloccata')).Count); Controlla 'la funzione che aspettava' ($r -match 'Dentro il programma: aspettava una risposta dalla rete')
    Controlla 'come e finita' ($r -match 'Come finisce: +chi e alla cassa ha staccato il collegamento con il POS con il pulsante, e il programma e ripartito')
}
Clic $c.B['POS17 normale']; Start-Sleep 14; Controlla 'la cassa sbloccata lavora: pagamento normale' (@(Nuove 4).Count -eq 0 -and -not $c.P.HasExited)

Titolo '2b) pagamento annullato o POS spento'
Clic $c.B['POS17 perso']; Start-Sleep 12; $n = ApriNota
if ((Premi '^SBLOCCA TS RETAIL') -and (Premi 'PAGAMENTO ANNULLATO O POS SPENTO')) { $x = Aspetta 'ripartito senza chiuderlo.*Stava aspettando "POS 17 perso": guarda li se il cliente ha pagato, prima di rifare il pagamento' 60; Controlla 'sbloccata, e dice di guardare il POS' ([bool]$x -and -not $c.P.HasExited); [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'SEGNALATO' 'POS' 'non ha ancora mandato l esito'

Titolo '2c) staccare il collegamento non basta: la chiude e la riapre'
Chiudi2; $c = Cassa17 120; $v = $c.P.Id; Clic $c.B['POS17 perso e poi ferma']; Start-Sleep 12; $n = ApriNota
if ((Premi '^SBLOCCA TS RETAIL') -and (Premi 'SI, IL POS HA FINITO')) { $x = Aspetta 'Fatto, TS Retail si sta riaprendo.*il cliente HA GIA PAGATO: rifai lo scontrino senza mandare di nuovo l importo al POS' 90; Controlla 'riaperta, e dice di non far pagare di nuovo' ([bool]$x -and $c.P.HasExited); FotoSchermo 'pos3'; [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'BLOCCO CHIUSO A MANO' 'POS, ESITO NON ARRIVATO' 'Il POS ha finito e ha dato il suo scontrino.*l esito non era ancora arrivato'
$p = Cassa2 $v; if ($p) { Controlla 'aperta con gli stessi argomenti' ((Get-CimInstance Win32_Process -Filter ('ProcessId=' + $p.Id)).CommandLine -match 'CassaFinta\.exe" 120 pos17\s*$') }

Titolo '2d) l esito e arrivato, ma il programma aspetta ancora il POS: anche qui basta staccare'
Chiudi2; $c = Cassa17 120; $v = $c.P.Id; Clic $c.B['POS17 ignora l esito']; $t1 = Get-Date
Controlla 'la finestra si apre da sola' ([bool](Aspetta 'POS 17" alle [\d:]+ ha risposto, ma il programma non ha letto la risposta' 60)) ('dopo ' + [int]((Get-Date) - $t1).TotalSeconds + ' secondi dalla richiesta'); FotoSchermo 'proposta'
if (Premi '^SBLOCCA TS RETAIL') { $x = Aspetta 'ripartito senza chiuderlo.*il cliente HA GIA PAGATO: chiudi la vendita' 60; Controlla 'sbloccata senza chiuderla' ([bool]$x -and -not $c.P.HasExited); [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'SEGNALATO' 'TS RETAIL' 'ha risposto alle [\d:]+ \(74 byte.*bloccato altri'
Titolo '2e) esito arrivato, programma fermo per altro: staccare non basta'
Start-Sleep 5; Clic $c.B['POS17 non legge']; [void](Aspetta 'non ha letto la risposta' 60); [void](Premi '^NO, NON ADESSO'); Start-Sleep 3; Controlla 'dico di no: non tocca niente e non lo richiede' (-not (Finestra) -and -not $c.P.HasExited); Start-Sleep 12; Controlla 'non si riapre da sola' (-not (Finestra))
$n = ApriNota; if ((Premi '^SBLOCCA TS RETAIL') -and (Premi '^SBLOCCA TS RETAIL$')) { $x = Aspetta 'Fatto, TS Retail si sta riaprendo.*Il POS aveva gia risposto alle [\d:]+ e non vedo passare lo scontrino' 90; Controlla 'riaperta' ([bool]$x -and $c.P.HasExited); [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'BLOCCO CHIUSO A MANO' 'TS RETAIL' 'ha risposto alle [\d:]+ \(74 byte'

# --- come TS Retail 6.2: chiede di continuo se e arrivato qualcosa, senza un tempo massimo, e se il collegamento cade non se ne accorge ---
function Casella { [string](Get-Content 'C:\Windows\Temp\casella.txt' -Raw) }
function ProvaCiclo($nome) {
    $script:c = Cassa17 120; $v = $c.P.Id; Clic $c.B['POS17 ciclo']; Start-Sleep 14; $n = ApriNota
    if ((Premi '^SBLOCCA TS RETAIL') -and (Premi 'SI, IL POS HA FINITO')) {
        $t2 = Get-Date; $x = Aspetta 'ripartito senza chiuderlo: la vendita dovrebbe essere ancora aperta\. Se mostra un errore tocca OK o Continua.*HA GIA PAGATO' 60
        Controlla ($nome + ': sbloccata senza chiuderla') ([bool]$x -and -not $c.P.HasExited -and $c.P.Responding) ('dopo ' + [int]((Get-Date) - $t2).TotalSeconds + ' secondi: ' + $x); FotoSchermo ('ciclo ' + $nome); [void](Premi '^OK$')
    }
    Controlla ($nome + ': il programma ha ricevuto un errore di rete') ((Casella) -match '^errore POS 10038') (Casella)
    $x = Atteso ($nome + ': rapporto') 60 'SEGNALATO' 'POS, ESITO NON ARRIVATO' 'l esito non era ancora arrivato.*TS Retail la aspetta nella funzione \S*waitAnswer.*che chiede di continuo se e arrivato qualcosa.*non ha un tempo massimo'
    if ($x) {
        $r = Rapporto $x; Controlla ($nome + ': la presa giusta') ((Registro 'presa di rete \d+ di TS Retail con 127\.0\.0\.54:1470: chiusa') -ge 1) ([string](Registro 'presa di rete .*: chiusa'))
        Controlla ($nome + ': come e finita') ($r -match 'Come finisce: +chi e alla cassa ha staccato il collegamento con il POS con il pulsante, e il programma e ripartito'); Controlla ($nome + ': la funzione che aspettava') ($r -match 'Dentro il programma: aspettava una risposta dalla rete, nella funzione \S*waitAnswer')
    }
    # e lavora ancora: tre pagamenti normali con lo stesso giro
    $v2 = Registro 'attesa normale: .*POS 17'; foreach ($i in 1..3) { Clic $c.B['POS17 ciclo buono']; Start-Sleep 13; Controlla ($nome + ': dopo, pagamento ' + $i) ((Casella) -match '^pagato ') (Casella) }
    Controlla ($nome + ': i pagamenti normali non sono problemi') (@(Nuove 4).Count -eq 0 -and -not $c.P.HasExited); $x
}
Titolo '2f) come TS Retail 6.2: il pulsante lo sblocca senza chiuderlo'
Chiudi2; $x = @(ProvaCiclo '64 bit')[-1]
if ($x) { $r = Rapporto $x; Controlla 'il POS lo conosce dalle impostazioni di TS Retail' ($r -match 'POS carte \(dalle impostazioni di TS Retail\)'); Controlla 'le impostazioni sono nel rapporto' ($r -match 'HOST=127\.0\.0\.54 +PORT=1470.*STOPWATCH_TIMER=45000' -and $r -match 'Il registro del POS di TS Retail e spento')
    Controlla 'la pagina di Chrome aperta sulla cassa automatica: la dice, ma non riempie la cronologia' ($r -match 'gli parla anche una pagina web aperta' -and $r -notmatch '(?m)^  \d\d:.*chrome')
    Controlla 'POS che non risponde al ping: in rete c e' ($r -match 'POS senza ping +\S+ +in rete c e \(al ping non risponde\)'); Controlla 'quello spento no' ($r -match 'POS spento +\S+ +non ha mai risposto'); @($r -split "`r?`n" | Select-String 'Apparecchi della cassa in rete' -Context 0, 16) | ForEach-Object { Write-Host $_ } }
Titolo '2g) lo stesso a 32 bit, come TS Retail'
Chiudi2; $exe64 = $exe; $exe = 'C:\TeamSystem\TSRetail\CassaFinta32.exe'
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /target:winexe /platform:x86 "/out:$exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll "$root\test\cassa_finta.cs"
$null = ProvaCiclo '32 bit'
Titolo '2h) nessuno tocca niente: oltre il suo tempo massimo lo dice'
[void]$c.P.CloseMainWindow(); Start-Sleep 25; $exe = $exe64; $null = @(Nuove 1)
$c = Cassa17 60; Clic $c.B['POS17 perso']; Start-Sleep 2; Set-Content "$cfg\TSRetailPOSPayment.config" "HOST=127.0.0.53`r`nPORT=1470`r`nSTOPWATCH_TIMER=20000" -NoNewline; Set-Content 'C:\Manutenzione\dispositivi.txt' (Get-Content 'C:\Manutenzione\dispositivi.txt')
$x = Atteso 'oltre il tempo' 100 'BLOCCO' 'POS' 'Nelle impostazioni di TS Retail il tempo per il POS e 20 secondi \(STOPWATCH_TIMER\): era gia passato e il programma aspettava ancora'
Titolo '2i) non si sblocca nemmeno cosi: la chiude e la riapre'
Set-Content "$cfg\TSRetailPOSPayment.config" "HOST=127.0.0.54`r`nPORT=1470`r`nSTOPWATCH_TIMER=45000" -NoNewline; Set-Content 'C:\Manutenzione\dispositivi.txt' (Get-Content 'C:\Manutenzione\dispositivi.txt')
Chiudi2; $c = Cassa17 120; $v = $c.P.Id; Clic $c.B['POS17 ciclo sordo']; Start-Sleep 12; $n = ApriNota
if ((Premi '^SBLOCCA TS RETAIL') -and (Premi 'SI, IL POS HA FINITO')) { $x = Aspetta 'Fatto, TS Retail si sta riaprendo.*HA GIA PAGATO' 90; Controlla 'chiusa e riaperta' ([bool]$x -and $c.P.HasExited); [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'BLOCCO CHIUSO A MANO' 'POS, ESITO NON ARRIVATO' 'l esito non era ancora arrivato'
Titolo '2m) cambio valuta attivo sul POS: l esito ha un altra forma, TS Retail non lo riconosce'
Chiudi2; $c = Cassa17 120; $v = $c.P.Id; Clic $c.B['POS17 ciclo valuta']; $n = Aspetta 'ha risposto, ma il programma non ha letto la risposta' 60; Controlla 'la finestra si apre da sola' ([bool]$n)
if (Premi '^SBLOCCA TS RETAIL') { $x = Aspetta 'ripartito senza chiuderlo.*HA GIA PAGATO: chiudi la vendita senza mandare di nuovo l importo al POS' 60; Controlla 'sbloccata senza chiuderla' ([bool]$x -and -not $c.P.HasExited); [void](Premi '^OK$') }
$x = Atteso 'cambio valuta' 60 'SEGNALATO' 'TS RETAIL, CAMBIO VALUTA' 'ha risposto alle [\d:]+ \(120 byte.*Il POS lo ha mandato 3 volte, perche TS Retail non gli ha risposto.*nella forma con il cambio valuta.*Nel registro del POS questo pagamento e RIUSCITO \(56,49 euro\)'
if ($x) { Controlla 'che cosa fare' ((Rapporto $x) -match 'Cosa fare: sul POS cerca nel menu "Abilitazione DCC", scegli DISATTIVO') }
Titolo '2n) il POS e solo lento: toccano, la finestra si apre, e quando il POS risponde si chiude da sola'
Chiudi2; $c = Cassa17 120; $v0 = Registro 'attesa normale: .*POS 17 lento'; Clic $c.B['POS17 ciclo lento']; Start-Sleep 11; foreach ($i in 1..3) { [void](Tocco $c.B['Cifra']); Start-Sleep -Milliseconds 1500 }
Controlla 'la finestra si apre da sola' ([bool](Aspetta 'TS Retail aspetta ancora la risposta di "POS 17 lento"' 15)); for ($i = 0; $i -lt 60 -and (Finestra); $i++) { Start-Sleep 1 }; Controlla 'il POS ha risposto: si chiude da sola' (-not (Finestra)) ("dopo $i secondi"); Start-Sleep 3
Controlla 'il pagamento e andato bene e la cassa e davanti' ((Casella) -match '^pagato ' -and [T]::FindWindow([NullString]::Value, 'Cassa finta - vendita') -eq [Fin2]::GetForegroundWindow()) (Casella); Controlla 'non e un problema' (@(Nuove 6).Count -eq 0 -and (Registro 'attesa normale: .*POS 17 lento') -gt $v0)
Titolo '2p) il POS dice "ricevuto" tardi: TS Retail torna alla vendita e il POS va avanti da solo'
Chiudi2; $c = Cassa17 120; Clic $c.B['POS17 fretta']; Start-Sleep 16; Controlla 'quando il POS risponde subito: pagato, niente da segnalare' ((Casella) -match '^pagato ' -and @(Nuove 6).Count -eq 0) (Casella)
Clic $c.B['POS17 fretta']; $x = Atteso 'risponde dopo 2,6 secondi: lo scrive' 45 'PAGAMENTO' 'TS RETAIL, NON HA ASPETTATO IL POS' 'ha mandato l importo a .POS 17 tardi. .*e dopo 1[.,]\d secondi ha chiuso il collegamento, perche il POS non gli aveva ancora risposto .ricevuto.\. .*va avanti da solo'
Controlla 'la cassa e tornata alla vendita' ((Casella) -match '^torna alla vendita ' -and -not $c.P.HasExited) (Casella)
if ($x) { $r = Rapporto $x; Controlla 'che cosa fare' ($r -match 'Cosa fare: guarda la ricevuta del POS.*senza mandare di nuovo l importo.*THREAD_SLEEP') ; Controlla 'come e finita, e il programma' ($r -match 'Come finisce: +la vendita e rimasta aperta' -and $r -match 'TS Retail non e bloccato: e tornato alla pagina della vendita'); $r -split "`r?`n" | Select-Object -First 12 | ForEach-Object { Write-Host ('      | ' + $_) } }
Clic $c.B['POS17 fretta']; $x = Atteso 'la seconda volta lo scrive ancora' 45 'PAGAMENTO' 'TS RETAIL, NON HA ASPETTATO IL POS' 'va avanti da solo'
$em = [string](Get-Content $env:REG_EMAIL -Raw -Encoding UTF8 -ErrorAction SilentlyContinue); Controlla 'una email sola al giorno' (([regex]::Matches($em, 'Oggetto: [^\r\n]*il POS va avanti da solo e TS Retail torna alla vendita')).Count -eq 1) ([string]([regex]::Matches($em, 'Oggetto: [^\r\n]*il POS va avanti da solo')).Count)
Titolo '2l) all errore di rete il programma si chiude da solo: la riapre'
Chiudi2; $c = Cassa17 120; $v = $c.P.Id; Clic $c.B['POS17 ciclo imprevisto']; Start-Sleep 12; $n = ApriNota
if ((Premi '^SBLOCCA TS RETAIL') -and (Premi 'SI, IL POS HA FINITO')) { $x = Aspetta 'Fatto, TS Retail si sta riaprendo.*HA GIA PAGATO' 90; Controlla 'riaperta' ([bool]$x -and $c.P.HasExited -and (Cassa2 $v)); [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'BLOCCO CHIUSO A MANO' 'POS, ESITO NON ARRIVATO' 'l esito non era ancora arrivato'; if ($x) { Controlla 'come e finita' ((Rapporto $x) -match 'Come finisce: +chi e alla cassa ha toccato il pulsante: ho staccato il POS, il programma si e chiuso con un errore \(System\.Net\.Sockets\.SocketException\)') }
Set-Content "$cfg\TSRetailPOSPayment.config" "HOST=127.0.0.54`r`nPORT=1470`r`nSTOPWATCH_TIMER=45000" -NoNewline; Set-Content 'C:\Manutenzione\dispositivi.txt' (Get-Content 'C:\Manutenzione\dispositivi.txt')
# il POS senza ping sparisce dalla rete: se ne accorge lo stesso
Remove-NetNeighbor -IPAddress ($b3 + '78') -Confirm:$false; for ($i = 0; $i -lt 90 -and -not (Registro 'RETE: "POS senza ping" .* non risponde piu'); $i++) { Start-Sleep 1 }; Controlla 'POS senza ping sparito dalla rete: se ne accorge' ((Registro 'RETE: "POS senza ping" .* non risponde piu') -ge 1) ("dopo $i secondi")

Titolo '3) lo stesso, ma toccano la nota e chiudono da Task Manager'
Chiudi2; $c = Cassa17 120; Clic $c.B['POS17 perso']; Start-Sleep 12; $n = ApriNota
[void](Premi 'Pagamento con bancomat: POS ok'); [void](Premi '^SALVA$'); Controlla 'dopo SALVA chiede se sbloccarlo' ([bool](Aspetta 'Guarda il POS: ha gia finito e dato il suo scontrino' 8)); Start-Sleep 3; Start-Process taskmgr.exe; Start-Sleep 9; Stop-Process -Id $c.P.Id -Force; Start-Sleep 1; Get-Process Taskmgr -ErrorAction SilentlyContinue | Stop-Process -Force
for ($i = 0; $i -lt 40 -and (Finestra); $i++) { Start-Sleep 1 }; Controlla 'la finestra si chiude da sola' (-not (Finestra)) ('dopo ' + $i + ' secondi')
$x = Atteso 'con la nota' 60 'BLOCCO CHIUSO A MANO' 'POS, ESITO NON ARRIVATO' $perso; if ($x) { Controlla 'la nota e nel rapporto' ((Rapporto $x) -match 'Chi era alla cassa dice:.*POS ok, scontrino NON stampato') }

Titolo '3a) dopo SALVA il pulsante "!" risponde subito'
Chiudi2; $c = Cassa17 120; Clic $c.B['POS17 perso']; Start-Sleep 12; $n = ApriNota
[void](Premi 'Il programma non risponde ai tocchi'); [void](Premi '^SALVA$'); Controlla 'dopo SALVA chiede se sbloccarlo' ([bool](Aspetta 'Guarda il POS: ha gia finito' 8)); [void](Premi 'STA ANCORA PAGANDO'); [void](Premi '^ANNULLA$'); Start-Sleep 1; $t2 = Get-Date; $n = ApriNota
Controlla 'la finestra si riapre subito' ([bool]$n) ('dopo ' + [int]((Get-Date) - $t2).TotalSeconds + ' secondi')
if ((Premi '^SBLOCCA TS RETAIL') -and (Premi 'SI, IL POS HA FINITO')) { $x = Aspetta 'ripartito senza chiuderlo' 60; Controlla 'sbloccata' ([bool]$x -and -not $c.P.HasExited); [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'SEGNALATO' 'POS, ESITO NON ARRIVATO' 'l esito non era ancora arrivato'
Titolo '3b) tocca la nota, SALVA, e poi SI: sbloccata'
Chiudi2; $c = Cassa17 120; Clic $c.B['POS17 perso']; Start-Sleep 12; $n = ApriNota
[void](Premi 'Pagamento con bancomat: POS ok'); [void](Premi '^SALVA$'); [void](Premi 'SI, IL POS HA FINITO')
$x = Aspetta 'ripartito senza chiuderlo.*HA GIA PAGATO' 60; Controlla 'sbloccata' ([bool]$x -and -not $c.P.HasExited); [void](Premi '^OK$')
$x = Atteso 'rapporto' 60 'SEGNALATO' 'POS, ESITO NON ARRIVATO' $perso; if ($x) { $r = Rapporto $x; Controlla 'la nota c e, una volta sola' (([regex]::Matches($r, 'Chi era alla cassa dice:[^\r\n]*POS ok, scontrino NON stampato')).Count -eq 1 -and (Registro 'NOTA di chi era alla cassa: .*POS ok') -eq 2) ([string](Registro 'NOTA di chi era alla cassa: .*POS ok')) }

Titolo '4) l esito arriva al PC ma il programma non lo legge'
Chiudi2; $c = Cassa17 30; Clic $c.B['POS17 non legge']
$x = Atteso 'esito non letto' 80 'BLOCCO' 'TS RETAIL' 'ha risposto alle [\d:]+ \(74 byte, dopo [78] secondi\).*Il POS lo ha mandato 3 volte, perche TS Retail non gli ha risposto.*NIENTE'
Titolo '5) l esito arriva, il programma risponde ricevuto e poi resta fermo'
Start-Sleep 5; Clic $c.B['POS17 ok e poi ferma']
$x = Atteso 'esito letto' 80 'BLOCCO' 'TS RETAIL' 'ha risposto alle [\d:]+ \(74 byte, dopo [78] secondi\).*gli ha anche risposto .ricevuto. alle [\d:]+: l esito lo aveva.*NIENTE'

Titolo '6) senza gli eventi esatti di Windows (contatori)'
Chiudi2; Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $env:REG_ETW = '0'; $reg = AvviaRegistratore 'q'; Start-Sleep 25; $c = Cassa17 30; $null = @(Nuove 1)
Clic $c.B['POS17 perso']; Start-Sleep 12; $n = ApriNota
if ((Premi '^SBLOCCA TS RETAIL') -and (Premi 'SI, IL POS HA FINITO')) { $x = Aspetta 'ripartito senza chiuderlo' 60; Controlla 'contatori: sbloccata' ([bool]$x -and -not $c.P.HasExited); [void](Premi '^OK$') }
$x = Atteso 'contatori: gli avvisi non sono l esito' 60 'SEGNALATO' 'POS, ESITO NON ARRIVATO' 'l esito non era ancora arrivato.*solo un avviso'
Start-Sleep 5; Clic $c.B['POS17 non legge']; $x = Atteso 'contatori: esito arrivato' 90 'BLOCCO' 'TS RETAIL' 'ha risposto alle .*bloccato altri'
Start-Sleep 5; Clic $c.B['POS17 normale']; Start-Sleep 14; Controlla 'contatori: pagamento normale' (@(Nuove 4).Count -eq 0)

Titolo 'Errori del registratore'
Controlla 'registratore ancora acceso' (-not $reg.HasExited)
$e = @(Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue); Controlla 'nessun errore' ($e.Count -eq 0); $e | Select-Object -First 40 | Write-Host
$min = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { [string]$_.Resources -match 'registratore|Manutenzione' }); Controlla 'Defender non segnala niente' ($min.Count -eq 0) ($min | ForEach-Object { [string]$_.Resources })
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -notmatch 'debug:' } | Write-Host
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*C:\dito.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Bat 30 | Write-Host
Stop-Process -Id $fin.Id, $chr.Id -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
