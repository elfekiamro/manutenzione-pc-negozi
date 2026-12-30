// Esperimento 2: riconoscere una presa di rete di un altro programma prima di chiuderla
using System; using System.Collections.Generic; using System.Diagnostics; using System.IO; using System.Net; using System.Net.Sockets; using System.Runtime.InteropServices; using System.Threading;
class Prova {
  [DllImport("kernel32.dll", SetLastError = true)] static extern bool DuplicateHandle(IntPtr da, IntPtr h, IntPtr a, out IntPtr n, uint acc, bool er, uint come);
  [DllImport("kernel32.dll", SetLastError = true)] static extern bool DuplicateHandle(IntPtr da, IntPtr h, IntPtr a, IntPtr n, uint acc, bool er, uint come);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("ws2_32.dll", SetLastError = true)] static extern int getpeername(IntPtr s, byte[] a, ref int n);
  [DllImport("ws2_32.dll", SetLastError = true)] static extern int getsockname(IntPtr s, byte[] a, ref int n);
  [DllImport("ws2_32.dll", SetLastError = true)] static extern int closesocket(IntPtr s);
  [StructLayout(LayoutKind.Sequential)] struct Riga { public uint st, la, lp, ra, rp; }
  [DllImport("iphlpapi.dll")] static extern uint SetTcpEntry(ref Riga r);
  static IntPtr io = Process.GetCurrentProcess().Handle;
  static string Nome(byte[] b, int n) { return n < 8 ? "corto " + n : b[4] + "." + b[5] + "." + b[6] + "." + b[7] + ":" + (b[2] * 256 + b[3]); }
  static string Chi(IntPtr p, IntPtr h) {
    IntPtr n; if (!DuplicateHandle(p, h, io, out n, 0, false, 2)) return "copia non riuscita " + Marshal.GetLastWin32Error();
    var a = new byte[128]; int l = 128, e1 = getpeername(n, a, ref l); string r = "altro capo " + (e1 == 0 ? Nome(a, l) : "errore " + Marshal.GetLastWin32Error());
    l = 128; int e2 = getsockname(n, a, ref l); r += ", questo capo " + (e2 == 0 ? Nome(a, l) : "errore " + Marshal.GetLastWin32Error());
    if (e1 == 0 || e2 == 0) closesocket(n); else CloseHandle(n); return r;
  }
  static void Bersaglio(int porta) {
    var f = File.OpenRead(@"C:\Windows\win.ini"); var ev = new ManualResetEvent(false); Console.WriteLine("F " + f.SafeFileHandle.DangerousGetHandle().ToInt64() + " " + ev.SafeWaitHandle.DangerousGetHandle().ToInt64());
    while (Console.ReadLine() != null) {
      var c = new TcpClient(); c.Connect("127.0.0.1", porta); var s = c.GetStream(); Console.WriteLine("H " + c.Client.Handle.ToInt64() + " " + ((IPEndPoint)c.Client.LocalEndPoint).Port); string r = "?";
      var fine = DateTime.Now.AddSeconds(6); try { while (!s.DataAvailable && DateTime.Now < fine) { } r = s.DataAvailable ? "dati " + s.Read(new byte[100], 0, 100) : "niente"; } catch (Exception e) { r = e.GetType().Name; } c.Close(); Console.WriteLine("R " + r);
    }
  }
  static void Main(string[] a) {
    if (a.Length == 2) { Bersaglio(int.Parse(a[1])); return; }
    var l = new TcpListener(IPAddress.Loopback, 0); l.Start(); int porta = ((IPEndPoint)l.LocalEndpoint).Port;
    var i = new ProcessStartInfo(a[0], "bersaglio " + porta); i.UseShellExecute = false; i.RedirectStandardInput = i.RedirectStandardOutput = true; var p = Process.Start(i); string[] fe = p.StandardOutput.ReadLine().Split(' ');
    Console.WriteLine("un file: " + Chi(p.Handle, new IntPtr(long.Parse(fe[1])))); Console.WriteLine("un evento: " + Chi(p.Handle, new IntPtr(long.Parse(fe[2])))); Console.WriteLine("un numero che non c e: " + Chi(p.Handle, new IntPtr(99996)));
    for (int k = 0; k < 4; k++) {
      p.StandardInput.WriteLine("via"); var srv = l.AcceptTcpClient(); string[] h = p.StandardOutput.ReadLine().Split(' '); var n = new IntPtr(long.Parse(h[1])); int lp = int.Parse(h[2]); Console.WriteLine("-- giro " + k + ": porta di qua " + lp + ", di la " + porta);
      Console.WriteLine("   aperto: " + Chi(p.Handle, n)); Console.WriteLine("   ancora: " + Chi(p.Handle, n));
      if (k == 1) { var r = new Riga(); r.st = 12; r.la = r.ra = 0x0100007F; r.lp = (uint)(ushort)IPAddress.HostToNetworkOrder((short)lp); r.rp = (uint)(ushort)IPAddress.HostToNetworkOrder((short)porta); Console.WriteLine("   staccato: " + SetTcpEntry(ref r)); Thread.Sleep(300); Console.WriteLine("   dopo: " + Chi(p.Handle, n)); }
      else if (k == 2) { srv.Close(); Thread.Sleep(300); Console.WriteLine("   chiuso dall altro capo: " + Chi(p.Handle, n)); }
      else { srv.GetStream().Write(new byte[33], 0, 33); }
      Console.WriteLine("   il programma: " + p.StandardOutput.ReadLine());
    }
    p.Kill();
  }
}
