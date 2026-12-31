# prova neutra: finestre di dialogo aperte una sopra l'altra e chiuse nell'ordine sbagliato
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force risultati | Out-Null
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Linq; using System.Runtime.InteropServices; using System.Threading; using System.Windows.Forms;
public class Fin : Form { public bool Chiusa; public int Chiusure; public string Nome; public Fin(string n) { Nome = n; Text = n; Width = 300; Height = 150; } protected override void OnFormClosed(FormClosedEventArgs e) { Chiusa = true; Chiusure++; base.OnFormClosed(e); } }
public static class Prova {
  [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr h); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  static Form pr; static List<string> esiti = new List<string>(); static int male;
  static T Ui<T>(Func<T> f) { T r = default(T); pr.Invoke((MethodInvoker)delegate { r = f(); }); return r; }
  static bool Aspetta(Func<bool> f, int ms) { var t = DateTime.Now.AddMilliseconds(ms); while (DateTime.Now < t) { if (f()) return true; Thread.Sleep(20); } return f(); }
  static void Dico(string cosa, bool ok, string dati) { if (!ok) male++; esiti.Add((ok ? "BENE  " : "MALE  ") + cosa + "   " + dati); }
  static Fin Apri(string n, bool conBegin, Action fine) { Fin f = null; var pronto = new ManualResetEvent(false); new Thread(() => { MethodInvoker m = delegate { f = new Fin(n); f.Shown += (s, e) => pronto.Set(); f.ShowDialog(); if (fine != null) fine(); f.Dispose(); }; if (conBegin) pr.BeginInvoke(m); else pr.Invoke(m); }) { IsBackground = true }.Start(); pronto.WaitOne(5000); Thread.Sleep(150); return f; }
  static bool Aperta(Fin f) { return Ui(() => Application.OpenForms.Cast<Form>().Contains(f) && f.Visible); }
  static void Tutto() {
    // 1: pagamento aperto, sopra la domanda; il pagamento si chiude per primo
    bool tornato = false; var p = Apri("pagamento", true, () => tornato = true); var a = Apri("domanda", false, null);
    p.Invoke((MethodInvoker)delegate { p.Close(); }); Thread.Sleep(400); string mezzo = "pagamento ancora visibile " + Aperta(p) + ", ShowDialog tornato " + tornato + ", chiusure " + p.Chiusure;
    a.Invoke((MethodInvoker)delegate { a.Close(); }); bool ok = Aspetta(() => !Aperta(p) && !Aperta(a) && tornato, 5000);
    Dico("pagamento chiuso sotto la domanda, poi domanda chiusa: spariscono tutte e due", ok, mezzo + " | dopo: visibile " + Aperta(p) + ", tornato " + tornato + ", chiusure " + p.Chiusure);
    Dico("la finestra principale torna attiva", Aspetta(() => Ui(() => IsWindowEnabled(pr.Handle) && Form.ActiveForm == pr), 2000), "abilitata " + Ui(() => IsWindowEnabled(pr.Handle)) + " attiva " + Ui(() => Form.ActiveForm == null ? "nessuna" : Form.ActiveForm.Text));
    // 2: tre finestre, come nella partita 42035
    tornato = false; p = Apri("pagamento", true, () => tornato = true); a = Apri("domanda 1", false, null); p.Invoke((MethodInvoker)delegate { p.Close(); }); Thread.Sleep(200); var b = Apri("domanda 2", false, null);
    b.Invoke((MethodInvoker)delegate { b.Close(); }); Thread.Sleep(300); mezzo = "dopo la seconda: domanda 1 " + Aperta(a) + ", domanda 2 " + Aperta(b) + ", pagamento " + Aperta(p);
    a.Invoke((MethodInvoker)delegate { a.Close(); }); ok = Aspetta(() => !Aperta(p) && !Aperta(a) && !Aperta(b) && tornato, 5000);
    Dico("tre finestre: alla fine non ne resta nessuna", ok, mezzo + " | alla fine: finestre aperte " + Ui(() => Application.OpenForms.Count) + ", tornato " + tornato);
    Dico("la finestra principale torna attiva (tre finestre)", Aspetta(() => Ui(() => IsWindowEnabled(pr.Handle) && Form.ActiveForm == pr), 2000), "");
    // 3: la prima domanda chiusa mentre la seconda e ancora aperta sopra
    tornato = false; p = Apri("pagamento", true, () => tornato = true); a = Apri("domanda 1", false, null); b = Apri("domanda 2", false, null);
    a.Invoke((MethodInvoker)delegate { a.Close(); }); p.Invoke((MethodInvoker)delegate { p.Close(); }); Thread.Sleep(300); b.Invoke((MethodInvoker)delegate { b.Close(); });
    ok = Aspetta(() => Ui(() => Application.OpenForms.Count) == 1 && tornato, 5000); Dico("chiuse tutte dal basso verso l'alto: non resta niente", ok, "finestre aperte " + Ui(() => Application.OpenForms.Count));
    // 4: il pagamento si chiude dal suo timer (thread diverso) mentre sopra c'e la domanda
    tornato = false; p = Apri("pagamento", true, () => tornato = true); a = Apri("domanda", false, null); var tm = new System.Timers.Timer(100) { AutoReset = false }; var p2 = p; tm.Elapsed += (s, e) => p2.Invoke((MethodInvoker)delegate { p2.Close(); }); tm.Start(); Thread.Sleep(600);
    a.Invoke((MethodInvoker)delegate { a.Close(); }); ok = Aspetta(() => Ui(() => Application.OpenForms.Count) == 1 && tornato, 5000); Dico("pagamento chiuso dal timer sotto la domanda", ok, "finestre aperte " + Ui(() => Application.OpenForms.Count));
  }
  public static string[] Via() { pr = new Form { Width = 500, Height = 400, Text = "principale" }; pr.Shown += (s, e) => new Thread(() => { try { Tutto(); } catch (Exception x) { male++; esiti.Add("ERRORE " + x); } pr.BeginInvoke((MethodInvoker)delegate { pr.Close(); }); }) { IsBackground = true }.Start(); Application.Run(pr); esiti.Add("male " + male + " - .NET " + Environment.Version); return esiti.ToArray(); }
}
'@
$t = [Prova]::Via()
$t | ForEach-Object { Write-Host $_ }
$t | Set-Content risultati\finestre.txt -Encoding UTF8
if (-not ($t[-1] -like 'male 0*')) { exit 1 }
