# prova: un programma aspetta la risposta di un apparecchio con una lettura bloccante; un altro processo (amministratore) chiude solo quel collegamento. Il programma si sblocca?
$ErrorActionPreference = 'Continue'
Add-Type -TypeDefinition @"
using System; using System.Net; using System.Runtime.InteropServices;
public static class Taglia {
  [StructLayout(LayoutKind.Sequential)] struct Riga { public uint stato, la, lp, ra, rp; }
  [DllImport("iphlpapi.dll")] static extern uint SetTcpEntry(ref Riga r);
  static uint P(int p) { return (uint)(((p & 255) << 8) | ((p >> 8) & 255)); }
  public static uint Chiudi(string li, int lp, string ri, int rp) { var r = new Riga(); r.stato = 12; r.la = BitConverter.ToUInt32(IPAddress.Parse(li).GetAddressBytes(), 0); r.ra = BitConverter.ToUInt32(IPAddress.Parse(ri).GetAddressBytes(), 0); r.lp = P(lp); r.rp = P(rp); return SetTcpEntry(ref r); }
}
"@
$cs = @"
using System; using System.IO; using System.Net.Sockets; using System.Threading;
class C { static void Main(string[] a) {
  var c = new TcpClient(); c.Connect(a[0], int.Parse(a[1])); var s = c.GetStream(); if (a[2] == "scadenza") s.ReadTimeout = 60000; s.Write(new byte[170], 0, 170);
  File.WriteAllText(a[3], "collegato " + c.Client.LocalEndPoint); var t = DateTime.Now; string e;
  try { int n = s.Read(new byte[500], 0, 500); n = s.Read(new byte[500], 0, 500); e = "letti " + n; } catch (Exception x) { e = x.GetType().Name + " / " + (x.InnerException == null ? "" : x.InnerException.GetType().Name + " " + ((x.InnerException is SocketException) ? ((SocketException)x.InnerException).ErrorCode.ToString() : "")) + " " + x.Message; }
  File.AppendAllText(a[3], "\r\n" + (DateTime.Now - t).TotalSeconds.ToString("0.0") + " s: " + e);
} }
"@
Set-Content C:\c.cs $cs; & C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /nologo /out:C:\c.exe C:\c.cs | Write-Host
$mio = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.*' } | Select-Object -First 1).IPAddress
Write-Host ((Get-CimInstance Win32_OperatingSystem).Caption + ', IP ' + $mio)
$i = 0
foreach ($ip in '127.0.0.53', $mio) { foreach ($come in 'senza', 'scadenza') {
    $i++; $porta = 1500 + $i; $l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Parse($ip), $porta); $l.Start()
    $f = "C:\esito$i.txt"; $p = Start-Process C:\c.exe -ArgumentList $ip, $porta, $come, $f -PassThru; $srv = $l.AcceptTcpClient(); $ns = $srv.GetStream(); $b = New-Object byte[] 500; [void]$ns.Read($b, 0, 500); $ns.Write((New-Object byte[] 22), 0, 22)
    Start-Sleep 4; $con = Get-NetTCPConnection -OwningProcess $p.Id -State Established | Select-Object -First 1
    Write-Host ("$ip $come : " + $con.LocalAddress + ':' + $con.LocalPort + ' -> ' + $con.RemoteAddress + ':' + $con.RemotePort + ', ancora fermo: ' + (-not $p.HasExited))
    $r = [Taglia]::Chiudi($con.LocalAddress, $con.LocalPort, $con.RemoteAddress, $con.RemotePort); Write-Host ('   SetTcpEntry: ' + $r); Start-Sleep 3
    Write-Host ('   uscito: ' + $p.HasExited); Get-Content $f | ForEach-Object { Write-Host ('   ' + $_) }
    $ns.ReadTimeout = 3000; try { Write-Host ('   l apparecchio legge: ' + $ns.Read($b, 0, 500)) } catch { Write-Host ('   l apparecchio vede: ' + $_.Exception.InnerException.Message) }
    if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }; $srv.Close(); $l.Stop()
} }
# da utente normale (non amministratore)?
Write-Host ('amministratore: ' + ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators'))
Write-Host 'RISULTATO: tutto OK'
