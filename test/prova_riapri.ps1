# esperimento: riaprire un programma come lo apre chi usa il PC, e chiuderlo mentre si copia la sua memoria
$ErrorActionPreference = 'Continue'; $w = 'C:\riapri prova'; New-Item -ItemType Directory -Force $w, "$w\sotto" | Out-Null
@'
using System; using System.Diagnostics; using System.Windows.Forms; using System.Runtime.InteropServices; using System.Security.Principal;
class Spia : Form {
  static byte[][] peso;
  [STAThread] static void Main(string[] a) {
    int mb = 300; peso = new byte[mb][]; var r = new Random(1); for (int i = 0; i < mb; i++) { peso[i] = new byte[1 << 20]; r.NextBytes(peso[i]); }
    var p = Process.GetCurrentProcess();
    System.IO.File.WriteAllText(@"C:\riapri prova\" + p.Id + ".txt", "argomenti [" + string.Join("][", a) + "] cartella [" + Environment.CurrentDirectory + "] priorita " + p.PriorityClass + " sessione " + p.SessionId + " amministratore " + new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator) + " path " + (Environment.GetEnvironmentVariable("PATH") ?? "").Length);
    var f = new Spia(); f.Text = "Spia di prova"; f.Width = 500; f.Height = 300; Application.Run(f);
  }
}
'@ | Set-Content "$w\spia.cs"
$exe = "$w\Spia.exe"; & 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /target:winexe /platform:x86 "/out:$exe" /r:System.Windows.Forms.dll "$w\spia.cs"
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class El { [DllImport("advapi32.dll")] static extern bool OpenProcessToken(IntPtr h, uint a, out IntPtr t); [DllImport("advapi32.dll")] static extern bool GetTokenInformation(IntPtr t, int c, out int v, int n, out int r); [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  public static string Elevato(IntPtr p) { IntPtr t; int v = 0, r; if (!OpenProcessToken(p, 8, out t)) return "?"; try { return GetTokenInformation(t, 20, out v, 4, out r) ? v.ToString() : "??"; } finally { CloseHandle(t); } } }
'@
function Info($p, $come, $t0) {
    if (-not $p) { Write-Host "   !!! $come : non partito"; return }
    for ($i = 0; $i -lt 60 -and -not (Test-Path "$w\$($p.Id).txt"); $i++) { Start-Sleep -Milliseconds 500 }
    $c = Get-CimInstance Win32_Process -Filter "ProcessId=$($p.Id)"; $pa = Get-CimInstance Win32_Process -Filter "ProcessId=$($c.ParentProcessId)"
    $q = [uint32]0; [void][El]::GetWindowThreadProcessId([El]::GetForegroundWindow(), [ref]$q)
    Write-Host ("   $come : " + (Get-Content "$w\$($p.Id).txt") + " | elevato " + [El]::Elevato($p.Handle) + " | padre " + $pa.Name + ' ' + $pa.CommandLine + ' | in primo piano ' + ($q -eq $p.Id) + ' | riga [' + $c.CommandLine + '] | secondi ' + [math]::Round(($p.StartTime - $t0).TotalSeconds, 1))
}
function Nuovo($t0, $sec = 25) { for ($i = 0; $i -lt $sec * 4; $i++) { $p = Get-Process Spia -ErrorAction SilentlyContinue | Where-Object { $_.StartTime -gt $t0 } | Select-Object -First 1; if ($p) { return $p }; Start-Sleep -Milliseconds 250 } }
function Via { Get-Process Spia -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1 }
Write-Host ('explorer: ' + (@(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | ForEach-Object { [string]$_.ProcessId + ' ' + $_.CommandLine }) -join ' ; ') + ' | EnableLUA ' + (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System').EnableLUA)
foreach ($e in Get-Process explorer) { Write-Host ('explorer elevato: ' + [El]::Elevato($e.Handle) + ' priorita ' + $e.PriorityClass) }
# questo script gira come il registratore: priorita sotto il normale
(Get-Process -Id $PID).PriorityClass = 'BelowNormal'
Write-Host '1) diretto'; $t0 = Get-Date; $p = Start-Process $exe -ArgumentList '-a "due parole" 3' -WorkingDirectory "$w\sotto" -PassThru; Info $p 'diretto' $t0; Via
Write-Host '2) collegamento aperto da explorer'
$l = (New-Object -ComObject WScript.Shell).CreateShortcut("$w\riapri.lnk"); $l.TargetPath = $exe; $l.Arguments = '-a "due parole" 3'; $l.WorkingDirectory = "$w\sotto"; $l.Save()
foreach ($k in 1..2) { $t0 = Get-Date; Start-Process explorer.exe -ArgumentList "`"$w\riapri.lnk`""; Info (Nuovo $t0) "explorer $k" $t0; Via }
Write-Host '3) attivita di Windows'
$gruppo = (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')).Translate([System.Security.Principal.NTAccount]).Value
foreach ($liv in 'Limited', 'Highest') {
    $a = New-ScheduledTaskAction -Execute $exe -Argument '-a "due parole" 3' -WorkingDirectory "$w\sotto"
    $st = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances Parallel -Priority 5
    Register-ScheduledTask -TaskName 'Riapri cassa' -Action $a -Principal (New-ScheduledTaskPrincipal -GroupId $gruppo -RunLevel $liv) -Settings $st -Force | Out-Null
    $t0 = Get-Date; Start-ScheduledTask -TaskName 'Riapri cassa'; $p = Nuovo $t0; Info $p "attivita $liv" $t0
    Unregister-ScheduledTask -TaskName 'Riapri cassa' -Confirm:$false; Start-Sleep 5; Write-Host ('   dopo aver tolto l attivita e ancora aperto: ' + (-not $p.HasExited)); Via
}
Write-Host '4) copia della memoria e chiusura subito dopo'
$zf = "$w\pd.zip"; Invoke-WebRequest 'https://download.sysinternals.com/files/Procdump.zip' -OutFile $zf -UseBasicParsing; Expand-Archive $zf "$w\pd" -Force
foreach ($ms in 1500, 3000, 6000, 0) {
    $t0 = Get-Date; $p = Start-Process $exe -PassThru; $null = $p.Handle; for ($i = 0; $i -lt 60 -and -not (Test-Path "$w\$($p.Id).txt"); $i++) { Start-Sleep -Milliseconds 500 }; Start-Sleep 1
    $f = "$w\d$ms.dmp"; $t1 = Get-Date; $d = Start-Process "$w\pd\procdump64.exe" -ArgumentList '-accepteula', '-ma', '-r', $p.Id, "`"$f`"" -WindowStyle Hidden -PassThru -RedirectStandardOutput "$w\pd$ms.txt"; $null = $d.Handle
    if ($ms) { Start-Sleep -Milliseconds $ms; $c0 = @(Get-Process Spia -ErrorAction SilentlyContinue).Count; $p.Kill(); $p.WaitForExit() } else { $c0 = '-' }
    $ok = $d.WaitForExit(60000); $x = Get-Item $f -ErrorAction SilentlyContinue
    Write-Host ("   chiuso dopo $ms ms: processi Spia $c0, procdump finito $ok codice " + $d.ExitCode + ' in ' + [math]::Round(((Get-Date) - $t1).TotalSeconds, 1) + ' s, copia ' + $(if ($x) { [math]::Round($x.Length / 1MB) } else { 0 }) + ' MB')
    Get-Content "$w\pd$ms.txt" | Where-Object { $_ -match '\[\d' } | ForEach-Object { Write-Host "      $_" }; Via
}
Write-Host '5) portare davanti la finestra'
$t0 = Get-Date; Start-Process explorer.exe -ArgumentList "`"$w\riapri.lnk`""; $p = Nuovo $t0; Start-Sleep 4; Add-Type -AssemblyName Microsoft.VisualBasic; try { [Microsoft.VisualBasic.Interaction]::AppActivate($p.Id) } catch { Write-Host $_ }; Start-Sleep 1; Info $p 'AppActivate' $t0; Via
