# Usa il menu come una persona: legge la finestra nera di un altro processo e ci scrive i tasti.
# console.ps1 <pid> <passi.json> <uscita.txt> <minuti>   passi = [["testo da aspettare (regex)", "tasti ({ENTER} = invio)"], ...]
param([int]$pidDi, [string]$passi, [string]$uscita, [int]$minuti = 60)
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class Con {
  [DllImport("kernel32.dll", SetLastError = true)] public static extern bool FreeConsole();
  [DllImport("kernel32.dll", SetLastError = true)] public static extern bool AttachConsole(uint p);
  [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern IntPtr CreateFile(string n, uint a, uint s, IntPtr x, uint c, uint f, IntPtr t);
  [StructLayout(LayoutKind.Sequential)] public struct XY { public short X, Y; }
  [StructLayout(LayoutKind.Sequential)] public struct SR { public short L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct INFO { public XY size, cur; public ushort attr; public SR win; public XY max; }
  [DllImport("kernel32.dll")] static extern bool GetConsoleScreenBufferInfo(IntPtr h, out INFO i);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool ReadConsoleOutputCharacter(IntPtr h, StringBuilder s, uint n, XY c, out uint r);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "WriteConsoleInputW")] static extern bool WriteConsoleInput(IntPtr h, byte[] r, uint n, out uint w);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern short VkKeyScanW(char c);
  public static string Leggi(int righe) {
    IntPtr h = CreateFile("CONOUT$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero); INFO i; if (!GetConsoleScreenBufferInfo(h, out i)) { CloseHandle(h); return null; }
    int fine = i.cur.Y, da = Math.Max(0, fine - righe + 1); var o = new StringBuilder();
    for (int y = da; y <= fine; y++) { var b = new StringBuilder(i.size.X + 1); uint r; var c = new XY(); c.X = 0; c.Y = (short)y; ReadConsoleOutputCharacter(h, b, (uint)i.size.X, c, out r); string s = b.ToString(); if (s.Length > r) s = s.Substring(0, (int)r); o.Append(s.TrimEnd()).Append('\n'); }
    CloseHandle(h); return o.ToString();
  }
  static void Tasto(IntPtr h, char c, ushort vk, bool giu) {
    var r = new byte[20]; r[0] = 1; BitConverter.GetBytes(giu ? 1 : 0).CopyTo(r, 4); BitConverter.GetBytes((ushort)1).CopyTo(r, 8); BitConverter.GetBytes(vk).CopyTo(r, 10); BitConverter.GetBytes((ushort)c).CopyTo(r, 14); uint w; WriteConsoleInput(h, r, 1, out w);
  }
  public static void Scrivi(string t) {
    IntPtr h = CreateFile("CONIN$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero); t = t.Replace("{ENTER}", "\r");
    foreach (char c in t) { short k = VkKeyScanW(c); ushort vk = c == '\r' ? (ushort)13 : (k == -1 ? (ushort)0 : (ushort)(k & 255)); Tasto(h, c, vk, true); Tasto(h, c, vk, false); System.Threading.Thread.Sleep(30); }
    CloseHandle(h);
  }
}
'@
function Nota($t) { Add-Content -LiteralPath $uscita -Value ((Get-Date -Format 'HH:mm:ss') + ' ' + $t) -Encoding UTF8 }
[void][Con]::FreeConsole()
if (-not [Con]::AttachConsole([uint32]$pidDi)) { Nota ('non riesco ad attaccarmi alla console di ' + $pidDi); exit 2 }
# "leggi" = scrive solo quello che c e adesso sullo schermo
if ($passi -eq 'leggi') { Set-Content -LiteralPath $uscita -Value ([Con]::Leggi($minuti)) -Encoding UTF8; exit 0 }
$p = Get-Process -Id $pidDi; $fine = (Get-Date).AddMinutes($minuti); $ult = ''
$elenco = Get-Content -LiteralPath $passi -Raw | ConvertFrom-Json   # (in una riga sola PowerShell 5 darebbe l elenco intero come un passo)
foreach ($x in $elenco) {
    $ok = $false; $dal = Get-Date
    while ((Get-Date) -lt $fine -and -not $p.HasExited) {
        $s = [Con]::Leggi(12)
        # la domanda deve essere nell ultima riga scritta (non in una vecchia)
        $u = @(([string]$s -split "`n") | Where-Object { $_.Trim() } | Select-Object -Last 1)[0]
        if ([string]$u -match $x[0]) { $ok = $true; break }
        # ogni 5 minuti: cosa c e sullo schermo
        if (((Get-Date) - $dal).TotalMinutes -ge 5) { $dal = Get-Date; Nota ('... aspetto "' + $x[0] + '", sullo schermo: ' + ((@(([string]$s -split "`n") | Where-Object { $_.Trim() } | Select-Object -Last 3) | ForEach-Object { $_.Trim() }) -join ' / ')) }
        Start-Sleep -Milliseconds 400
    }
    if (-not $ok) { Nota ('!!! non arriva: ' + $x[0] + ' (finita: ' + $p.HasExited + ')'); Nota ([Con]::Leggi(40)); exit 3 }
    Nota ('vedo "' + ([string]$u).Trim() + '" -> scrivo ' + $x[1])
    Start-Sleep -Milliseconds 300; [Con]::Scrivi($x[1]); Start-Sleep -Milliseconds 700
}
Nota 'passi finiti'
exit 0
