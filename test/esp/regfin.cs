using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
// Finestre del programma di cassa: quali sono aperte, testo dei messaggi, se la finestra risponde
public static class RegFin {
  delegate bool Enu(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(Enu p, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, Enu p, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsHungAppWindow(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint c);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", EntryPoint = "GetWindowLongW")] static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "SendMessageTimeoutW")] static extern IntPtr ChiediTesto(IntPtr h, uint m, IntPtr w, StringBuilder l, uint f, uint ms, out IntPtr r);
  [DllImport("user32.dll", EntryPoint = "SendMessageTimeoutW")] static extern IntPtr Manda(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint ms, out IntPtr r);
  [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  public class Fin { public IntPtr H; public uint Pid; public string Titolo, Classe; public int X, Y, L, A; public bool Abilitata, Figlia; }
  public static bool InChiusura() { return GetSystemMetrics(0x2000) != 0; }   // Windows si sta spegnendo
  public static bool Touch() { int d = GetSystemMetrics(94); return (d & 0x80) != 0 && (d & 0x03) != 0; }
  public static bool NonRisponde(IntPtr h) { return IsHungAppWindow(h); }
  public static bool Risponde(IntPtr h, uint ms) { IntPtr r; return Manda(h, 0, IntPtr.Zero, IntPtr.Zero, 2, ms, out r) != IntPtr.Zero; }
  static string Cl(IntPtr h) { var b = new StringBuilder(200); GetClassName(h, b, 200); return b.ToString(); }
  static string Ti(IntPtr h) { var b = new StringBuilder(300); GetWindowText(h, b, 300); return b.ToString(); }
  static Fin Leggi(IntPtr h, uint pid) { RECT r; GetWindowRect(h, out r); return new Fin { H = h, Pid = pid, Titolo = Ti(h), Classe = Cl(h), X = r.L, Y = r.T, L = r.R - r.L, A = r.B - r.T, Abilitata = IsWindowEnabled(h), Figlia = GetWindow(h, 4) != IntPtr.Zero }; }
  // tutte le finestre visibili dei programmi indicati (un solo giro)
  public static Fin[] Elenco(HashSet<uint> pids) {
    var l = new List<Fin>();
    EnumWindows((h, x) => { uint p; GetWindowThreadProcessId(h, out p); if (pids.Contains(p) && IsWindowVisible(h)) { var f = Leggi(h, p); if (f.L > 0 && f.A > 0) l.Add(f); } return true; }, IntPtr.Zero);
    return l.ToArray();
  }
  public static Fin Una(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return Leggi(h, p); }
  // finestra principale di ogni programma (come fa .NET, ma con un giro solo)
  public static Dictionary<uint, IntPtr> Principali() {
    var d = new Dictionary<uint, IntPtr>();
    EnumWindows((h, x) => { if (IsWindowVisible(h) && GetWindow(h, 4) == IntPtr.Zero) { uint p; GetWindowThreadProcessId(h, out p); if (!d.ContainsKey(p)) d[p] = h; } return true; }, IntPtr.Zero);
    return d;
  }
  // testo di un messaggio: scritte della finestra (mai le caselle password), poi i pulsanti tra [ ]
  public static string Testo(IntPtr h, int maxMs) {
    var testi = new List<string>(); var puls = new List<string>(); DateTime fine = DateTime.Now.AddMilliseconds(maxMs);
    EnumChildWindows(h, (c, x) => {
      if (DateTime.Now > fine || testi.Count > 60) return false;
      if (!IsWindowVisible(c)) return true;
      string cl = Cl(c).ToLower(); bool ed = cl.Contains("edit") || cl.Contains("memo");
      if (cl.Contains("edit") && (GetWindowLong(c, -16) & 0x20) != 0) return true;
      var b = new StringBuilder(4000); IntPtr r; ChiediTesto(c, 13, new IntPtr(4000), b, 2, 200, out r);
      string t = b.ToString().Replace("\r", " ").Replace("\n", " ").Trim(); if (t.Length == 0) return true;
      if (cl.Contains("button") && !cl.Contains("groupbox")) { if (puls.Count < 8 && t.Length < 40) puls.Add("[" + t.Replace("&", "") + "]"); }
      else if (!testi.Contains(t)) testi.Add(ed && t.Length > 1500 ? t.Substring(0, 1500) : t);
      return true;
    }, IntPtr.Zero);
    string s = string.Join(" | ", testi.ToArray()); if (s.Length > 2500) s = s.Substring(0, 2500);
    return s + (puls.Count > 0 ? "  " + string.Join(" ", puls.ToArray()) : "");
  }
}
