# Chi ha chiuso il collegamento con il POS: il programma di cassa, il POS, o la rete? Che cosa si vede da fuori (eventi di rete di Windows e stato del collegamento), caso per caso
$ErrorActionPreference = 'Continue'
$t = Get-Content '.\manutenzione_negozi.bat' -Raw; $i = $t.IndexOf('#INIZIO_REGISTRATORE'); $t = $t.Substring($i, $t.IndexOf('#FINE_REGISTRATORE', $i) - $i)
$m = [regex]::Match($t, "(?s)@'\r?\n(using System;.*?)\r?\n'@"); Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition $m.Groups[1].Value
New-Item -ItemType Directory -Force C:\finto | Out-Null
# il POS finto: la porta dice che cosa fa
Set-Content C:\finto\pos.cs @'
using System; using System.Net; using System.Net.Sockets; using System.Threading;
class P {
  static void Main() {
    foreach (int p in new[] { 1, 2, 3, 4, 5, 6, 7, 8 }) { int caso = p; var l = new TcpListener(IPAddress.Parse("127.0.0.90"), 14700 + p); l.Start(); new Thread(() => { while (true) { var c = l.AcceptTcpClient(); var x = new Thread(() => { try { Uno(c, caso); } catch { } }); x.Start(); } }).Start(); }
    Thread.Sleep(Timeout.Infinite);
  }
  static void Cade(TcpClient c) { c.Client.LingerState = new LingerOption(true, 0); c.Close(); }
  static void Uno(TcpClient c, int caso) {
    var s = c.GetStream(); var b = new byte[2000]; s.Read(b, 0, 2000); var ack = new byte[] { 6, 3, 122 }; var av = new byte[22];
    if (caso == 1) { Thread.Sleep(20000); }
    else if (caso == 2) { Thread.Sleep(2600); s.Write(ack, 0, 3); Thread.Sleep(1000); s.Write(av, 0, 22); Thread.Sleep(5000); }
    else if (caso == 3) { s.Write(ack, 0, 3); Thread.Sleep(1000); s.Write(av, 0, 22); Thread.Sleep(3000); Cade(c); return; }
    else if (caso == 4) { s.Write(ack, 0, 3); Thread.Sleep(1000); s.Write(av, 0, 22); Thread.Sleep(3000); c.Close(); return; }
    else if (caso == 5) { Cade(c); return; }
    else if (caso == 6) { c.Close(); return; }
    else if (caso == 7) { s.Write(new byte[] { 21, 3, 105 }, 0, 3); Thread.Sleep(20000); }
    else if (caso == 8) { s.Write(ack, 0, 3); Thread.Sleep(1000); s.Write(av, 0, 22); Thread.Sleep(3000); s.Write(new byte[74], 0, 74); s.Read(b, 0, 2000); Thread.Sleep(3000); }
    c.Close();
  }
}
'@
# la cassa: come la parte POS di TS Retail 6.2
Set-Content C:\finto\cassa.cs @'
using System; using System.Net.Sockets; using System.Threading;
class C {
  static void Dico(string t) { Console.WriteLine("      cassa " + DateTime.Now.ToString("HH:mm:ss.fff") + " " + t); }
  static void Main(string[] a) {
    var c = new TcpClient(); c.Connect("127.0.0.90", 14700 + int.Parse(a[0])); var s = c.GetStream(); s.Write(new byte[170], 0, 170); Dico("importo mandato"); Thread.Sleep(1500);
    try {
      if (!s.DataAvailable) { Dico("niente dal POS: chiudo e torno alla vendita"); c.Close(); }
      else { int x = s.ReadByte(); if (x != 6) { Dico("non e un ricevuto (" + x + "): chiudo e torno alla vendita"); c.Close(); }
        else { s.Read(new byte[2], 0, 2); var b = new byte[2000]; var fino = DateTime.Now.AddSeconds(12);
          while (true) { while (!s.DataAvailable) { if (DateTime.Now > fino) { Dico("aspetto da 12 secondi, basta: chiudo"); c.Close(); Thread.Sleep(1500); return; } } int n = s.Read(b, 0, 2000); Dico("arrivati " + n); if (n >= 70) { s.Write(new byte[] { 6, 3, 122 }, 0, 3); Dico("esito: chiudo"); c.Close(); break; } } } }
    } catch (Exception e) { Dico("ERRORE " + e.GetType().Name + ": " + e.Message + (e.InnerException == null ? "" : " / " + e.InnerException.Message)); c.Close(); Dico("chiuso dopo l errore"); }
    Thread.Sleep(1500);
  }
}
'@
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'; & $csc /nologo /out:C:\finto\pos.exe C:\finto\pos.cs; & $csc /nologo /out:C:\finto\cassa.exe C:\finto\cassa.cs
# lo stato del collegamento ogni 10 ms, come lo dice Windows
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Net.NetworkInformation; using System.Threading;
public static class Spia { public static volatile bool Via = false; public static List<string> R = new List<string>();
  public static void Avvia() { Via = true; R = new List<string>(); new Thread(() => { string u = ""; while (Via) { string n = ""; foreach (var c in IPGlobalProperties.GetIPGlobalProperties().GetActiveTcpConnections()) if (c.RemoteEndPoint.Port > 14700 && c.RemoteEndPoint.Port < 14710) n += c.State + " "; if (n != u) { lock (R) R.Add(DateTime.Now.ToString("HH:mm:ss.fff") + " " + (n == "" ? "(non c e piu)" : n)); u = n; } Thread.Sleep(10); } }) { IsBackground = true }.Start(); } }
