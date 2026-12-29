# Cassa secondaria (senza SQL) usata a mano da una persona: FAI TUTTO dal menu, dispositivi, firewall con "Annulla", tastierino a tocchi, notte, ripristino
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path; $M = 'C:\Manutenzione'; $script:no = 0
$logf = "$M\log_$env:COMPUTERNAME.txt"
$vuoto = Join-Path $env:TEMP 'vuoto.txt'; Set-Content $vuoto ''
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($nome, $ok, $extra) { if (-not $ok) { $script:no++ }; Write-Host ('   ' + $(if ($ok) { 'OK ' } else { '!!! NO ' }) + $nome + $(if ($extra) { ' - ' + $extra } else { '' })) }
function Bat($a, $sec = 900) { $o = Join-Path $env:TEMP ('bat_' + $a + '.txt'); $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $root + '\manutenzione_negozi.bat" ' + $a + '"') -RedirectStandardOutput $o -RedirectStandardInput $vuoto -PassThru -NoNewWindow; if (-not $p.WaitForExit($sec * 1000)) { Write-Host '   !!! bat non finito'; $script:no++; Stop-Process -Id $p.Id -Force }; Get-Content $o | Where-Object { $_.Trim() } | ForEach-Object { $_ -replace [char]12, '' } }
# apre il menu in una finestra vera e lo usa con i tasti
function AMano($nome, $passi, $minuti) {
    $f = Join-Path $env:TEMP ('passi_' + $nome + '.json'); $u = Join-Path $env:TEMP ('uscita_' + $nome + '.txt'); Remove-Item $u -Force -ErrorAction SilentlyContinue
    ConvertTo-Json -InputObject $passi -Compress | Set-Content $f -Encoding UTF8
    $env:NEGOZIO_FINESTRA = '1'
    $p = Start-Process conhost.exe -ArgumentList 'cmd.exe', '/c', ('call "' + $root + '\manutenzione_negozi.bat"') -PassThru; Start-Sleep 3
    $cmd = Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" | Where-Object { $_.ParentProcessId -eq $p.Id } | Select-Object -First 1
    Remove-Item Env:\NEGOZIO_FINESTRA
    $h = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$root\test\console.ps1", $cmd.ProcessId, $f, $u, $minuti -WindowStyle Hidden -PassThru; $null = $h.Handle
    # quello che succede lo scrivo subito nel log
    $n = 0; do { Start-Sleep 5; $v = @(Get-Content $u -Encoding UTF8 -ErrorAction SilentlyContinue); $v | Select-Object -Skip $n | ForEach-Object { Write-Host ('   | ' + $_) }; $n = $v.Count } while (-not $h.HasExited)
    Start-Sleep 5; $chiuso = -not (Get-Process -Id $cmd.ProcessId -ErrorAction SilentlyContinue)
    Controlla ($nome + ': tutti i passi fatti e menu chiuso') ($h.ExitCode -eq 0 -and $chiuso) ('codice ' + $h.ExitCode)
    if (-not $chiuso) { Stop-Process -Id $cmd.ProcessId, $p.Id -Force -ErrorAction SilentlyContinue }
}

Titolo 'Preparo: finto TS Retail, regola del firewall che lo blocca (qualcuno ha toccato Annulla), niente posta vera'
New-Item -ItemType Directory -Force 'C:\TeamSystem\TSRetail' | Out-Null
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /target:winexe '/out:C:\TeamSystem\TSRetail\CassaFinta.exe' /r:System.Windows.Forms.dll /r:System.Drawing.dll "$root\test\cassa_finta.cs"
New-NetFirewallRule -Name 'annulla1' -DisplayName 'cassafinta.exe' -Direction Inbound -Program 'C:\TeamSystem\TSRetail\CassaFinta.exe' -Protocol TCP -Action Block -Profile Any | Out-Null
New-NetFirewallRule -Name 'annulla2' -DisplayName 'altro programma' -Direction Inbound -Program 'C:\Giochi\gioco.exe' -Protocol TCP -Action Block -Profile Any | Out-Null
Add-Content "$env:windir\System32\drivers\etc\hosts" "`r`n127.0.0.1 smtp.gmail.com"; & ipconfig /flushdns | Out-Null
$sql = Test-Path 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL'; Controlla 'su questo PC non c e SQL' (-not $sql)

