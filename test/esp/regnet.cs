using System; using System.Collections.Generic; using System.Collections.Concurrent; using System.Net; using System.Net.NetworkInformation; using System.Runtime.InteropServices; using System.Text; using System.Threading;
// Rete della cassa: chi parla con chi (POS, stampante fiscale, Paypod, database), quando e quanti byte. NON legge il contenuto.
// Tiene in memoria solo gli ultimi 10 minuti: finisce in un rapporto solo se c e un problema.
public static class RegNet {
  [StructLayout(LayoutKind.Sequential)] struct Riga { public uint st, la, lp, ra, rp; }
  [DllImport("iphlpapi.dll")] static extern uint GetExtendedTcpTable(IntPtr t, ref int size, bool order, int af, int cls, uint res);
  [DllImport("iphlpapi.dll")] static extern uint SetPerTcpConnectionEStats(ref Riga r, int type, byte[] rw, uint ver, uint size, uint off);
  [DllImport("iphlpapi.dll")] static extern uint GetPerTcpConnectionEStats(ref Riga r, int type, IntPtr rw, uint rwv, uint rws, IntPtr ros, uint rosv, uint ross, byte[] rod, uint rodv, uint rods);
  [DllImport("iphlpapi.dll")] static extern int SendARP(uint ip, uint src, byte[] mac, ref int len);
  public class Coll { public uint Pid; public string Ip; public int Porta, Locale, Stato; public bool Entrata, Misura; public long Out, In; public DateTime Nato, UltOut, UltIn, Richiesta, Risposta; public int UltRisposta; internal Fatto Ult; internal uint Visto; public Coll Copia() { return (Coll)MemberwiseClone(); } }
  public class Fatto { public DateTime Da, A; public uint Pid; public string Ip; public int Porta; public long Out, In; public string Testo; }
  public class Bers { public string Nome, Ip, Mac, MacPrima; public bool HaRisposto, Giu; public int Falliti, Ms; public DateTime Dal, UltOk; }
  public static volatile HashSet<uint> Pids = new HashSet<uint>();          // programmi di cassa
  public static volatile Dictionary<string, string> Nomi = new Dictionary<string, string>();  // IP -> nome del dispositivo
  public static volatile Bers[] Bersagli = new Bers[0];
  public static volatile bool Veloce = false;
  public static volatile bool Negato = false;
  public static ConcurrentQueue<string[]> Novita = new ConcurrentQueue<string[]>();  // tipo, nome, ip, secondi, testo
  static Dictionary<int, uint> ascolto = new Dictionary<int, uint>();
  static Dictionary<string, Coll> coll = new Dictionary<string, Coll>();
  static List<Fatto> fatti = new List<Fatto>();
  static byte[] acceso = new byte[] { 1 };
  static int dim = 65536; static IntPtr buf = Marshal.AllocHGlobal(65536); static uint giro = 0;
  static int Pt(int v) { return ((v & 255) << 8) | ((v >> 8) & 255); }
  static string Ipt(uint a) { return (a & 255) + "." + ((a >> 8) & 255) + "." + ((a >> 16) & 255) + "." + (a >> 24); }
  public static void Avvia() {
    var a = new Thread(() => { while (true) { try { Passo(); } catch { } Thread.Sleep(300); } }); a.IsBackground = true; a.Start();
    var b = new Thread(Battito); b.IsBackground = true; b.Start();
  }
  static void Metti(Fatto f) { lock (fatti) { fatti.Add(f); if (fatti.Count > 3000 || (fatti.Count > 50 && fatti[0].A < DateTime.Now.AddMinutes(-12))) fatti.RemoveRange(0, fatti.Count > 3000 ? 500 : 25); } }
  static void Stato(Coll c, DateTime ora, string t) { c.Ult = null; Metti(new Fatto { Da = ora, A = ora, Pid = c.Pid, Ip = c.Ip, Porta = c.Porta, Testo = t }); }
  static void Passo() {
    DateTime ora = DateTime.Now; int size = dim;
    uint e = GetExtendedTcpTable(buf, ref size, false, 2, 5, 0);
    if (e == 122) { Marshal.FreeHGlobal(buf); dim = size + 16384; buf = Marshal.AllocHGlobal(dim); return; }
    if (e != 0) return;
    giro++;
    int n = Marshal.ReadInt32(buf); long b0 = buf.ToInt64() + 4;
    var asc = new Dictionary<int, uint>();
    for (int i = 0; i < n; i++) { var p = new IntPtr(b0 + 24L * i); if (Marshal.ReadInt32(p) == 2) asc[Pt(Marshal.ReadInt32(p, 8))] = (uint)Marshal.ReadInt32(p, 20); }
    ascolto = asc;
    var pids = Pids; var nomi = Nomi;
    lock (coll) {
      for (int i = 0; i < n; i++) {
        var p = new IntPtr(b0 + 24L * i); int st = Marshal.ReadInt32(p); if (st == 2) continue;
        var r = (Riga)Marshal.PtrToStructure(p, typeof(Riga)); uint pid = (uint)Marshal.ReadInt32(p, 20);
        bool mio = pids.Contains(pid); string ip = null;
        if (!mio) { ip = Ipt(r.ra); mio = nomi.ContainsKey(ip); if (!mio && (pid != 0 || coll.Count == 0)) continue; }
        string k = r.la + ":" + r.lp + ":" + r.ra + ":" + r.rp; Coll c;
        if (!coll.TryGetValue(k, out c)) {
          if (!mio || st == 1 || st == 11 || st == 12) continue;
          c = new Coll { Pid = pid, Ip = ip ?? Ipt(r.ra), Porta = Pt((int)r.rp), Locale = Pt((int)r.lp), Stato = st, Nato = ora };
          c.Entrata = asc.ContainsKey(c.Locale); coll[k] = c;
          Stato(c, ora, st == 3 ? "prova a collegarsi" : (c.Entrata ? "collegato (chiama lui questo PC)" : "collegato"));
        } else if (c.Stato != st) {
          string t = null;
          if (st == 5) t = "collegato"; else if (st == 8) t = "l apparecchio ha chiuso il collegamento, il programma non ancora"; else if (st >= 6 && c.Stato < 6) t = "collegamento chiuso";
          c.Stato = st; if (t != null) Stato(c, ora, t);
        }
        if (st == 11 || st == 12 || st == 1) { coll.Remove(k); continue; }
        c.Visto = giro; if (st >= 5 && st <= 8) Dati(c, ref r, ora, nomi.ContainsKey(c.Ip));
      }
      List<string> via = null;
      foreach (var kv in coll) if (kv.Value.Visto != giro) { if (via == null) via = new List<string>(); via.Add(kv.Key); }
      if (via != null) foreach (var k in via) { var c = coll[k]; if (c.Stato == 3) Stato(c, ora, "collegamento NON riuscito (nessuna risposta)"); else if (c.Stato == 5 || c.Stato == 8) Stato(c, ora, "collegamento chiuso"); coll.Remove(k); }
    }
  }
  static void Dati(Coll c, ref Riga r, DateTime ora, bool disp) {
    if (!c.Misura) { uint e = SetPerTcpConnectionEStats(ref r, 1, acceso, 0, 1, 0); if (e == 5) Negato = true; if (e != 0) return; c.Misura = true; }
    byte[] d = new byte[96]; if (GetPerTcpConnectionEStats(ref r, 1, IntPtr.Zero, 0, 0, IntPtr.Zero, 0, 0, d, 0, 96) != 0) return;
    long o = BitConverter.ToInt64(d, 0) - c.Out, i = BitConverter.ToInt64(d, 16) - c.In;
    if (o <= 0 && i <= 0) return;
    c.Out += o; c.In += i; if (o == 1 && i <= 1) return;  // un byte = solo controllo che il collegamento sia vivo
    if (o > 0) c.UltOut = ora; if (i > 0) { c.UltIn = o > 0 ? ora.AddMilliseconds(1) : ora; }
    var u = c.Ult; bool stesso = u != null && (ora - u.A).TotalSeconds <= 1.5 && (!disp || (o > 0) == (u.Out > 0) && (i > 0) == (u.In > 0));
    if (stesso) { u.A = ora; u.Out += o; u.In += i; } else { u = new Fatto { Da = ora, A = ora, Pid = c.Pid, Ip = c.Ip, Porta = c.Porta, Out = o, In = i }; c.Ult = u; Metti(u); }
    if (o >= 10) c.Richiesta = ora;
    if (u.In >= 50 && i > 0) { c.Risposta = o > 0 ? ora.AddMilliseconds(1) : ora; c.UltRisposta = (int)u.In; }
  }
  public static Coll[] Situazione() { lock (coll) { var l = new List<Coll>(); foreach (var c in coll.Values) l.Add(c.Copia()); return l.ToArray(); } }
  public static uint ChiAscolta(int porta) { uint p; return ascolto.TryGetValue(porta, out p) ? p : 0; }
  public static Fatto[] Fatti(DateTime da, DateTime a) { lock (fatti) { var l = new List<Fatto>(); foreach (var f in fatti) if (f.A >= da && f.Da <= a) l.Add(f); return l.ToArray(); } }
  static void Battito() {
    var pg = new Ping(); int g = 0;
    while (true) {
      bool dubbio = false; g++;
      foreach (var b in Bersagli) {
        int ms = -1; try { var r = pg.Send(b.Ip, 1000); if (r.Status == IPStatus.Success) ms = (int)r.RoundtripTime; } catch { }
        DateTime ora = DateTime.Now;
        if (ms >= 0) {
          if (b.Giu) { int s = (int)(ora - b.Dal).TotalSeconds; b.Giu = false; Metti(new Fatto { Da = ora, A = ora, Ip = b.Ip, Testo = "risponde di nuovo in rete (fermo da " + s + " secondi)" }); Novita.Enqueue(new string[] { "torna", b.Nome, b.Ip, s.ToString(), b.Dal.ToString("yyyy-MM-dd HH:mm:ss") }); }
          b.HaRisposto = true; b.Falliti = 0; b.Ms = ms; b.UltOk = ora;
          if (g % 6 == 1) Mac(b, ora);
        } else if (b.HaRisposto) {
          b.Falliti++; if (b.Falliti == 1) b.Dal = ora;
          if (b.Falliti == 3 && !b.Giu) { b.Giu = true; Metti(new Fatto { Da = b.Dal, A = b.Dal, Ip = b.Ip, Testo = "NON RISPONDE piu in rete (ping)" }); Novita.Enqueue(new string[] { "giu", b.Nome, b.Ip, "0", b.Dal.ToString("yyyy-MM-dd HH:mm:ss") }); }
          if (!b.Giu) dubbio = true;
        }
      }
      Thread.Sleep(Veloce || dubbio ? 1000 : 10000);
    }
  }
  static void Mac(Bers b, DateTime ora) {
    IPAddress a; if (!IPAddress.TryParse(b.Ip, out a)) return;
    byte[] m = new byte[8]; int len = 6; if (SendARP(BitConverter.ToUInt32(a.GetAddressBytes(), 0), 0, m, ref len) != 0 || len < 6) return;
    string s = BitConverter.ToString(m, 0, 6); if (s == "00-00-00-00-00-00") return;
    if (b.Mac != null && b.Mac != s) { b.MacPrima = b.Mac; Metti(new Fatto { Da = ora, A = ora, Ip = b.Ip, Testo = "a questo indirizzo adesso risponde un ALTRO apparecchio (scheda " + s + ", prima " + b.Mac + ")" }); Novita.Enqueue(new string[] { "mac", b.Nome, b.Ip, "0", b.Mac + " -> " + s }); }
    b.Mac = s;
  }
}
