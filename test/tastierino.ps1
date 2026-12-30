# Tastierino a tocchi del menu: apre il menu in una finestra vera e lo usa solo con il dito
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path; $script:no = 0
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($nome, $ok, $extra) { if (-not $ok) { $script:no++ }; Write-Host ('   ' + $(if ($ok) { 'OK ' } else { '!!! NO ' }) + $nome + $(if ($extra) { ' - ' + $extra } else { '' })) }
Titolo 'Tastierino: 4, OK, 5, OK (elenco problemi), OK, 0, OK'
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices; using System.Text;
public static class T { [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
 [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
 public static string Davanti() { var b = new StringBuilder(300); GetWindowText(GetForegroundWindow(), b, 300); return b.ToString(); } }
"@
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing, System.Windows.Forms
$env:TASTIERINO = '1'; $env:NEGOZIO_FINESTRA = '1'
$p = Start-Process conhost.exe -ArgumentList 'cmd.exe', '/c', ('call "' + $root + '\manutenzione_negozi.bat"') -PassThru; $null = $p.Handle
$radice = [System.Windows.Automation.AutomationElement]::RootElement; $ta = $null
function Cerca($r, $n, $dove) { $r.FindFirst([System.Windows.Automation.TreeScope]::$dove, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $n))) }
for ($i = 0; $i -lt 90 -and -not $ta; $i++) { Start-Sleep 1; $ta = Cerca $radice 'Tastierino' 'Children' }
Controlla 'tastierino sullo schermo' ([bool]$ta) ('dopo ' + $i + ' s')
Start-Sleep 3
$cmd = (Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" | Where-Object { $_.ParentProcessId -eq $p.Id } | Select-Object -First 1).ProcessId
$u = Join-Path $env:TEMP 'schermo_menu.txt'
function Schermo { Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$root\test\console.ps1", $cmd, 'leggi', $u, 30 -WindowStyle Hidden -Wait; [string](Get-Content $u -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) }
function Tocca($n, $dopo = 700) {
    $e = Cerca $ta ('tasto ' + $n) 'Descendants'; if (-not $e) { $e = Cerca $ta $n 'Descendants' }
    if (-not $e) { Write-Host ('   !!! tasto non trovato: ' + $n + ', ci sono: ' + (@($ta.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { '"' + $_.Current.Name + '"' }) -join ' ')); return }
    $r = $e.Current.BoundingRectangle; [void][T]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 100
    [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds $dopo
    Write-Host ('   tocco ' + $n + ' a ' + [int]$r.X + ',' + [int]$r.Y + ' - finestra davanti: "' + [T]::Davanti() + '"')
}
function Ultime($s, $n = 4) { @($s -split "`n" | Where-Object { $_.Trim() } | Select-Object -Last $n) | ForEach-Object { Write-Host ('   | ' + $_.TrimEnd()) } }
New-Item -ItemType Directory -Force risultati | Out-Null
$b = New-Object System.Drawing.Bitmap ([System.Windows.Forms.SystemInformation]::VirtualScreen.Width), ([System.Windows.Forms.SystemInformation]::VirtualScreen.Height); $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0, 0, 0, 0, $b.Size); $b.Save("$root\risultati\tastierino.png"); $g.Dispose(); $b.Dispose()
if ($ta) {
    Tocca '4'; $s = Schermo; Ultime $s 2; Controlla 'il 4 si vede nel menu' ($s.TrimEnd() -match 'INVIO: 4$')
    foreach ($giro in 1..6) { foreach ($n in 'CANC', '7', '8', 'CANC', 'CANC', '1', '1') { Tocca $n 20 }; Start-Sleep 1; $s = Schermo; Controlla ('tocchi veloci, giro ' + $giro) ($s.TrimEnd() -match 'INVIO: 11$') (($s.TrimEnd() -split "`n")[-1]); Tocca 'CANC' 20 }
    Tocca 'CANC'; Tocca '4'; Tocca 'OK'; Start-Sleep 2; $s = Schermo; Ultime $s 3; Controlla 'aperto il menu 4 (cancella e riscrive)' ($s -match 'ELENCO dei problemi della cassa')
    Tocca '5'; Tocca 'OK'; Start-Sleep 12; $s = Schermo; Ultime $s 4; Controlla 'il tocco apre l elenco dei problemi' ($s -match 'Problemi della cassa registrati negli ultimi 30 giorni')
    Tocca 'OK'; Start-Sleep 3; $s = Schermo; Ultime $s 2
    Tocca '0'; Tocca 'OK'; Start-Sleep 6; if (-not $p.HasExited) { $s = Schermo; Ultime $s 3 }
    Controlla 'menu chiuso con il tocco' ($p.HasExited)
    Start-Sleep 3; Controlla 'tastierino chiuso insieme al menu' (@(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*tastierino.ps1*' -and $_.ProcessId -ne $PID }).Count -eq 0)
}
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Write-Host ''; Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
