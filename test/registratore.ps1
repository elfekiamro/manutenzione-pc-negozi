# Test registratore blocchi (dentro manutenzione_negozi.bat): cassa finta che si blocca in 3 modi
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$env:REG_TEST = '1'
$vuoto = Join-Path $env:TEMP 'vuoto.txt'; Set-Content $vuoto ''
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Bat($a) { $o = Join-Path $env:TEMP ('bat_' + $a + '.txt'); $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $root + '\manutenzione_negozi.bat" ' + $a + '"') -RedirectStandardOutput $o -RedirectStandardInput $vuoto -PassThru -NoNewWindow; if (-not $p.WaitForExit(300000)) { Write-Host '   !!! bat non finito dopo 5 minuti'; Stop-Process -Id $p.Id -Force }; Get-Content $o | Where-Object { $_.Trim() } | ForEach-Object { $_ -replace [char]12, '' } | Write-Host }
function Registro { Get-Content 'C:\Manutenzione\blocchi\registro_*.txt' | Where-Object { $_ -notmatch 'debug:' } | Select-Object -Last 12 | Write-Host }
$finta = Join-Path $env:TEMP 'cassa_finta.ps1'
@'
Add-Type -AssemblyName System.Windows.Forms
$f = New-Object System.Windows.Forms.Form; $f.Text = 'Cassa finta - prova blocco'; $f.Width = 700; $f.Height = 500; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
$t = New-Object System.Windows.Forms.TextBox; $t.Left = 20; $t.Top = 60; $t.Width = 300; $f.Controls.Add($t)
$b = New-Object System.Windows.Forms.Button; $b.Text = 'Paga con bancomat'; $b.Left = 20; $b.Top = 120; $b.Width = 300; $b.Height = 120
$b.Add_Click({ $f.Text = 'Cassa finta - attesa POS'; [System.Threading.Thread]::Sleep([int]$env:BLOCCO_SEC * 1000) })
$f.Controls.Add($b)
# bloccata ma "viva": Windows non la segna Non risponde, ma non reagisce a niente
$c = New-Object System.Windows.Forms.Button; $c.Text = 'Paga e aspetta (viva)'; $c.Left = 350; $c.Top = 120; $c.Width = 300; $c.Height = 120
$c.Add_Click({ $f.Enabled = $false; $fine = (Get-Date).AddSeconds([int]$env:BLOCCO_SEC); while ((Get-Date) -lt $fine) { [System.Windows.Forms.Application]::DoEvents(); [System.Threading.Thread]::Sleep(100) }; $f.Enabled = $true; $t.Text = 'pagato' })
$f.Controls.Add($c)
$f.Add_Shown({ $t.Focus() })
[void]$f.ShowDialog()
'@ | Set-Content $finta -Encoding UTF8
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
   t.info.flags = 0x00010000 | 0x2 | 0x4; bool a = InjectTouchInput(1, ref t); int e1 = Marshal.GetLastWin32Error();
   System.Threading.Thread.Sleep(80);
   t.info.flags = 0x00040000; bool b = InjectTouchInput(1, ref t); int e2 = Marshal.GetLastWin32Error();
   return a + "/" + b + (a && b ? "" : " errori " + e1 + "/" + e2);
 } }
