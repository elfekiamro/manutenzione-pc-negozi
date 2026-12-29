using System; using System.Runtime.InteropServices; using System.Threading;
// Ogni invio e ogni ricezione dei programmi di cassa con l ora esatta: sono gli eventi di rete di Windows, gli stessi che usa "Monitoraggio risorse".
// Non dicono il contenuto, solo chi, quando e quanti byte. Se non si puo (utente non amministratore) RegNet continua con i contatori.
public static class RegEtw {
  [StructLayout(LayoutKind.Sequential)] struct Prop {
    public uint Dim, Prov; public ulong Storia; public long Ora; public Guid Id; public uint Orologio, Flag;
    public uint DimBuf, MinBuf, MaxBuf, MaxFile, Modo, Svuota, Attiva; public int Eta; public uint Num, Liberi, Persi, Scritti, PersiLog, PersiRt; public IntPtr Thread; public uint OffFile, OffNome; }
  [DllImport("advapi32.dll", CharSet = CharSet.Unicode)] static extern uint StartTraceW(out ulong h, string nome, IntPtr p);
  [DllImport("advapi32.dll", CharSet = CharSet.Unicode)] static extern uint ControlTraceW(ulong h, string nome, IntPtr p, uint cosa);
  [DllImport("advapi32.dll")] static extern uint EnableTraceEx2(ulong h, ref Guid prov, uint cosa, byte livello, ulong uno, ulong tutti, uint attesa, IntPtr par);
  [DllImport("advapi32.dll")] static extern ulong OpenTraceW(IntPtr f);
  [DllImport("advapi32.dll")] static extern uint ProcessTrace(ulong[] h, uint n, IntPtr da, IntPtr a);
  [UnmanagedFunctionPointer(CallingConvention.Winapi)] delegate void Richiamo(IntPtr r);
  public const string Nome = "Negozio rete cassa";
  public static volatile bool Attivo = false; public static uint Errore = 0;
  static Richiamo richiamo = new Richiamo(Evento); static ulong sessione = 0;
  static IntPtr Prepara() {
    int n = Marshal.SizeOf(typeof(Prop)), tot = n + 2048; IntPtr p = Marshal.AllocHGlobal(tot); for (int i = 0; i < tot; i++) Marshal.WriteByte(p, i, 0);
    var x = new Prop(); x.Dim = (uint)tot; x.Flag = 0x20000; x.Orologio = 1; x.DimBuf = 64; x.MinBuf = 4; x.MaxBuf = 32; x.Modo = 0x100; x.Svuota = 1; x.OffNome = (uint)n; x.OffFile = (uint)n + 1024;
    Marshal.StructureToPtr(x, p, false); return p;
  }
  static uint Comando(uint cosa) { IntPtr p = Prepara(); uint e = ControlTraceW(0, Nome, p, cosa); Marshal.FreeHGlobal(p); return e; }
  public static void Ferma() { Attivo = false; Comando(1); }
  public static void Svuota() { if (Attivo) Comando(3); }
  public static bool Avvia() {
    if (IntPtr.Size != 8) return false;
    Comando(1);
    IntPtr p = Prepara(); Errore = StartTraceW(out sessione, Nome, p); Marshal.FreeHGlobal(p); if (Errore != 0) return false;
    var g = new Guid("7dd42a49-5329-4832-8dfd-43d979153a88");
    Errore = EnableTraceEx2(sessione, ref g, 1, 4, 0x30, 0, 0, IntPtr.Zero); if (Errore != 0) { Ferma(); return false; }
    // EVENT_TRACE_LOGFILEW a 64 bit: nome della sessione a 8, modo a 28, funzione da chiamare a 424
    IntPtr f = Marshal.AllocHGlobal(448); for (int i = 0; i < 448; i++) Marshal.WriteByte(f, i, 0);
    Marshal.WriteIntPtr(f, 8, Marshal.StringToHGlobalUni(Nome)); Marshal.WriteInt32(f, 28, 0x10000100); Marshal.WriteIntPtr(f, 424, Marshal.GetFunctionPointerForDelegate(richiamo));
    ulong h = OpenTraceW(f); if (h == ulong.MaxValue) { Errore = 1; Ferma(); return false; }
    Attivo = true;
    var t = new Thread(() => { ProcessTrace(new ulong[] { h }, 1, IntPtr.Zero, IntPtr.Zero); Attivo = false; }); t.IsBackground = true; t.Start();
    return true;
  }
  static int Pt(IntPtr d, int o) { return (Marshal.ReadByte(d, o) << 8) | Marshal.ReadByte(d, o + 1); }
  static void Evento(IntPtr r) {
    try {
      int id = (ushort)Marshal.ReadInt16(r, 40); if (id < 10 || id > 16) return;
      if ((ushort)Marshal.ReadInt16(r, 86) < 20) return; IntPtr d = Marshal.ReadIntPtr(r, 96);
      RegNet.Evento(id, (uint)Marshal.ReadInt32(d), (uint)Marshal.ReadInt32(d, 4), (uint)Marshal.ReadInt32(d, 8), Pt(d, 16), (uint)Marshal.ReadInt32(d, 12), Pt(d, 18), DateTime.FromFileTime(Marshal.ReadInt64(r, 16)));
    } catch { }
  }
}
