# Prova di durata del registratore: un pagamento ogni 25 secondi per piu di un ora, qualche blocco. Memoria, processore e oggetti di Windows non devono crescere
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
    if ($x -and $x.Cartella) { Mostra $x.Cartella }
    $x
}
function Mostra($c, $righe = 60) { $f = "$blocchi\$c\RAPPORTO.txt"; if (Test-Path $f) { Get-Content $f -Encoding UTF8 | Select-Object -First $righe | ForEach-Object { Write-Host ('      | ' + $_) }; Write-Host ('      file: ' + ((Get-ChildItem "$blocchi\$c" | ForEach-Object { $_.Name + ' ' + [math]::Round($_.Length / 1KB) + 'KB' }) -join ', ')) } }

Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class T { [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
 [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
 [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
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
function Cassa($sec = 20) {
    $p = Start-Process $exe -ArgumentList $sec -PassThru; $null = $p.Handle
    for ($i = 0; $i -lt 40 -and $p.MainWindowHandle -eq [IntPtr]::Zero; $i++) { Start-Sleep 1; $p.Refresh() }
    Start-Sleep 1; [void][T]::SetForegroundWindow($p.MainWindowHandle)
    $w = [System.Windows.Automation.AutomationElement]::FromHandle($p.MainWindowHandle); $d = @{}
    foreach ($n in 'Paga normale', 'Paga e si blocca', 'POS muto', 'POS spento', 'Blocco interno', 'Ciclo', 'Stampa e si blocca', 'Paypod lento', 'Viva ma ferma', 'Errore POS', 'Articolo sconosciuto', 'Messaggio disegnato', 'Domanda nascosta', 'Va in errore', 'Esce con codice 3', 'Paga e stampa piano', 'Contanti', 'Cifra') { $e = Trova $w $n; if ($e) { $d[$n] = @(Centro $e) } else { Write-Host ('   !!! pulsante non trovato: ' + $n) } }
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
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
$env:REG_FWLOG = Join-Path $env:TEMP 'pfirewall_finto.log'; Set-Content $env:REG_FWLOG '#Version: 1.5' -Encoding ASCII
function AvviaRegistratore($n) { Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\Manutenzione\registratore.ps1' -WindowStyle Hidden -RedirectStandardError (Join-Path $env:TEMP "reg_err$n.txt") -RedirectStandardOutput (Join-Path $env:TEMP "reg_out$n.txt") -PassThru }
$reg = AvviaRegistratore ''
Start-Sleep 35
Get-Content "$blocchi\registro_*.txt" | Select-Object -Last 5 | Write-Host

Controlla 'vede ogni invio in rete con l ora esatta' ([bool](Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'ogni invio con l ora esatta' }))
function Conto($chi) { $f = "$blocchi\attese.csv"; if (Test-Path $f) { $x = @(Import-Csv $f -Delimiter ';' | Where-Object { $_.Chi -eq $chi }); if ($x.Count) { return ($x | Measure-Object Volte -Sum).Sum } }; 0 }
# pagamento normale: nessuna cartella, nemmeno per un attimo, nessun problema scritto, solo il conto delle attese
function Normale($nome, $pulsante, $chi, $quanti) {
    $c0 = Conto $chi; $q0 = @(Get-ChildItem $blocchi -Directory).Count; $max = $q0
    foreach ($n in 1..$quanti) {
        Clic $c.B[$pulsante]
        for ($i = 0; $i -lt 22; $i++) { Start-Sleep 1; $q = @(Get-ChildItem $blocchi -Directory).Count; if ($q -gt $max) { $max = $q } }
    }
    Controlla ($nome + ': contato') ((Conto $chi) -eq $c0 + $quanti) ('erano ' + $c0 + ', adesso ' + (Conto $chi))
    Controlla ($nome + ': nessuna cartella, nessun problema') ($max -eq $q0 -and @(Nuove 1).Count -eq 0)
}
$minuti = $(if ($env:DURATA_MIN) { [int]$env:DURATA_MIN } else { 80 })
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class Gui { [DllImport("user32.dll")] public static extern uint GetGuiResources(IntPtr h, uint f); }'
function Misura { $reg.Refresh(); [pscustomobject]@{ Min = [int]((Get-Date) - $t0).TotalMinutes; RamMB = [math]::Round($reg.WorkingSet64 / 1MB); PrivatiMB = [math]::Round($reg.PrivateMemorySize64 / 1MB); Handle = $reg.HandleCount; Thread = $reg.Threads.Count; Gdi = [Gui]::GetGuiResources($reg.Handle, 0); User = [Gui]::GetGuiResources($reg.Handle, 1); Cpu = [math]::Round($reg.TotalProcessorTime.TotalSeconds) } }
Titolo ('Durata: ' + $minuti + ' minuti')
$null = $reg.Handle; $t0 = Get-Date; $c = Cassa 12; $pagati = 0; $paypod = 0; $bloccati = 0; $vendite = 0; $mis = @(); $ult = -99
$caso = New-Object Random 7; Write-Host '   giornata finta: codici a barre, numeri con il dito, articoli sconosciuti, pagamenti con carta e Paypod, pause; ogni 25 vendite un blocco vero'
function Leggi { foreach ($k in 1..13) { $x = [byte](0x30 + $caso.Next(10)); [T]::keybd_event($x, 0, 0, [UIntPtr]::Zero); [T]::keybd_event($x, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 4 } }
function Tocco($p) { if ($caso.Next(2)) { [void][T]::Tocca($p[0], $p[1]) } else { Clic $p } }
$vuoto2 = @($c.B['Paga normale'][0], ($c.B['Paga normale'][1] - 60))
Clic $c.B['Cifra']   # il fuoco esce dalla casella: i codici a barre non si vedono scritti
while (((Get-Date) - $t0).TotalMinutes -lt $minuti -and -not $reg.HasExited) {
    $vendite++
    foreach ($i in 1..($caso.Next(2, 6))) { Leggi; Start-Sleep -Milliseconds $caso.Next(400, 3000) }
    if ($caso.Next(3) -eq 0) { foreach ($i in 1..($caso.Next(3, 14))) { Tocco $c.B['Cifra']; Start-Sleep -Milliseconds $caso.Next(250, 1600) } }
    if ($caso.Next(8) -eq 0) { Tocco $c.B['Articolo sconosciuto']; Start-Sleep $caso.Next(2, 8); Tasto 0x0D; Start-Sleep 1 }
    if ($caso.Next(3) -eq 0) { Tocco $c.B['Paypod lento']; $paypod++; Start-Sleep 15 }
    elseif ($caso.Next(4) -eq 0) { Tocco $c.B['Contanti']; Start-Sleep 12 }
    elseif ($caso.Next(4) -eq 0) { Tocco $c.B['Paga e stampa piano']; $pagati++; Start-Sleep 21 }
    else { Tocco $c.B['Paga normale']; $pagati++; Start-Sleep 3; if ($caso.Next(4) -eq 0) { foreach ($i in 1..5) { Tocco $vuoto2; Start-Sleep -Milliseconds 700 }; Start-Sleep 5 } else { Start-Sleep 8 } }
    if ($caso.Next(4) -eq 0) { Start-Sleep $caso.Next(5, 40) }
    if ($vendite % $(if ($minuti -lt 60) { 12 } else { 25 }) -eq 0) { Start-Sleep 3; Clic $c.B['Blocco interno']; $bloccati++; Start-Sleep 30 }
    $m = Misura; if ($m.Min - $ult -ge 5) { $ult = $m.Min; $mis += $m; Write-Host ('   min ' + $m.Min + ': memoria ' + $m.RamMB + ' MB (privata ' + $m.PrivatiMB + '), handle ' + $m.Handle + ', thread ' + $m.Thread + ', GDI ' + $m.Gdi + ', USER ' + $m.User + ', processore ' + [math]::Round($m.Cpu) + ' s, vendite ' + $vendite + ', problemi scritti ' + @(Righe).Count + ' (veri ' + $bloccati + ')') }
}
Start-Sleep 10
Controlla 'registratore ancora acceso' (-not $reg.HasExited)
$a = @($mis | Where-Object { $_.Min -ge 10 })[0]; $z = $mis[-1]
Controlla 'memoria privata non cresce' ($z.PrivatiMB -lt $a.PrivatiMB * 1.35 + 20) ([string]$a.PrivatiMB + ' -> ' + $z.PrivatiMB + ' MB')
Controlla 'handle non crescono' ($z.Handle -lt $a.Handle * 1.35 + 100) ([string]$a.Handle + ' -> ' + $z.Handle)
Controlla 'oggetti grafici non crescono' ($z.Gdi -lt $a.Gdi + 60 -and $z.User -lt $a.User + 60) ('GDI ' + $a.Gdi + ' -> ' + $z.Gdi + ', USER ' + $a.User + ' -> ' + $z.User)
Controlla 'thread non crescono' ($z.Thread -lt $a.Thread + 15) ([string]$a.Thread + ' -> ' + $z.Thread)
$pc = ($z.Cpu - $a.Cpu) / (($z.Min - $a.Min) * 60) * 100; Controlla 'usa poco processore' ($pc -lt 10) ([string][math]::Round($pc, 1) + '% di un processore')
$at = @(Import-Csv "$blocchi\attese.csv" -Delimiter ';' | Where-Object { $_.Chi -eq 'POS' }); $n = ($at | Measure-Object Volte -Sum).Sum
Controlla 'pagamenti normali contati tutti' ($n -ge [math]::Floor($pagati * 0.97) - 1 -and $n -le $pagati) ([string]$n + ' su ' + $pagati)
$np = Conto 'PAYPOD'; Controlla 'pagamenti con Paypod contati tutti' ($np -ge [math]::Floor($paypod * 0.97) - 1 -and $np -le $paypod) ([string]$np + ' su ' + $paypod)
$r = @(Righe); $r | ForEach-Object { Write-Host ('   > ' + $_.Quando + ' | ' + $_.Tipo + ' | ' + $_.Sec + ' s | ' + $_.Colpa + ' | ' + $_.Testo) }
Controlla 'blocchi veri salvati, niente altro' ($r.Count -eq $bloccati -and @($r | Where-Object { $_.Tipo -ne 'BLOCCO' -or $_.Colpa -ne 'TS RETAIL' }).Count -eq 0) ([string]$r.Count + ' su ' + $bloccati)
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'rete della cassa' } | Write-Host
$e = @(Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue); Controlla 'nessun errore' ($e.Count -eq 0); $e | Select-Object -First 20 | Write-Host
Stop-Process -Id $reg.Id, $fin.Id, $c.P.Id -Force -ErrorAction SilentlyContinue; & logman.exe stop 'Negozio rete cassa' -ets | Out-Null
New-Item -ItemType Directory -Force risultati | Out-Null; $mis | Export-Csv risultati\durata.csv -NoTypeInformation
Write-Host ''; Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