"@
Write-Host ('   tocco: inizializzazione ' + [T]::InitializeTouchInjection(1, 1))
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function Giu($k) { [T]::keybd_event($k, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40 }
function Su($k) { [T]::keybd_event($k, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60 }
function Tasto($k) { Giu $k; Su $k }
function Clic($x, $y) { [void][T]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 100; [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero) }
function Pulsante($w, $nome) { $bt = $w.FindFirst([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $nome))); $r = $bt.Current.BoundingRectangle; @([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)) }
function Finta($sec) {
    $env:BLOCCO_SEC = $sec
    $p = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $finta -PassThru
    for ($i = 0; $i -lt 30 -and -not $p.MainWindowHandle; $i++) { Start-Sleep 1; $p.Refresh() }
    Start-Sleep 2
    [void][T]::SetForegroundWindow($p.MainWindowHandle)
    $w = [System.Windows.Automation.AutomationElement]::FromHandle($p.MainWindowHandle)
    @{ P = $p; Bloc = (Pulsante $w 'Paga con bancomat'); Viva = (Pulsante $w 'Paga e aspetta (viva)') }
}

Titolo 'Installa con il file di manutenzione (27)'
Bat 27
Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ('   attivita: ' + $_.State + ', gruppo ' + $_.Principal.GroupId + ', ' + $_.Principal.RunLevel) }
Write-Host ('   icone sul desktop pubblico: ' + ((Get-ChildItem ([Environment]::GetFolderPath('CommonDesktopDirectory')) -Filter '*.lnk' | Where-Object { $_.Name -match 'locc' } | ForEach-Object { $_.Name }) -join ', '))
Write-Host ('   registro firewall dei bloccati: ' + ((Get-NetFirewallProfile | ForEach-Object { $_.Name + '=' + $_.LogBlocked }) -join ' '))
Write-Host '   installo di nuovo (niente cambiato: non deve riavviarlo)'; Bat 27
# nei runner l attivita "all accesso" puo non partire con l utente giusto: avvio io il registratore con la cassa finta
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
$env:REG_CASSA = 'powershell'
$env:REG_FWLOG = Join-Path $env:TEMP 'pfirewall_finto.log'
@('#Version: 1.5', ((Get-Date).AddMinutes(-10).ToString('yyyy-MM-dd HH:mm:ss') + ' DROP TCP 192.168.35.99 192.168.35.10 50000 9999 52 S 0 0 0 - - - RECEIVE')) | Set-Content $env:REG_FWLOG -Encoding ASCII
$reg = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\Manutenzione\registratore.ps1' -WindowStyle Hidden -RedirectStandardError (Join-Path $env:TEMP 'reg_err.txt') -RedirectStandardOutput (Join-Path $env:TEMP 'reg_out.txt') -PassThru
Start-Sleep 25
Registro

Titolo 'A) Non risponde: scrivo, F2, Paga con bancomat (bloccato 30 s), poi riparte'
$f = Finta 30
foreach ($n in 1..3) { Add-Content $env:REG_FWLOG ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' DROP TCP 192.168.35.20 192.168.35.10 5012' + $n + ' 1470 52 S 0 0 0 - - - RECEIVE') }
foreach ($k in 0x31, 0x32, 0x33, 0x34, 0x35) { Tasto $k }
Start-Sleep 2; Tasto 0x71; Start-Sleep 1
Clic $f.Bloc[0] $f.Bloc[1]
Start-Sleep 12
Clic $f.Bloc[0] $f.Bloc[1]
Start-Sleep 30
$f.P.CloseMainWindow() | Out-Null; Start-Sleep 3; if (-not $f.P.HasExited) { $f.P | Stop-Process -Force }
Registro

Titolo 'B) Bloccata ma viva (Windows non dice Non risponde): clic 5 volte, poi riparte'
$f = Finta 40
Clic $f.Viva[0] $f.Viva[1]
foreach ($i in 1..6) { Start-Sleep 4; Clic $f.Viva[0] $f.Viva[1] }
Start-Sleep 25
Registro

Titolo 'B2) Bloccata ma viva, con il TOUCH (5 tocchi sullo schermo, senza mouse)'
$f.P.Refresh(); if (-not $f.P.HasExited) { $f.P | Stop-Process -Force }
$f = Finta 40
Write-Host ('   tocco 1: ' + [T]::Tocca($f.Viva[0], $f.Viva[1]))
foreach ($i in 1..6) { Start-Sleep 4; Write-Host ('   tocco: ' + [T]::Tocca($f.Viva[0], $f.Viva[1])) }
Start-Sleep 25
Registro