Titolo 'FAI TUTTO a mano su una cassa secondaria'
$t0 = Get-Date
AMano 'fai_tutto' @(
    @('Scegli un numero', '1{ENTER}'), @('Programma di cassa chiuso', 'S'),
    @('Nome del negozio', 'Prova{ENTER}'), @('Password per le app', 'abcdabcdabcdabcd{ENTER}'),
    @('Link \(INVIO', '{ENTER}'),
    @('Scelta', 'A{ENTER}'), @('Che cosa e', '1{ENTER}'), @('Indirizzo IP', '127.0.0.50{ENTER}'),
    @('Scelta', 'A{ENTER}'), @('Che cosa e', '2{ENTER}'), @('Indirizzo IP', '127.0.0.60{ENTER}'),
    @('Scelta', 'A{ENTER}'), @('Che cosa e', '1{ENTER}'), @('Indirizzo IP', '127.0.0.50{ENTER}'),
    @('Scelta', '{ENTER}'),
    @('INVIO per finire', '{ENTER}'), @('Riavviare il PC adesso', 'N'), @('(?i)premere un tasto|press any key', '{ENTER}'), @('Scegli un numero', '0{ENTER}')) 110
Write-Host ('   durata: ' + [math]::Round(((Get-Date) - $t0).TotalMinutes) + ' minuti')
$log = [string](Get-Content $logf -Raw -ErrorAction SilentlyContinue)
Controlla 'niente domanda su SQL, con la spiegazione' ($log -match 'SQL Server non e. su questo PC' -and $log -notmatch 'Aggiornare anche SQL Server')
Controlla 'manutenzione SQL: spiega che non serve' ($log -match 'Qui non serve: il database e. sul PC principale')
$disp = @(Get-Content "$M\dispositivi.txt" -ErrorAction SilentlyContinue); $disp | ForEach-Object { Write-Host ('   ' + $_) }
Controlla 'POS e stampante in elenco, il doppione no' ($disp.Count -eq 2 -and $disp[0] -like 'POS carte|127.0.0.50*' -and $disp[1] -like 'Stampante fiscale|127.0.0.60*')
Controlla 'FAI TUTTO completato' ($log -match 'FAI TUTTO completato')

Titolo 'Firewall: regola per i dispositivi, tolta quella che bloccava la cassa'
$d = Get-NetFirewallRule -DisplayName 'Negozio - Dispositivi' -ErrorAction SilentlyContinue
Controlla 'regola per POS e stampante' ([bool]$d -and @(($d | Get-NetFirewallAddressFilter).RemoteAddress).Count -eq 2) ((@(($d | Get-NetFirewallAddressFilter).RemoteAddress)) -join ', ')
Controlla 'la cassa non e piu bloccata' ([string](Get-NetFirewallRule -Name 'annulla1').Enabled -eq 'False')
Controlla 'le regole degli altri programmi non le tocca' ([string](Get-NetFirewallRule -Name 'annulla2').Enabled -eq 'True')
$ru = Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue; Controlla 'registratore installato' ([bool]$ru)

Titolo 'PC principale: riconosciuto e controllato'
Set-Content "$M\principale.txt" 'PRINCIPALE-FINTO|192.0.2.77|1433' -Encoding ASCII
$v = Bat 22; $v | Write-Host
Controlla 'verifica: il principale non risponde' ([bool]($v -match '\[NO\] PC principale \(database\).*NON risponde'))
Controlla 'verifica: dice che manca il Paypod' ([bool]($v -match 'non in elenco: Paypod'))
$l = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 14330); $l.Start()
Set-Content "$M\principale.txt" '127.0.0.1|127.0.0.1|14330' -Encoding ASCII
$v = Bat 22; Controlla 'verifica: il principale risponde' ([bool]($v -match '\[OK\] PC principale \(database\)')); $l.Stop()
$env:AVVIO_ATTESA = '1'; Set-Content "$M\principale.txt" 'PRINCIPALE-FINTO|192.0.2.77|1433' -Encoding ASCII
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\avvio.ps1"; $u = Get-Content "$M\ultimo_controllo_dispositivi.txt"; $u | ForEach-Object { Write-Host ('   ' + $_) }
Controlla 'controllo del mattino: anche il principale' ([bool]($u -match 'PC principale PRINCIPALE-FINTO \(192.0.2.77\): NON RISPONDE'))

