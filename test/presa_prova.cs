// Esperimento: togliere a un programma una presa di rete e metterci al suo posto, con lo stesso numero, un oggetto vuoto
using System; using System.Collections.Generic; using System.Diagnostics; using System.IO; using System.Net; using System.Net.Sockets; using System.Runtime.InteropServices; using System.Threading;
class Prova {
  [DllImport("kernel32.dll", SetLastError = true)] static extern bool DuplicateHandle(IntPtr da, IntPtr h, IntPtr a, out IntPtr n, uint acc, bool er, uint come);
  [DllImport("kernel32.dll", SetLastError = true)] static extern bool DuplicateHandle(IntPtr da, IntPtr h, IntPtr a, IntPtr n, uint acc, bool er, uint come);
  [DllImport("kernel32.dll")] static extern IntPtr SetThreadAffinityMask(IntPtr t, IntPtr m);
  [DllImport("kernel32.dll")] static extern IntPtr GetCurrentThread();
  [DllImport("ntdll.dll")] static extern int NtSuspendProcess(IntPtr p);
  [DllImport("ntdll.dll")] static extern int NtResumeProcess(IntPtr p);
  static IntPtr io = Process.GetCurrentProcess().Handle; static int tentativi;
  // true = il numero e occupato dal mio oggetto
  static bool Scambia(IntPtr p, IntPtr h, int modo, IntPtr vuoto) {
    var extra = new List<IntPtr>(); bool ok = false; tentativi = 0; int cpu = Environment.ProcessorCount; IntPtr prima = IntPtr.Zero;
    if (modo == 3) NtSuspendProcess(p);
    try {
      if (!DuplicateHandle(p, h, IntPtr.Zero, IntPtr.Zero, 0, false, 1)) { Console.WriteLine("chiusura non riuscita " + Marshal.GetLastWin32Error()); return false; }
      int max = modo == 1 ? 1 : modo == 2 ? cpu + 1 : modo == 4 ? 400 : 5000;
      for (int i = 0; i < max && !ok; i++) {
        if (modo == 2 && i > 0) { var x = SetThreadAffinityMask(GetCurrentThread(), new IntPtr(1L << (i - 1))); if (prima == IntPtr.Zero) prima = x; }
        IntPtr n; tentativi++; if (!DuplicateHandle(io, vuoto, p, out n, 0, false, 2)) { Console.WriteLine("copia non riuscita " + Marshal.GetLastWin32Error()); break; }
        if (n == h) ok = true; else extra.Add(n);
      }
      foreach (var e in extra) DuplicateHandle(p, e, IntPtr.Zero, IntPtr.Zero, 0, false, 1);
    } finally { if (modo == 3) NtResumeProcess(p); if (prima != IntPtr.Zero) SetThreadAffinityMask(GetCurrentThread(), prima); }
    return ok;
  }
  static void Bersaglio(int porta) {
    // intanto altri lavori del programma aprono e chiudono cose
    for (int k = 0; k < 3; k++) { var t = new Thread(() => { while (true) { using (var e = new ManualResetEvent(false)) e.WaitOne(1); using (var f = File.OpenRead(@"C:\Windows\win.ini")) f.ReadByte(); Thread.Sleep(1); } }); t.IsBackground = true; t.Start(); }
    { var t = new Thread(() => { while (true) { try { using (var c = new TcpClient()) { c.Connect("127.0.0.1", porta); Thread.Sleep(20); } } catch { } } }); t.IsBackground = true; t.Start(); }
    var aperti = new List<ManualResetEvent>(); for (int i = 0; i < 700; i++) aperti.Add(new ManualResetEvent(false)); for (int i = 0; i < 700; i += 3) aperti[i].Close();
    while (Console.ReadLine() != null) {
      var c = new TcpClient(); c.Connect("127.0.0.1", porta); var s = c.GetStream(); Console.WriteLine("H " + c.Client.Handle.ToInt64()); string r = "?"; long giri = 0;
      try { while (!s.DataAvailable) giri++; r = "dati"; } catch (Exception e) { var se = e as SocketException; r = e.GetType().Name + " " + (se != null ? se.ErrorCode.ToString() : ""); }
      string r2 = "ok"; try { s.Close(); c.Close(); } catch (Exception e) { r2 = e.GetType().Name; } Console.WriteLine("R " + r + "|" + r2 + "|" + giri);
    }
  }
  static void Main(string[] a) {
    if (a.Length == 2) { Bersaglio(int.Parse(a[1])); return; }
    var l = new TcpListener(IPAddress.Loopback, 0); l.Start(); int porta = ((IPEndPoint)l.LocalEndpoint).Port; var tt = new Thread(() => { var v = new Queue<TcpClient>(); while (true) { v.Enqueue(l.AcceptTcpClient()); if (v.Count > 60) v.Dequeue().Close(); } }); tt.IsBackground = true; tt.Start();
    var vuoto = new ManualResetEvent(false).SafeWaitHandle.DangerousGetHandle();
    foreach (int modo in new[] { 1, 2, 4, 3 }) {
      var i = new ProcessStartInfo(a[0], "bersaglio " + porta); i.UseShellExecute = false; i.RedirectStandardInput = i.RedirectStandardOutput = true; var p = Process.Start(i); Thread.Sleep(1500);
      int presi = 0, liberi = 0, n = 150; var esiti = new Dictionary<string, int>(); double ms = 0, msMax = 0; int tMax = 0; long tSum = 0;
      for (int k = 0; k < n; k++) {
        p.StandardInput.WriteLine("via"); var h = new IntPtr(long.Parse(p.StandardOutput.ReadLine().Substring(2))); Thread.Sleep(30);
        var w = Stopwatch.StartNew(); bool ok = Scambia(p.Handle, h, modo, vuoto); double m = w.Elapsed.TotalMilliseconds; ms += m; msMax = Math.Max(msMax, m); if (ok) presi++; tMax = Math.Max(tMax, tentativi); tSum += tentativi;
        var lettura = p.StandardOutput.ReadLineAsync(); string r = lettura.Wait(5000) ? lettura.Result : null; if (r == null) { Console.WriteLine("  bersaglio fermo o chiuso"); break; }
        r = r.Substring(0, r.LastIndexOf('|')); int q; esiti.TryGetValue(r, out q); esiti[r] = q + 1;
        // dopo la sua Close il numero deve essere di nuovo libero (o di un altro): se e ancora il mio oggetto non lo ha chiuso
        IntPtr d; if (ok) { if (!DuplicateHandle(p.Handle, h, io, out d, 0, false, 2)) liberi++; else DuplicateHandle(io, d, IntPtr.Zero, IntPtr.Zero, 0, false, 1); }
      }
      Console.WriteLine("modo " + modo + ": stesso numero " + presi + " su " + n + "; tentativi in media " + (tSum / (double)n).ToString("0.0") + ", al massimo " + tMax + "; ms in media " + (ms / n).ToString("0.00") + ", al massimo " + msMax.ToString("0.0") + "; numero libero dopo la Close " + liberi);
      foreach (var e in esiti) Console.WriteLine("     " + e.Value + " volte: " + e.Key);
      if (!p.HasExited) p.Kill();
    }
  }
}
