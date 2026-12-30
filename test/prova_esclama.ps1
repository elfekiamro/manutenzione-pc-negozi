# esperimento: il pulsante "!" mentre la cassa non risponde da un pezzo
$ErrorActionPreference = 'Continue'
$t = Get-Content '.\test\registratore.ps1' -Raw; . ([scriptblock]::Create($t.Substring(0, $t.IndexOf("Titolo 'A) pagamento normale"))))
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class Z { [StructLayout(LayoutKind.Sequential)] public struct P { public int X, Y; } [StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Rr, B; }
 [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(P p); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int InternalGetWindowText(IntPtr h, StringBuilder s, int n); [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n); [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
 [DllImport("user32.dll", EntryPoint="SendMessageTimeoutW")] static extern IntPtr M(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint ms, out IntPtr r);
 public static string Che(IntPtr h) { var a = new StringBuilder(200); InternalGetWindowText(h, a, 200); var c = new StringBuilder(200); GetClassName(h, c, 200); uint p; GetWindowThreadProcessId(h, out p); R r; GetWindowRect(h, out r); IntPtr z; var t = DateTime.Now; bool ok = M(h, 0, IntPtr.Zero, IntPtr.Zero, 2, 1500, out z) != IntPtr.Zero; return h + " [" + a + "] " + c + " pid " + p + " " + r.L + "," + r.T + "-" + r.Rr + "," + r.B + " risponde " + ok + " " + (int)(DateTime.Now - t).TotalMilliseconds + "ms"; }
 public static string Sotto(int x, int y) { P p; p.X = x; p.Y = y; return Che(WindowFromPoint(p)); } }
'@
function Registro($rx) { @(Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match $rx }).Count }
$radice = [System.Windows.Automation.AutomationElement]::RootElement; $e = Centro (Trova $radice 'Segnala blocco cassa' 'Children')
function Stato($x) { Write-Host ('   ' + $x + ' | sotto: ' + [Z]::Sotto($e[0], $e[1]) + ' | davanti: ' + [Z]::Che([Z]::GetForegroundWindow())) }
function ViaNota { Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*registratore.ps1* nota*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; Start-Sleep 1 }
foreach ($quando in 7, 14, 20) {
    foreach ($come in 'tocco', 'mouse') {
        $c = Cassa 45; Start-Sleep 20; Clic $c.B['Blocco interno']; Start-Sleep $quando; Write-Host "=== $come dopo $quando s"
        Stato 'prima'; $n0 = Registro 'SEGNALATO alla cassa'
        if ($come -eq 'tocco') { Write-Host ('   ' + [T]::Tocca($e[0], $e[1])) } else { Clic $e }
        for ($i = 0; $i -lt 20 -and (Registro 'SEGNALATO alla cassa') -le $n0; $i++) { Start-Sleep 1 }
        Write-Host ('   segnalato: ' + ((Registro 'SEGNALATO alla cassa') -gt $n0) + ' dopo ' + $i + ' s'); Stato 'dopo'
        if ((Registro 'SEGNALATO alla cassa') -le $n0) { Write-Host '   riprovo con il mouse'; Clic $e; Start-Sleep 4; Write-Host ('   segnalato: ' + ((Registro 'SEGNALATO alla cassa') -gt $n0)) }
        ViaNota; Stop-Process -Id $c.P.Id -Force; Start-Sleep 14
        $u = Get-ChildItem $blocchi -Directory -Filter 'blocco_*' | Sort-Object CreationTime | Select-Object -Last 1; if ($u) { Get-Content "$($u.FullName)\RAPPORTO.txt" -Encoding UTF8 | Where-Object { $_ -match 'CASSA  ' } | Select-Object -Last 8 | ForEach-Object { Write-Host ('      ' + $_) } }
    }
}
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -notmatch 'debug' } | Select-Object -Last 30 | Write-Host