Titolo 'Notte: la regola che blocca torna, il controllo la toglie'
Enable-NetFirewallRule -Name 'annulla1'
$v = Bat 22; Controlla 'verifica la segnala' ([bool]($v -match '\[NO\] Firewall.*CassaFinta'))
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\controllo_giornaliero.ps1" | Out-Null
Controlla 'il controllo della notte la toglie' ([string](Get-NetFirewallRule -Name 'annulla1').Enabled -eq 'False')
Get-Content $logf | Select-Object -Last 12 | ForEach-Object { Write-Host ('   log ' + $_) }

Titolo 'Tastierino a tocchi: apro il menu con il dito (4, OK, 5, OK, OK, 0, OK)'
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class T { [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
 [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e); }
"@
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing, System.Windows.Forms
$env:TASTIERINO = '1'; $env:NEGOZIO_FINESTRA = '1'
$p = Start-Process conhost.exe -ArgumentList 'cmd.exe', '/c', ('call "' + $root + '\manutenzione_negozi.bat"') -PassThru
$radice = [System.Windows.Automation.AutomationElement]::RootElement; $ta = $null
function Cerca($r, $n, $dove) { $r.FindFirst([System.Windows.Automation.TreeScope]::$dove, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $n))) }
for ($i = 0; $i -lt 60 -and -not $ta; $i++) { Start-Sleep 1; $ta = Cerca $radice 'Tastierino' 'Children' }
Controlla 'tastierino sullo schermo' ([bool]$ta)
function Tocca($n) { $e = Cerca $ta ('tasto ' + $n) 'Descendants'; $r = $e.Current.BoundingRectangle; [void][T]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 100; [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 500 }
if ($ta) {
    New-Item -ItemType Directory -Force risultati | Out-Null
    $b = New-Object System.Drawing.Bitmap ([System.Windows.Forms.SystemInformation]::VirtualScreen.Width), ([System.Windows.Forms.SystemInformation]::VirtualScreen.Height); $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0, 0, 0, 0, $b.Size); $b.Save("$root\risultati\tastierino.png"); $g.Dispose(); $b.Dispose()
    Tocca '4'; Tocca 'OK'; Start-Sleep 3; Tocca '5'; Tocca 'OK'; Start-Sleep 12
    $log = [string](Get-Content $logf -Raw); Controlla 'il tocco apre l elenco dei problemi' ($log -match 'Problemi della cassa registrati negli ultimi 30 giorni')
    Tocca 'OK'; Start-Sleep 3; Tocca '0'; Tocca 'OK'; Start-Sleep 6
    Controlla 'menu chiuso con il tocco' ($p.HasExited)
    Start-Sleep 3; Controlla 'tastierino chiuso insieme al menu' (@(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*tastierino.ps1*' }).Count -eq 0)
}
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Remove-Item Env:\TASTIERINO, Env:\NEGOZIO_FINESTRA

Titolo 'Ripristino (16): tutto come prima'
Bat 16 1800 | Select-Object -Last 25 | Write-Host
Controlla 'regola originale rimessa' ([string](Get-NetFirewallRule -Name 'annulla1' -ErrorAction SilentlyContinue).Enabled -eq 'True')
Controlla 'regole Negozio tolte' (@(Get-NetFirewallRule -DisplayName 'Negozio - *' -ErrorAction SilentlyContinue).Count -eq 0)
Controlla 'registratore tolto' (-not (Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue))
New-Item -ItemType Directory -Force risultati | Out-Null; Copy-Item $logf -Destination risultati -Force
Write-Host ''; Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