'@
$pos = Start-Process C:\finto\pos.exe -PassThru -WindowStyle Hidden; Start-Sleep 2
$d = New-Object 'System.Collections.Generic.Dictionary[string,string]'; $d['127.0.0.90'] = 'POS finto'; [RegNet]::Dispositivi($d)
[RegEtw]::Avvia(); [RegNet]::Avvia(); for ($i = 0; $i -lt 30 -and -not [RegNet]::Esatto; $i++) { Start-Sleep 1 }; Write-Host ('eventi esatti: ' + [RegNet]::Esatto + '   Windows ' + [Environment]::OSVersion.Version)
$casi = @{ 1 = 'il POS non risponde: la cassa chiude dopo 1,5 s'; 2 = 'il POS dice ricevuto dopo 2,6 s: la cassa ha gia chiuso'; 3 = 'ricevuto, avviso, poi il POS (o la rete) TAGLIA il collegamento'; 4 = 'ricevuto, avviso, poi il POS chiude con calma'; 5 = 'il POS taglia subito'; 6 = 'il POS chiude subito con calma'; 7 = 'il POS dice NON ho capito'; 8 = 'pagamento normale' }
foreach ($k in 1..8) {
    Write-Host ''; Write-Host ("== caso $k) " + $casi[$k]); $da = Get-Date; [Spia]::Avvia()
    & C:\finto\cassa.exe $k | ForEach-Object { Write-Host $_ }; Start-Sleep 3; [Spia]::Via = $false; [void][RegEtw]::Aspetta(6000)
    foreach ($x in [Spia]::R) { Write-Host ('      stato ' + $x) }
    foreach ($f in [RegNet]::Fatti($da, (Get-Date))) { if ($f.Ip -eq '127.0.0.90') { Write-Host ('      evento ' + $f.Da.ToString('HH:mm:ss.fff') + ' ' + $(if ($f.Testo) { $f.Testo } else { 'mandati ' + $f.Out + ' ricevuti ' + $f.In })) } }
    $x = $null; while ([RegNet]::Lasciati.TryDequeue([ref]$x)) { Write-Host ('      >>> LASCIATO: importo ' + $x.Grande.ToString('HH:mm:ss.fff') + ', ricevuti ' + $x.In + ' byte; secondi dopo: ' + (@(foreach ($k in 'Prima', 'Aperta', 'Noi', 'Loro', 'Finita') { $k + ' ' + $(if ($x.$k -gt [datetime]::MinValue) { [math]::Round(($x.$k - $x.Grande).TotalSeconds, 2) } else { '-' }) }) -join ', ')) }
}
Start-Sleep 16; $x = $null; while ([RegNet]::Lasciati.TryDequeue([ref]$x)) { Write-Host ('      >>> LASCIATO (dopo): importo ' + $x.Grande.ToString('HH:mm:ss.fff') + ', ricevuti ' + $x.In + ' byte; secondi dopo: ' + (@(foreach ($k in 'Prima', 'Aperta', 'Noi', 'Loro', 'Finita') { $k + ' ' + $(if ($x.$k -gt [datetime]::MinValue) { [math]::Round(($x.$k - $x.Grande).TotalSeconds, 2) } else { '-' }) }) -join ', ')) }
Write-Host ('POS con esito: ' + (@(foreach ($k in [RegNet]::ConEsito()) { $k + ' (ricevuto dopo ' + (@([RegNet]::Pronti($k) | ForEach-Object { [math]::Round($_, 2) }) -join ' / ') + ' s)' }) -join ', '))
[RegEtw]::Ferma(); Stop-Process -Id $pos.Id