Titolo 'E) pulsante rosso "!" toccato (schermo touch), poi la nota a tocchi'
$pul = [System.Windows.Automation.AutomationElement]::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Children, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Segnala blocco cassa')))
if (-not $pul) { Write-Host '   !!! pulsante "!" non trovato' } else {
    $r = $pul.Current.BoundingRectangle; Write-Host ('   pulsante "!" a ' + $r)
    Write-Host ('   tocco sul pulsante: ' + [T]::Tocca([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)))
    Start-Sleep 15
    Registro
    $nota = $null
    for ($i = 0; $i -lt 15 -and -not $nota; $i++) { Start-Sleep 1; $nota = [System.Windows.Automation.AutomationElement]::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Children, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Cassa bloccata: cosa e successo?'))) }
    if (-not $nota) { Write-Host '   !!! finestra della nota non aperta' } else {
        foreach ($n in 'Pagamento con bancomat: POS ok, scontrino NON stampato', 'Chiuso con Task Manager', 'SALVA') {
            $b = $nota.FindFirst([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $n)))
            $rb = $b.Current.BoundingRectangle; Write-Host ('   tocco "' + $n + '": ' + [T]::Tocca([int]($rb.X + $rb.Width / 2), [int]($rb.Y + $rb.Height / 2))); Start-Sleep 1
        }
        Start-Sleep 5
        Registro
    }
}
# sposto il pulsante trascinandolo col mouse e controllo che si ricorda la posizione
if ($pul) { $r = $pul.Current.BoundingRectangle; $x = [int]($r.X + $r.Width / 2); $y = [int]($r.Y + $r.Height / 2); [void][T]::SetCursorPos($x, $y); [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); foreach ($k in 1..10) { Start-Sleep -Milliseconds 30; [void][T]::SetCursorPos($x + 20 * $k, $y + 10 * $k) }; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 1; Write-Host ('   pulsante spostato a ' + $pul.Current.BoundingRectangle + ', posizione salvata: ' + (Get-Content 'C:\Manutenzione\blocchi\pulsante_posizione.txt' -ErrorAction SilentlyContinue)) }

Titolo 'C) Ctrl+Alt+B alla cassa'
[void][T]::SetForegroundWindow($f.P.MainWindowHandle)
Giu 0x11; Giu 0x12; Tasto 0x42; Su 0x12; Su 0x11
Start-Sleep 15
Registro
Write-Host ('   finestra della nota aperta: ' + [bool](Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*notasola*' }))
Start-Sleep 2
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*notasola*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }

Titolo 'D) cassa chiusa a forza senza blocco (come Task Manager) e chiusa normale (non deve salvare)'
Stop-Process -Id $f.P.Id -Force
Start-Sleep 12
$f = Finta 30
$f.P.CloseMainWindow() | Out-Null
Start-Sleep 10
Registro

Titolo 'errori del registratore'
Get-Content (Join-Path $env:TEMP 'reg_err.txt') -ErrorAction SilentlyContinue | Select-Object -First 40 | Write-Host
Titolo 'RAPPORTI'
foreach ($b in Get-ChildItem 'C:\Manutenzione\blocchi' -Directory | Where-Object { $_.Name -like 'blocco_*' }) {
    Write-Host ('##### ' + $b.Name + ': ' + ((Get-ChildItem $b.FullName | ForEach-Object { $_.Name + ' ' + [math]::Round($_.Length / 1KB) + 'KB' }) -join ', '))
    Get-Content (Join-Path $b.FullName 'RAPPORTO.txt') | ForEach-Object { '   | ' + $_ } | Write-Host
}
Titolo 'File per l assistenza (29)'
Bat 29
$z = Get-ChildItem ([Environment]::GetFolderPath('Desktop')) -Filter 'Blocchi_cassa_*.zip' | Select-Object -First 1
Write-Host ('   zip: ' + $z.Name + ' ' + [math]::Round($z.Length / 1MB, 1) + ' MB')
Titolo 'Verifica (22)'
Bat 22
Titolo 'Togli (30)'
Bat 30
Write-Host ('   attivita rimasta: ' + [bool](Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue) + ', processi rimasti: ' + @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' }).Count + ', registro firewall: ' + ((Get-NetFirewallProfile | ForEach-Object { $_.LogBlocked }) -join ' '))
New-Item -ItemType Directory -Force risultati | Out-Null
Copy-Item 'C:\Manutenzione\blocchi' -Destination risultati -Recurse -Force
exit 0
