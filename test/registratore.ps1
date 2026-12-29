# Test registratore blocchi: programma finto che si blocca al clic di "Paga con bancomat"
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$env:REG_TEST = '1'
$vuoto = Join-Path $env:TEMP 'vuoto.txt'; Set-Content $vuoto '' 
function Bat($a) { $o = Join-Path $env:TEMP ('bat_' + $a + '.txt'); $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $root + '\registratore_blocchi.bat" ' + $a + '"') -RedirectStandardOutput $o -RedirectStandardInput $vuoto -PassThru -NoNewWindow; if (-not $p.WaitForExit(120000)) { Write-Host '   !!! bat non finito dopo 2 minuti'; Stop-Process -Id $p.Id -Force }; Get-Content $o | Write-Host }
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
$finta = Join-Path $env:TEMP 'cassa_finta.ps1'
@'
Add-Type -AssemblyName System.Windows.Forms
$f = New-Object System.Windows.Forms.Form; $f.Text = 'Cassa finta - prova blocco'; $f.Width = 600; $f.Height = 400; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
$t = New-Object System.Windows.Forms.TextBox; $t.Left = 20; $t.Top = 20; $t.Width = 300; $f.Controls.Add($t)
$b = New-Object System.Windows.Forms.Button; $b.Text = 'Paga con bancomat'; $b.Left = 20; $b.Top = 80; $b.Width = 300; $b.Height = 120
$b.Add_Click({ $f.Text = 'Cassa finta - attesa POS'; [System.Threading.Thread]::Sleep([int]$env:BLOCCO_SEC * 1000) })
$f.Controls.Add($b)
$f.Add_Shown({ $t.Focus() })
[void]$f.ShowDialog()
'@ | Set-Content $finta -Encoding UTF8
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class T { [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
 [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
 [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); }
"@
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function Tasto($k) { [T]::keybd_event($k, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40; [T]::keybd_event($k, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60 }
function Clic($x, $y) { [T]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 100; [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero) }
function Finta($sec) {
    $env:BLOCCO_SEC = $sec
    $p = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $finta -PassThru
    for ($i = 0; $i -lt 30 -and -not $p.MainWindowHandle; $i++) { Start-Sleep 1; $p.Refresh() }
    Start-Sleep 2
    [void][T]::SetForegroundWindow($p.MainWindowHandle)
    $w = [System.Windows.Automation.AutomationElement]::FromHandle($p.MainWindowHandle)
    $bt = $w.FindFirst([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Paga con bancomat')))
    $r = $bt.Current.BoundingRectangle
    Write-Host ('   finestra finta PID ' + $p.Id + ', pulsante a ' + $r)
    @{ P = $p; X = [int]($r.X + $r.Width / 2); Y = [int]($r.Y + $r.Height / 2) }
}

Titolo 'Installa (attivita pianificata + icone)'
Bat installa
Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ('   attivita: ' + $_.State) }
Write-Host ('   icone sul desktop: ' + ((Get-ChildItem ([Environment]::GetFolderPath('Desktop')) -Filter '*.lnk' | Where-Object { $_.Name -like '*locc*' -or $_.Name -like '*Cassa*' } | ForEach-Object { $_.Name }) -join ', '))
# nei runner di GitHub l attivita "all accesso" non sempre parte: lo avvio io con il programma finto come cassa
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
$env:REG_CASSA = 'powershell'; $env:REG_DEBUG = '1'
$env:REG_FWLOG = Join-Path $env:TEMP 'pfirewall_finto.log'
@('#Version: 1.5', '#Fields: date time action protocol src-ip dst-ip src-port dst-port size tcpflags tcpsyn tcpack tcpwin icmptype icmpcode info path', ((Get-Date).AddMinutes(-10).ToString('yyyy-MM-dd HH:mm:ss') + ' DROP TCP 192.168.35.99 192.168.35.10 50000 9999 52 S 0 0 0 - - - RECEIVE')) | Set-Content $env:REG_FWLOG -Encoding ASCII
$reg = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\Manutenzione\blocchi\registratore.ps1' -WindowStyle Hidden -RedirectStandardError (Join-Path $env:TEMP 'reg_err.txt') -RedirectStandardOutput (Join-Path $env:TEMP 'reg_out.txt') -PassThru
Start-Sleep 25
Get-Content 'C:\Manutenzione\blocchi\registro_*.txt' | Select-Object -Last 25 | Write-Host

Titolo 'Blocco 1: scrivo, F2, clic su Paga con bancomat, il programma si blocca 30 s e riparte'
$f = Finta 30
foreach ($n in 1..3) { Add-Content $env:REG_FWLOG ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' DROP TCP 192.168.35.20 192.168.35.10 5012' + $n + ' 1470 52 S 0 0 0 - - - RECEIVE') }
foreach ($k in 0x31, 0x32, 0x33, 0x34, 0x35) { Tasto $k }
Start-Sleep 3
Tasto 0x71
Start-Sleep 1
Clic $f.X $f.Y
Start-Sleep 8
$f.P.Refresh(); Write-Host ('   dopo il clic: titolo "' + $f.P.MainWindowTitle + '", risponde ' + $f.P.Responding + ', registratore vivo ' + (-not $reg.HasExited))
Start-Sleep 4
Clic $f.X $f.Y; Start-Sleep 1; Tasto 0x1B; Start-Sleep 1; Tasto 0x0D
Start-Sleep 35
foreach ($k in 0x39, 0x39) { Tasto $k }; Tasto 0x0D
Start-Sleep 5
$f.P | Stop-Process -Force
Get-Content 'C:\Manutenzione\blocchi\registro_*.txt' | Select-Object -Last 25 | Write-Host

Titolo 'Blocco 2: si blocca e la chiudo (come da Task Manager)'
$f = Finta 120
Clic $f.X $f.Y
Start-Sleep 25
Stop-Process -Id $f.P.Id -Force
Start-Sleep 8
Get-Content 'C:\Manutenzione\blocchi\registro_*.txt' | Select-Object -Last 25 | Write-Host

Titolo 'errori del registratore'
Get-Content (Join-Path $env:TEMP 'reg_err.txt') -ErrorAction SilentlyContinue | Select-Object -First 40 | Write-Host
Titolo 'RAPPORTI'
foreach ($b in Get-ChildItem 'C:\Manutenzione\blocchi' -Directory | Where-Object { $_.Name -like 'blocco_*' }) {
    Write-Host ('##### ' + $b.Name + ': ' + ((Get-ChildItem $b.FullName | ForEach-Object { $_.Name + ' ' + [math]::Round($_.Length / 1KB) + 'KB' }) -join ', '))
    Get-Content (Join-Path $b.FullName 'RAPPORTO.txt') | ForEach-Object { '   | ' + $_ } | Write-Host
}
Titolo 'File per l assistenza'
Bat assistenza
$z = Get-ChildItem ([Environment]::GetFolderPath('Desktop')) -Filter 'Blocchi_cassa_*.zip' | Select-Object -First 1
Write-Host ('   zip: ' + $z.Name + ' ' + [math]::Round($z.Length / 1MB, 1) + ' MB')
Titolo 'Togli'
Bat togli
Write-Host ('   attivita rimasta: ' + [bool](Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue) + ', processi rimasti: ' + @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' }).Count)
New-Item -ItemType Directory -Force risultati | Out-Null
Copy-Item 'C:\Manutenzione\blocchi' -Destination risultati -Recurse -Force
exit 0
