# Test del registratore dei problemi della cassa: una cassa finta fa tutti i guai possibili, POS e stampante finti rispondono (o no)
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$env:REG_TEST = '1'
$script:no = 0
$vuoto = Join-Path $env:TEMP 'vuoto.txt'; Set-Content $vuoto ''
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($nome, $ok, $extra) { if (-not $ok) { $script:no++ }; Write-Host ('   ' + $(if ($ok) { 'OK ' } else { '!!! NO ' }) + $nome + $(if ($extra) { ' - ' + $extra } else { '' })) }
function Bat($a) { $o = Join-Path $env:TEMP ('bat_' + $a + '.txt'); $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $root + '\manutenzione_negozi.bat" ' + $a + '"') -RedirectStandardOutput $o -RedirectStandardInput $vuoto -PassThru -NoNewWindow; if (-not $p.WaitForExit(300000)) { Write-Host '   !!! bat non finito dopo 5 minuti'; $script:no++; Stop-Process -Id $p.Id -Force }; Get-Content $o | Where-Object { $_.Trim() } | ForEach-Object { $_ -replace [char]12, '' } }
$blocchi = 'C:\Manutenzione\blocchi'; $csv = "$blocchi\problemi.csv"
function Righe { if (Test-Path $csv) { @(Import-Csv $csv -Delimiter ';' -Encoding UTF8) } else { @() } }
$script:viste = 0
# aspetta nuove righe in problemi.csv
function Nuove($secondi) { $fine = (Get-Date).AddSeconds($secondi); while ((Get-Date) -lt $fine) { $r = @(Righe); if ($r.Count -gt $script:viste) { break }; Start-Sleep 1 }; Start-Sleep 2; $r = @(Righe); $n = @($r | Select-Object -Skip $script:viste); $script:viste = $r.Count; foreach ($x in $n) { Write-Host ('   > ' + $x.Quando + ' | ' + $x.Tipo + ' | ' + $x.Sec + ' s | ' + $x.Colpa + ' | ' + $x.Testo + ' | ' + $x.Cartella) }; $n }
function Atteso($nome, $secondi, $tipo, $colpa, $rx) {
    $n = @(Nuove $secondi)
    $x = @($n | Where-Object { $_.Tipo -eq $tipo -and $_.Colpa -eq $colpa -and $_.Testo -match $rx }) | Select-Object -First 1
    Controlla $nome ([bool]$x) $(if (-not $x) { 'aspettavo ' + $tipo + ' / ' + $colpa + ' / ' + $rx } else { '' })
    if ($x -and $x.Cartella) { Mostra $x.Cartella } elseif (-not $x) { foreach ($z in @($n | Select-Object -Last 2)) { if ($z.Cartella) { foreach ($q in @(Get-Content ("$blocchi\" + $z.Cartella + '\RAPPORTO.txt') -Encoding UTF8 -ErrorAction SilentlyContinue | Select-String '--- Dove era fermo|^Perche|^CAUSA|--- Il programma durante' -Context 0, 9)) { Write-Host ('      ? ' + ([string]$q -replace '\r?\n', "`r`n      ? ")) } } } }
    $x
}
function Mostra($c, $righe = 60) { $f = "$blocchi\$c\RAPPORTO.txt"; if (Test-Path $f) { Get-Content $f -Encoding UTF8 | Select-Object -First $righe | ForEach-Object { Write-Host ('      | ' + $_) }; Write-Host ('      file: ' + ((Get-ChildItem "$blocchi\$c" | ForEach-Object { $_.Name + ' ' + [math]::Round($_.Length / 1KB) + 'KB' }) -join ', ')) } }

Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class T { [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
 [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
 [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
 [StructLayout(LayoutKind.Sequential)] public struct PT { public int X; public int Y; }
 [StructLayout(LayoutKind.Sequential)] public struct RC { public int L; public int T; public int R; public int B; }
 [StructLayout(LayoutKind.Sequential)] public struct PI { public int type; public uint id; public uint frame; public int flags; public IntPtr dev; public IntPtr hwnd; public PT px; public PT him; public PT pxRaw; public PT himRaw; public uint time; public uint hist; public int data; public uint keys; public ulong perf; public int btn; }
 [StructLayout(LayoutKind.Sequential)] public struct PTI { public PI info; public int tflags; public int mask; public RC contact; public RC contactRaw; public uint orient; public uint press; }
 [DllImport("user32.dll", SetLastError=true)] public static extern bool InitializeTouchInjection(uint max, uint mode);
 [DllImport("user32.dll", SetLastError=true)] public static extern bool InjectTouchInput(uint n, ref PTI c);
 public static string Tocca(int x, int y) {
   var t = new PTI(); t.info.type = 2; t.info.id = 0; t.info.px.X = x; t.info.px.Y = y;
   t.mask = 7; t.orient = 90; t.press = 32000; t.contact.L = x - 2; t.contact.R = x + 2; t.contact.T = y - 2; t.contact.B = y + 2;
   t.info.flags = 0x00010000 | 0x2 | 0x4; bool a = InjectTouchInput(1, ref t); System.Threading.Thread.Sleep(80);
   t.info.flags = 0x00040000; bool b = InjectTouchInput(1, ref t); return a + "/" + b;
 } }
"@
[void][T]::InitializeTouchInjection(1, 1)
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function Giu($k) { [T]::keybd_event($k, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40 }
function Su($k) { [T]::keybd_event($k, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60 }
function Tasto($k) { Giu $k; Su $k }
function Clic($p) { [void][T]::SetCursorPos($p[0], $p[1]); Start-Sleep -Milliseconds 100; [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero) }
$tutto = [System.Windows.Automation.TreeScope]
function Trova($radice, $nome, $dove = 'Descendants') { $radice.FindFirst($tutto::$dove, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $nome))) }
function Centro($e) { $r = $e.Current.BoundingRectangle; @([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)) }
$exe = 'C:\TeamSystem\TSRetail\CassaFinta.exe'
function Cassa($sec = 20, $come = '') {
    $p = Start-Process $exe -ArgumentList (@([string]$sec) + @($come | Where-Object { $_ })) -PassThru; $null = $p.Handle; $h = [IntPtr]::Zero
    for ($i = 0; $i -lt 40 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep 1; $h = [T]::FindWindow([NullString]::Value, 'Cassa finta - vendita') }
    Start-Sleep 1; [void][T]::SetForegroundWindow($h)
    $w = [System.Windows.Automation.AutomationElement]::FromHandle($h); $d = @{}
    foreach ($n in 'Paga normale', 'Paga e si blocca', 'POS muto', 'POS spento', 'Blocco interno', 'Ciclo', 'Stampa e si blocca', 'Paypod lento', 'Viva ma ferma', 'Errore POS', 'Articolo sconosciuto', 'Messaggio disegnato', 'Domanda nascosta', 'Va in errore', 'Esce con codice 3', 'Paga e stampa piano', 'Contanti', 'Cifra', 'Ferma poi bloccata', 'Chiude piano', 'Chiusa da Windows', 'Database fermo', 'Password') { $e = Trova $w $n; if ($e) { $d[$n] = @(Centro $e) } else { Write-Host ('   !!! pulsante non trovato: ' + $n) } }
    if ($come) { $p.Refresh(); $e = Trova $w 'Display bloccato'; if ($e) { $d['Display bloccato'] = @(Centro $e) }; Write-Host ('   finestra principale per .NET: ' + $p.MainWindowHandle + ', quella vera: ' + $h) }
    Start-Sleep 5   # il registratore la vede
    [pscustomobject]@{ P = $p; B = $d }
}

Titolo 'Preparo: cassa finta, dispositivi finti, Defender acceso'
New-Item -ItemType Directory -Force 'C:\TeamSystem\TSRetail\log' | Out-Null
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /target:winexe "/out:$exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll "$root\test\cassa_finta.cs"
Controlla 'cassa finta compilata' (Test-Path $exe)
$fin = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$root\test\dispositivi_finti.ps1" -WindowStyle Hidden -PassThru
# l indirizzo in piu sulla scheda finta di Windows (loopback): sulla scheda vera toglierebbe l IP automatico e il PC resterebbe senza rete
$scheda = [string](Get-NetIPAddress -IPAddress 127.0.0.1).InterfaceAlias
function MettiIp {
    # solo fino al riavvio (ActiveStore): con il DHCP acceso sulla scheda quello permanente a volte da errore
    New-NetIPAddress -IPAddress 10.99.99.9 -PrefixLength 32 -InterfaceAlias $scheda -PolicyStore ActiveStore -ErrorAction SilentlyContinue | Out-Null
    if (-not (Get-NetIPAddress -IPAddress 10.99.99.9 -ErrorAction SilentlyContinue)) { & netsh.exe interface ipv4 add address "$scheda" 10.99.99.9 255.255.255.255 store=active | Out-Null }
    Start-Sleep 2; Controlla 'indirizzo di prova del Paypod' ([bool](Get-NetIPAddress -IPAddress 10.99.99.9 -ErrorAction SilentlyContinue))
}
MettiIp
New-Item -ItemType Directory -Force 'C:\Manutenzione' | Out-Null
Set-Content 'C:\Manutenzione\dispositivi.txt' @('POS carte|127.0.0.50|1024', 'POS muto|127.0.0.51|1024', 'POS spento|192.0.2.10|1024', 'Stampante fiscale|127.0.0.60|9100', 'Stampante 2|127.0.0.61|9100', 'Cassa automatica Paypod|10.99.99.9|', 'Paypod 2|127.0.0.70|8080', 'Paypod 3|127.0.0.71|8080', 'Stampante 3|127.0.0.62|9100', 'POS dietro al firewall|192.168.35.20|')
Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction SilentlyContinue; Update-MpSignature -ErrorAction SilentlyContinue
$mp = Get-MpComputerStatus -ErrorAction SilentlyContinue; Write-Host ('   Defender: tempo reale ' + $mp.RealTimeProtectionEnabled + ', definizioni ' + $mp.AntivirusSignatureLastUpdated)

Titolo 'Installa con il file di manutenzione (27)'
Bat 27 | Write-Host
$ta = Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue
Controlla 'attivita creata' ([bool]$ta) ([string]$ta.State + ', gruppo ' + $ta.Principal.GroupId + ', ' + $ta.Principal.RunLevel)
Controlla 'registro firewall dei bloccati acceso' (@(Get-NetFirewallProfile | Where-Object { $_.LogBlocked -eq 'True' }).Count -eq 3)
# nei runner l attivita "all accesso" puo non partire con l utente giusto: avvio io il registratore
# (e fermo l attivita: qui il registratore non e il suo, e ogni 10 minuti ne aprirebbe un altro, con la finestra nera davanti alla cassa per un attimo)
Disable-ScheduledTask -TaskName 'Registratore blocchi cassa' | Out-Null
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
$env:REG_FWLOG = Join-Path $env:TEMP 'pfirewall_finto.log'; Set-Content $env:REG_FWLOG '#Version: 1.5' -Encoding ASCII
$env:REG_DEBUG = '1'
$env:REG_AVVIO = '0'   # la cassa finta comincia subito a fare guai: qui un blocco appena aperta conta (l avvio lento lo provo a parte)
# email impostata (finta): invece di mandarla il registratore la scrive in un file
$env:REG_EMAIL = Join-Path $env:TEMP 'email_registratore.txt'; Remove-Item $env:REG_EMAIL -Force -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Security
Set-Content 'C:\Manutenzione\email.json' '{"Account":"prova@example.com","Avvisi":"avvisi@example.com","Negozio":"Negozio Prova"}' -Encoding UTF8
Set-Content 'C:\Manutenzione\email.dat' ([Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes('finta'), $null, 'LocalMachine'))) -Encoding ASCII
function AvviaRegistratore($n) { Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\Manutenzione\registratore.ps1' -WindowStyle Hidden -RedirectStandardError (Join-Path $env:TEMP "reg_err$n.txt") -RedirectStandardOutput (Join-Path $env:TEMP "reg_out$n.txt") -PassThru }
$reg = AvviaRegistratore ''
Start-Sleep 35
Get-Content "$blocchi\registro_*.txt" | Select-Object -Last 5 | Write-Host

Controlla 'vede ogni invio in rete con l ora esatta' ([bool](Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'ogni invio con l ora esatta' }))
function Conto($chi) { $f = "$blocchi\attese.csv"; if (Test-Path $f) { $x = @(Import-Csv $f -Delimiter ';' | Where-Object { $_.Chi -eq $chi }); if ($x.Count) { return ($x | Measure-Object Volte -Sum).Sum } }; 0 }
# pagamento normale: nessuna cartella, nemmeno per un attimo, nessun problema scritto, solo il conto delle attese
function Normale($nome, $pulsante, $chi, $quanti, $sec = 22) {
    $c0 = Conto $chi; $q0 = @(Get-ChildItem $blocchi -Directory).Count; $max = $q0
    foreach ($n in 1..$quanti) {
        Start-Sleep -Milliseconds (Get-Random -Minimum 0 -Maximum 4000)   # le vendite vere non sono mai regolari al secondo
        Clic $c.B[$pulsante]
        for ($i = 0; $i -lt $sec; $i++) { Start-Sleep 1; $q = @(Get-ChildItem $blocchi -Directory).Count; if ($q -gt $max) { $max = $q } }
    }
    Controlla ($nome + ': contato') ((Conto $chi) -eq $c0 + $quanti) ('erano ' + $c0 + ', adesso ' + (Conto $chi))
    Controlla ($nome + ': nessuna cartella, nessun problema') ($max -eq $q0 -and @(Nuove 1).Count -eq 0)
}
Titolo 'A) pagamento normale: fermo 8 s mentre il cliente paga, stampa e riparte'
$c = Cassa
foreach ($k in 0x31, 0x32, 0x33) { Tasto $k }
Normale 'pagamento normale' 'Paga normale' 'POS' 6
Titolo 'A1) numeri scritti con il dito per 25 secondi, codici a barre letti dopo una pausa: sullo schermo cambia pochissimo, ma non e bloccata'
foreach ($i in 1..15) { Clic $c.B['Cifra']; Start-Sleep -Milliseconds 1550 }
foreach ($g in 1..3) { Start-Sleep 18; foreach ($k in 1..13) { [T]::keybd_event([byte](0x30 + $k % 10), 0, 0, [UIntPtr]::Zero); [T]::keybd_event([byte](0x30 + $k % 10), 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 5 } }
Start-Sleep 8; Controlla 'niente da salvare' (@(Nuove 3).Count -eq 0)
Titolo 'A2) Paypod interrogato di continuo per 12 s mentre il cliente mette i soldi'
Normale 'pagamento con Paypod' 'Paypod lento' 'PAYPOD' 1
Titolo 'A3) lo scontrino ci mette 9 secondi a uscire, dopo il POS e con i contanti: non e un blocco'
Normale 'carta e poi 9 secondi di stampa' 'Paga e stampa piano' 'POS' 2 32
Normale 'contanti, 9 secondi di stampa' 'Contanti' 'STAMPANTE' 2
Get-Content "$blocchi\attese.csv" | Write-Host

Titolo 'B) il POS risponde ma TS Retail resta bloccato altri 20 s'
Set-Content 'C:\TeamSystem\TSRetail\log\pos.log' @('11:32:01 invio importo 12,50', 'connessione Server=X;Password=segreto123;', 'carta 4532015112830366 autorizzata')
Clic $c.B['Paga e si blocca']; Start-Sleep 14; Clic $c.B['Paga e si blocca']
$x = Atteso 'colpa a TS Retail dopo la risposta del POS' 60 'BLOCCO' 'TS RETAIL' '.POS carte. ha risposto alle .* NIENTE alla stampante'
if ($x) {
    $d = "$blocchi\" + $x.Cartella
    Controlla 'foto dello schermo' (Test-Path "$d\schermo.jpg")
    Controlla 'copia della memoria' (@(Get-ChildItem $d -Filter '*.dmp').Count -eq 1)
    $l = [string](Get-Content "$d\log_programma.txt" -Raw -ErrorAction SilentlyContinue)
    Controlla 'registro di TS Retail copiato, senza password e numero di carta' ($l -match 'invio importo' -and $l -notmatch 'segreto123' -and $l -notmatch '4532015112830366')
    $r = [string](Get-Content "$d\RAPPORTO.txt" -Raw -Encoding UTF8)
    Controlla 'dice cosa fare' ($r -match 'Cosa fare: manda a TeamSystem')
    Controlla 'dice il nome del pulsante toccato prima del blocco' ($r -match 'Ultima cosa fatta alla cassa: .*Paga e si blocca.*cerchio rosso')
    Controlla 'cronologia: tocco, importo al POS, esito del POS' ($r -match 'clic sinistro.*Paga e si blocca' -and $r -match 'CassaFinta --> POS carte .*: 62 byte|TS Retail --> POS carte .*: 62 byte' -and $r -match 'POS carte .* --> TS Retail: 152 byte')
}
# il secondo clic di prima e finito sulla finestra "Non risponde": un clic a vuoto rimette a posto il mouse
Clic @($c.B['Paga normale'][0], ($c.B['Paga normale'][1] - 60)); Start-Sleep 1
Titolo 'B2) il POS risponde, TS Retail parla con la stampante e poi si blocca'
Clic $c.B['Stampa e si blocca']
$x = Atteso 'colpa a TS Retail, ma la stampante ha ricevuto' 70 'BLOCCO' 'TS RETAIL' 'Dopo ha parlato con la stampante alle'

Titolo 'C) il POS non manda mai l esito'
Clic $c.B['POS muto']
$x = Atteso 'colpa al POS' 70 'BLOCCO' 'POS' 'il collegamento si e chiuso e il POS non ha mandato l esito'

Titolo 'D) POS spento: TS Retail prova a collegarsi'
Clic $c.B['POS spento']
$x = Atteso 'colpa alla rete / POS' 60 'BLOCCO' 'RETE / POS' 'non riesce a collegarsi a .POS spento.'

Titolo 'E) blocco dentro il programma, senza aspettare nessuno'
Clic $c.B['Blocco interno']
$x = Atteso 'colpa a TS Retail (fermo da solo)' 60 'BLOCCO' 'TS RETAIL' 'era fermo da solo'

Titolo 'F) il programma gira a vuoto'
Clic $c.B['Ciclo']
$x = Atteso 'colpa a TS Retail (ciclo)' 60 'BLOCCO' 'TS RETAIL' 'stava lavorando da solo'

Titolo 'G) firewall che blocca il POS'
foreach ($n in 1..3) { Add-Content $env:REG_FWLOG ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' DROP TCP 192.168.35.20 192.168.35.10 5012' + $n + ' 1470 52 S 0 0 0 - - - RECEIVE') }
Clic $c.B['Blocco interno']
$x = Atteso 'colpa al firewall' 60 'BLOCCO' 'FIREWALL' 'POS dietro al firewall'

Titolo 'H) messaggi: errore vero, errore disegnato (si legge dalla foto), articolo sconosciuto (normale, da non salvare)'
Clic $c.B['Errore POS']; Start-Sleep 4; Tasto 0x0D
$x = Atteso 'messaggio di errore salvato' 25 'ERRORE' 'POS' 'Errore di comunicazione con il POS'
Clic $c.B['Articolo sconosciuto']; Start-Sleep 6; Tasto 0x0D
Controlla 'articolo sconosciuto non salvato' (@(Nuove 8).Count -eq 0)
Start-Sleep 12
Clic $c.B['Messaggio disegnato']; Start-Sleep 8
$x = Atteso 'messaggio disegnato letto dalla foto' 25 'ERRORE' 'STAMPANTE' '(?i)coperchio'
Giu 0x12; Tasto 0x73; Su 0x12; Start-Sleep 2
$c.P.Refresh(); if ($c.P.HasExited) { $c = Cassa }

Titolo 'I) bloccata ma viva (Windows non dice Non risponde), con il TOUCH'
foreach ($i in 1..4) { Clic $c.B['Cifra']; Start-Sleep 4 }   # prima lavorano: il registratore vede che lo schermo cambia quando toccano
$n = Trova ([System.Windows.Automation.AutomationElement]::RootElement) 'Segnala blocco cassa' 'Children'
Write-Host ('   tocco: ' + [T]::Tocca($c.B['Viva ma ferma'][0], $c.B['Viva ma ferma'][1]))
foreach ($i in 1..7) { Start-Sleep 4; [void][T]::Tocca($c.B['Viva ma ferma'][0], $c.B['Viva ma ferma'][1]) }
$x = Atteso 'finestra che non cambia' 60 'BLOCCO' 'TS RETAIL' 'la finestra non cambiava piu'
if (-not $x) { Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'la finestra cambia' } | Select-Object -Last 12 | Write-Host }

Titolo 'I2) prima viva ma ferma, poi Non risponde: conta solo il blocco vero, il resto e una nota'
Clic @($c.B['Paga normale'][0], ($c.B['Paga normale'][1] - 60)); Start-Sleep 6
[void][T]::Tocca($c.B['Ferma poi bloccata'][0], $c.B['Ferma poi bloccata'][1])
foreach ($i in 1..8) { Start-Sleep 4; [void][T]::Tocca($c.B['Ferma poi bloccata'][0], $c.B['Ferma poi bloccata'][1]) }
$x = Atteso 'blocco vero dopo la finestra ferma' 60 'BLOCCO' 'TS RETAIL' 'era fermo da solo'
if ($x) { Controlla 'durata del solo blocco vero' ([int]$x.Sec -ge 11 -and [int]$x.Sec -le 17) ($x.Sec + ' s'); Controlla 'dice che prima non cambiava' ([string](Get-Content ("$blocchi\" + $x.Cartella + '\RAPPORTO.txt') -Raw -Encoding UTF8) -match 'Prima: +gia dalle \d\d:\d\d:\d\d toccavano') }
Start-Sleep 3; Controlla 'niente altro' (@(Nuove 1).Count -eq 0)

Titolo 'L) domanda aperta che nessuno vede: non e un blocco'
# (la finestra nera del servizio di GitHub sta dietro alla cassa e scrive di continuo: la tolgo, se no sembra che la cassa cambi)
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class Giu { [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c); }' -ErrorAction SilentlyContinue
Get-Process | Where-Object { $_.MainWindowTitle -match 'hosted-compute-agent' } | ForEach-Object { [void][Giu]::ShowWindow($_.MainWindowHandle, 6) }; Start-Sleep 1; [void][T]::SetForegroundWindow([T]::FindWindow([NullString]::Value, 'Cassa finta - vendita')); Start-Sleep 1
Clic $c.B['Domanda nascosta']; Start-Sleep 2
foreach ($i in 1..8) { Start-Sleep 3; Clic $c.B['Ciclo'] }
Start-Sleep 12
$dom = Trova ([System.Windows.Automation.AutomationElement]::RootElement) 'Conferma chiusura cassa'
if ($dom) { $si = Trova $dom 'Si'; Clic (Centro $si) } else { Write-Host '   !!! finestra della domanda non trovata' }
$x = Atteso 'messaggio aperto' 40 'MESSAGGIO' 'MESSAGGIO APERTO' 'Vuoi chiudere la cassa'
if (-not $x) { Get-Content "$blocchi\registro_*.txt" | Select-Object -Last 45 | Write-Host }

Titolo 'M) pulsante rosso "!" toccato, con la nota a tocchi'
$pul = Trova ([System.Windows.Automation.AutomationElement]::RootElement) 'Segnala blocco cassa' 'Children'
Controlla 'pulsante "!" sullo schermo' ([bool]$pul)
if ($pul) {
    $p = Centro $pul; Write-Host ('   tocco sul pulsante: ' + [T]::Tocca($p[0], $p[1]))
    $nota = $null; for ($i = 0; $i -lt 40 -and -not $nota; $i++) { Start-Sleep 1; $nota = Trova ([System.Windows.Automation.AutomationElement]::RootElement) 'Cassa bloccata: cosa e successo?' 'Children' }
    Controlla 'finestra della nota aperta' ([bool]$nota)
    if ($nota) { foreach ($n in 'Pagamento con bancomat: POS ok, scontrino NON stampato', 'SALVA') { $q = Centro (Trova $nota $n); Write-Host ('   tocco "' + $n + '": ' + [T]::Tocca($q[0], $q[1])); Start-Sleep 1 } }
    $x = Atteso 'segnalazione salvata' 60 'SEGNALATO' 'DA VEDERE' '.'
    if ($x) { Controlla 'la nota e nel rapporto' ([string](Get-Content ("$blocchi\" + $x.Cartella + '\RAPPORTO.txt') -Raw -Encoding UTF8) -match 'Chi era alla cassa dice:.*scontrino NON stampato') }
}

Titolo 'N) chiusa con Task Manager (codice di uscita 0 o 1: Windows non lo segna come errore)'
Start-Process taskmgr.exe; Start-Sleep 14
Controlla 'Task Manager aperto' ([bool](Get-Process Taskmgr -ErrorAction SilentlyContinue))
& taskkill.exe /F /PID $c.P.Id | Write-Host
$x = Atteso 'chiusura da Task Manager salvata' 90 'BLOCCO CHIUSO A MANO' 'TS RETAIL' '.'
Get-Process Taskmgr -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 22

$em = [string](Get-Content $env:REG_EMAIL -Raw -Encoding UTF8 -ErrorAction SilentlyContinue)
Controlla 'email subito quando la chiudono, con il rapporto dentro' ($em -match 'Oggetto: \[BLOCCO CASSA\] Negozio Prova .*blocco chiuso a mano .*causa probabile: TS RETAIL' -and $em -match 'CAUSA PROBABILE: TS RETAIL')
Controlla 'email subito quando segnalano, con la nota' ($em -match 'Oggetto: \[BLOCCO CASSA\] Negozio Prova .*segnalato' -and $em -match 'Chi era alla cassa dice')
Controlla 'niente email per un blocco di 20 secondi' ($em -notmatch 'Oggetto: .* - blocco 2\d s')
Remove-Item 'C:\Manutenzione\email.json', 'C:\Manutenzione\email.dat' -Force   # da qui niente email (i prossimi passi del file proverebbero a mandarla davvero)
Titolo 'O) il programma va in errore da solo'
$c = Cassa
Clic $c.B['Va in errore']
$x = Atteso 'errore grave con il nome dell eccezione' 90 'ERRORE GRAVE' 'TS RETAIL' 'InvalidOperationException'

Titolo 'P) chiusure normali: niente da salvare'
$c = Cassa; Clic $c.B['Esce con codice 3']; Start-Sleep 8
$c = Cassa; $c.P.CloseMainWindow() | Out-Null; Start-Sleep 8
$c = Cassa; Clic $c.B['Chiude piano']; Start-Sleep 18
Controlla 'niente salvato (anche se per chiudersi ci mette 9 secondi)' (@(Nuove 5).Count -eq 0) ('uscita ' + $c.P.HasExited)
Titolo 'P2) chiusa dalla finestra di Windows "il programma non risponde"'
$c = Cassa; Start-Sleep 40; Clic $c.B['Chiusa da Windows']   # aperta da un po: il registratore sa gia che lo stato di Paypod e stampante viene chiesto di continuo
$x = Atteso 'chiusa dalla finestra di Windows' 60 'BLOCCO CHIUSO A MANO' 'TS RETAIL' '.'
if ($x) { Controlla 'lo dice nel rapporto' ([string](Get-Content ("$blocchi\" + $x.Cartella + '\RAPPORTO.txt') -Raw -Encoding UTF8) -match 'Come finisce: chiuso dalla finestra di Windows') }

Titolo 'T) finestra vera posseduta da una invisibile (come i programmi Delphi), display del cliente in un altro thread'
$c = Cassa 20 'delphi'
foreach ($i in 1..15) { Clic $c.B['Cifra']; Start-Sleep -Milliseconds 1550 }
Start-Sleep 5; Controlla 'numeri scritti con il dito: niente da salvare' (@(Nuove 3).Count -eq 0)
Clic $c.B['Blocco interno']
$x = Atteso 'blocco della finestra vera' 60 'BLOCCO' 'TS RETAIL' 'era fermo da solo'; if ($x) { Controlla 'durata giusta' ([int]$x.Sec -ge 18 -and [int]$x.Sec -le 23) ($x.Sec + ' s') }
Start-Sleep 28; foreach ($i in 1..4) { Clic $c.B['Cifra']; Start-Sleep 4 }   # (mezzo minuto senza tocchi: il registratore impara l orologio di questa finestra, aperta da poco)
[void][T]::Tocca($c.B['Viva ma ferma'][0], $c.B['Viva ma ferma'][1]); foreach ($i in 1..7) { Start-Sleep 4; [void][T]::Tocca($c.B['Viva ma ferma'][0], $c.B['Viva ma ferma'][1]) }
$x = Atteso 'finestra vera che non cambia' 60 'BLOCCO' 'TS RETAIL' 'la finestra non cambiava piu'
Start-Sleep 5; Clic $c.B['Display bloccato']
$x = Atteso 'display del cliente bloccato' 60 'BLOCCO' 'TS RETAIL' '.'; if ($x) { Mostra $x.Cartella 40 }
[void][T]::PostMessage([T]::FindWindow([NullString]::Value, 'Cassa finta - vendita'), 0x10, [IntPtr]::Zero, [IntPtr]::Zero); Start-Sleep 8; $c.P.Refresh(); Controlla 'chiusa normalmente: niente da salvare' ($c.P.HasExited -and @(Nuove 3).Count -eq 0) ('uscita ' + $c.P.HasExited)
if (-not $c.P.HasExited) { $c.P.Kill(); Start-Sleep 25; $script:viste = @(Righe).Count }

Titolo 'Q) un apparecchio sparisce dalla rete per un po'
$c = Cassa
Remove-NetIPAddress -IPAddress 10.99.99.9 -Confirm:$false; Start-Sleep 40
MettiIp
$x = Atteso 'rete: Paypod sparito e tornato' 60 'RETE' 'Cassa automatica Paypod' 'non ha risposto in rete per'

Titolo 'R) senza gli eventi di Windows (contatori), poi come utente non amministratore (solo collegamenti)'
foreach ($m in '0', 'tabella') {
    Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $env:REG_ETW = $m; $reg = AvviaRegistratore $m; Start-Sleep 30
    [void][T]::SetForegroundWindow([T]::FindWindow([NullString]::Value, 'Cassa finta - vendita'))
    Normale ('pagamento normale, rete "' + $m + '"') 'Paga normale' 'POS' 1
    Clic $c.B['Paga e si blocca']
    $x = Atteso ('colpa a TS Retail, rete "' + $m + '"') 80 'BLOCCO' 'TS RETAIL' 'POS carte. ha (risposto|chiuso il collegamento) alle'
}
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'rete della cassa' } | Write-Host
Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $env:REG_ETW = ''; $env:REG_AVVIO = ''; $reg = AvviaRegistratore '3'; Start-Sleep 40

Titolo 'S) il programma si apre piano (finestra ferma 12 secondi mentre carica): non e un problema'
$a0 = Conto 'AVVIO'; $q0 = @(Get-ChildItem $blocchi -Directory).Count
$pl = Start-Process $exe -ArgumentList '20', 'lenta' -PassThru; Start-Sleep 28
Controlla 'avvio lento: solo contato' ((Conto 'AVVIO') -eq $a0 + 1 -and @(Nuove 1).Count -eq 0 -and @(Get-ChildItem $blocchi -Directory).Count -eq $q0) ('contati ' + ((Conto 'AVVIO') - $a0))
$pl.CloseMainWindow() | Out-Null; Start-Sleep 5; [void][T]::SetForegroundWindow($c.P.MainWindowHandle)

Titolo 'Quanto pesa il registratore (cassa aperta, nessun problema)'
$reg.Refresh(); $t1 = $reg.TotalProcessorTime.TotalSeconds; Start-Sleep 60; $reg.Refresh(); $t2 = $reg.TotalProcessorTime.TotalSeconds
$cpu = [math]::Round(($t2 - $t1) / 60 * 100, 1)
Controlla 'usa poco processore' ($cpu -lt 12) ([string]$cpu + '% di un processore, memoria ' + [math]::Round($reg.WorkingSet64 / 1MB) + ' MB')
$c.P.CloseMainWindow() | Out-Null; Start-Sleep 5

Titolo 'Errori del registratore, Defender'
Controlla 'registratore ancora acceso' (-not $reg.HasExited)
$e = @(Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue); Controlla 'nessun errore' ($e.Count -eq 0); $e | Select-Object -First 40 | Write-Host
$min = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { [string]$_.Resources -match 'registratore|Manutenzione' }); Controlla 'Defender non segnala il registratore' ($min.Count -eq 0) ($min | ForEach-Object { [string]$_.Resources })
$sc = Start-Process "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -ArgumentList '-Scan', '-ScanType', '3', '-File', 'C:\Manutenzione\registratore.ps1', '-DisableRemediation' -Wait -PassThru -WindowStyle Hidden; Controlla 'controllo di Defender sul file del registratore' ($sc.ExitCode -eq 0) ('codice ' + $sc.ExitCode)
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -notmatch 'debug:' } | Write-Host
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'debug:' } | Select-Object -Last 1 | Write-Host

Titolo 'Elenco dei problemi (31)'
Bat 31 | Write-Host
Titolo 'File per l assistenza (29)'
Bat 29 | Write-Host
$z = Get-ChildItem ([Environment]::GetFolderPath('Desktop')) -Filter 'Blocchi_cassa_*.zip' | Select-Object -First 1
Controlla 'zip sul desktop, abbastanza piccolo per una email' ([bool]$z -and $z.Length -lt 20MB) ($z.Name + ' ' + [math]::Round($z.Length / 1MB, 1) + ' MB')
$zm = Get-ChildItem ([Environment]::GetFolderPath('Desktop')) -Filter 'Memoria_cassa_*.zip' | Select-Object -First 1
Controlla 'copie della memoria in un file a parte' ([bool]$zm) ($zm.Name + ' ' + [math]::Round($zm.Length / 1MB) + ' MB')
if ($z) { Add-Type -AssemblyName System.IO.Compression.FileSystem; $za = [IO.Compression.ZipFile]::OpenRead($z.FullName); $en = @($za.Entries | Where-Object { $_.Name -eq '0_LEGGIMI.txt' })[0]; Controlla 'prima pagina nello zip' ([bool]$en); if ($en) { $sr = New-Object IO.StreamReader($en.Open()); $sr.ReadToEnd() -split "`n" | Select-Object -First 14 | Write-Host; $sr.Close() }; $za.Dispose() }
Titolo 'Verifica (22)'
$v = Bat 22; $v | Write-Host
Controlla 'verifica: problemi della cassa e firewall' ([bool]($v -match 'Problemi della cassa') -and [bool]($v -match 'Firewall'))
Titolo 'Togli (30)'
Bat 30 | Write-Host
Controlla 'eventi di rete di Windows spenti' (-not (& logman.exe query -ets | Select-String 'Negozio rete cassa'))
Controlla 'tolto' (-not (Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue) -and @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' }).Count -eq 0)
New-Item -ItemType Directory -Force risultati | Out-Null
Copy-Item $blocchi -Destination risultati -Recurse -Force; Get-ChildItem risultati -Recurse -Filter '*.dmp' | Remove-Item -Force; Get-ChildItem risultati -Recurse -Filter 'procdump*' | Remove-Item -Force
Stop-Process -Id $fin.Id -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
