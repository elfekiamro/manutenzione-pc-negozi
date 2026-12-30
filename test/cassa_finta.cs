// Cassa finta per i test del registratore: ogni pulsante fa un guaio diverso
using System; using System.Drawing; using System.Net.Sockets; using System.Runtime.InteropServices; using System.Threading; using System.Windows.Forms;
class Cassa : Form {
  [DllImport("kernel32.dll")] static extern void RaiseException(uint c, uint f, uint n, IntPtr a);
  TextBox t = new TextBox(); int riga = 0; static int sec = 20; static bool lenta = false, conFile = false, pos17 = false; bool chiudePiano = false;
  Label cifre = new Label(), orologio = new Label(); System.Windows.Forms.Timer ogni = new System.Windows.Forms.Timer(), dopo = new System.Windows.Forms.Timer(); int tasti = 0, articoli = 0;
  void P(string nome, Action a) {
    var b = new Button(); b.Text = nome; b.Name = nome; b.SetBounds(20 + 260 * (riga % 3), 60 + 75 * (riga / 3), 250, 65); riga++;
    b.Click += (s, e) => a(); Controls.Add(b);
  }
  // parla con il POS come fa il protocollo 17: richiesta, "ricevuto", esito, poi conferma. Tutto nel thread della finestra: intanto la finestra e bloccata
  bool Pos(string ip, int maxSec) {
    var c = new TcpClient(); c.Connect(ip, 1024); var s = c.GetStream(); s.ReadTimeout = maxSec * 1000; s.Write(new byte[62], 0, 62);
    var b = new byte[2000]; try { while (true) { int n = s.Read(b, 0, 2000); if (n == 0) return false; if (n >= 40) { s.Write(new byte[] { 6, 3, 122 }, 0, 3); c.Close(); return true; } } } catch { c.Close(); return false; }
  }
  // un POS che manda anche gli avvisi da 22 byte, come i POS italiani. legge = false: non guarda mai se e arrivato qualcosa
  static bool Pos17(string ip, int maxSec, bool legge, bool ignora = false) {
    var c = new TcpClient(); c.Connect(ip, 1470); var s = c.GetStream(); s.ReadTimeout = maxSec * 1000; s.Write(new byte[170], 0, 170);
    if (!legge) { Thread.Sleep(maxSec * 1000); c.Close(); return false; }
    var b = new byte[2000]; try { while (true) { int n = s.Read(b, 0, 2000); if (n == 0) return false; if (n >= 70 && !ignora) { s.Write(new byte[] { 6, 3, 122 }, 0, 3); c.Close(); return true; } } } catch { c.Close(); return false; }
  }
  // come fanno certi programmi: ogni secondo e mezzo guarda se e arrivato qualcosa, fino a un tempo massimo. Se il collegamento cade non se ne accorge
  static void Pos17Tempo(string ip, int maxSec) {
    var c = new TcpClient(); c.Connect(ip, 1470); var s = c.GetStream(); s.Write(new byte[170], 0, 170); var b = new byte[2000]; var f = DateTime.Now.AddSeconds(maxSec);
    while (DateTime.Now < f) { try { if (s.DataAvailable) { int n = s.Read(b, 0, 2000); if (n >= 70) { s.Write(new byte[] { 6, 3, 122 }, 0, 3); break; } } } catch { } Thread.Sleep(1500); } c.Close();
  }
  // come la parte POS di TS Retail 6.2 (funzione waitAnswer, vista ferma a Torino il 30/12/2026): chiede di continuo se e arrivato qualcosa, senza pause e senza un tempo massimo. Se il collegamento cade non se ne accorge
  [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.NoInlining)] static void waitAnswer(NetworkStream s, bool sordo) { while (true) { try { while (!s.DataAvailable) { } return; } catch { if (!sordo) throw; } } }
  // il registro che la parte POS di TS Retail scrive se glielo chiedono (ENABLE_LOG_FILE=true): ogni risposta e una riga lunga piena di zeri
  static void Registro(string r) { try { System.IO.File.AppendAllText(@"C:\TeamSystem Software\Retail 6.2\FrontEnd\POSConfig\POSLogFile" + DateTime.Now.ToString("ddMMyyyy") + ".txt", r + "\r\n"); } catch { } }
  static bool Pos17Ciclo(string ip, bool sordo, bool registro = false) {
    var c = new TcpClient(); c.Connect(ip, 1470);
    try { var s = c.GetStream(); s.Write(new byte[170], 0, 170); if (registro) Registro("Invio richiesta di pagamento euro --> 56,49\r\nAttesa carta\r\nPayment Request -> ACK received."); var b = new byte[2000]; while (true) { waitAnswer(s, sordo); int n = s.Read(b, 0, 2000); if (registro) { Thread.Sleep(1500); Registro("Answer String: " + (n < 100 ? "OPERAZIONE IN CORSO" : "\u0002" + "025987860V00000512345******0000CLI1234563641600200000000070000270000409000000056490" + new string('\0', 24) + "0000000000\u0003_") + new string('\0', 1900)); } if (n >= 70 && n < 100) { s.Write(new byte[] { 6, 3, 122 }, 0, 3); return true; } } } finally { c.Close(); }   // (120 byte = esito con il cambio valuta: non lo riconosce)
  }
  // come comincia la parte POS di TS Retail 6.2: manda l importo, aspetta THREAD_SLEEP, e se il "ricevuto" non e ancora arrivato chiude e torna alla vendita senza dire niente
  static bool Pos17Fretta(string ip, int sonno) {
    var c = new TcpClient(); c.Connect(ip, 1470);
    try { var s = c.GetStream(); s.Write(new byte[170], 0, 170); Thread.Sleep(sonno); if (!s.DataAvailable || s.ReadByte() != 6) return false; s.Read(new byte[2], 0, 2); var b = new byte[2000]; while (true) { waitAnswer(s, false); if (s.Read(b, 0, 2000) >= 70) { s.Write(new byte[] { 6, 3, 122 }, 0, 3); return true; } } } finally { c.Close(); }
  }
  void Stampa(string ip = "127.0.0.60") { var c = new TcpClient(); c.Connect(ip, 9100); var s = c.GetStream(); s.Write(new byte[210], 0, 210); s.Read(new byte[200], 0, 200); c.Close(); }
  // lo scontrino passa da EpsonFpMate: lascio un file nella sua cartella e aspetto l esito (al massimo sec + 5 secondi), sempre nel thread della finestra
  static void Lascia(string nome) { System.IO.File.WriteAllText(@"C:\Scontrini\IN\" + nome + ".tmp", "printRecItem 1 Prova 12,50 " + new string('x', 180)); System.IO.File.Move(@"C:\Scontrini\IN\" + nome + ".tmp", @"C:\Scontrini\IN\" + nome + ".txt"); }
  static bool ConFile() {
    string nome = "sco" + DateTime.Now.ToString("HHmmssff"), out1 = @"C:\Scontrini\OUT\" + nome + ".out"; Lascia(nome);
    var f = DateTime.Now.AddSeconds(sec + 5); while (DateTime.Now < f) { if (System.IO.File.Exists(out1)) { Thread.Sleep(50); System.IO.File.Delete(out1); return true; } Thread.Sleep(100); } return false;
  }
  Cassa() {
    Text = "Cassa finta - vendita"; Width = 830; Height = 700; StartPosition = FormStartPosition.CenterScreen; TopMost = true;
    t.SetBounds(20, 20, 400, 25); Controls.Add(t); t.TextChanged += (s, e) => { try { System.IO.File.WriteAllText(@"C:\Windows\Temp\casella.txt", t.Text); } catch { } };   // (cosi le prove sanno che cosa c e scritto)
    // cambiamenti piccoli: orologio con i secondi, numeri scritti con il dito, codice a barre che compare dopo un secondo e mezzo
    cifre.SetBounds(440, 22, 210, 20); Controls.Add(cifre); orologio.SetBounds(700, 22, 100, 20); Controls.Add(orologio);
    ogni.Interval = 1000; ogni.Tick += (s, e) => orologio.Text = DateTime.Now.ToString("HH:mm:ss"); ogni.Start();
    dopo.Interval = 1500; dopo.Tick += (s, e) => { dopo.Stop(); articoli++; cifre.Text = "art " + articoli; };
    KeyPreview = true; KeyPress += (s, e) => { if (t.Focused || e.KeyChar < '0' || e.KeyChar > '9') return; e.Handled = true; tasti++; if (tasti % 13 == 0) dopo.Start(); };
    FormClosing += (s, e) => { if (chiudePiano) Thread.Sleep(9000); };
    // in sottofondo chiede di continuo lo stato a Paypod e stampante, anche quando va tutto bene e anche quando la finestra e bloccata
    foreach (var x in new[] { new { Ip = "127.0.0.71", Porta = 8080, Ogni = 1000 }, new { Ip = "127.0.0.62", Porta = 9100, Ogni = 2000 } }) {
      var y = x; var th = new Thread(() => { while (true) { try { using (var c = new TcpClient()) { c.Connect(y.Ip, y.Porta); var s = c.GetStream(); s.ReadTimeout = 5000; while (true) { s.Write(new byte[40], 0, 40); if (s.Read(new byte[500], 0, 500) == 0) break; Thread.Sleep(y.Ogni); } } } catch { } Thread.Sleep(2000); } }); th.IsBackground = true; th.Start();
    }
    if (conFile) {
      P("Carta", () => { if (Pos("127.0.0.50", 60)) ConFile(); t.Text = "carta " + DateTime.Now.Ticks; });
      P("Contanti", () => { ConFile(); t.Text = "contanti " + DateTime.Now.Ticks; });
      P("Carta e poi ferma", () => { if (Pos("127.0.0.50", 60)) ConFile(); Thread.Sleep(sec * 1000); t.Text = "ripartita " + DateTime.Now.Ticks; });
      P("Carta senza scontrino", () => { Pos("127.0.0.50", 60); Thread.Sleep(sec * 1000); t.Text = "ripartita " + DateTime.Now.Ticks; });
      P("Lascia e va avanti", () => { Lascia("solo" + DateTime.Now.ToString("HHmmssff")); t.Text = "lasciato " + DateTime.Now.Ticks; });
      return;
    }
    if (pos17) {
      P("POS17 normale", () => { if (Pos17("127.0.0.52", 60, true)) Stampa(); t.Text = "pagato " + DateTime.Now.Ticks; });
      P("POS17 perso", () => { Pos17("127.0.0.53", sec, true); t.Text = "senza esito " + DateTime.Now.Ticks; });
      P("POS17 con tempo", () => { Pos17Tempo("127.0.0.54", 45); t.Text = "tempo finito " + DateTime.Now.Ticks; });
      P("POS17 ciclo", () => { try { Pos17Ciclo("127.0.0.54", false); } catch (Exception e) { var x = e as SocketException; t.Text = "errore POS " + (x != null ? x.ErrorCode.ToString() : e.GetType().Name); } });
      P("POS17 ciclo buono", () => { try { if (Pos17Ciclo("127.0.0.52", false)) { Stampa(); t.Text = "pagato " + DateTime.Now.Ticks; } } catch (Exception e) { t.Text = "errore POS buono " + e.GetType().Name; } });
      P("POS17 ciclo lento", () => { try { if (Pos17Ciclo("127.0.0.56", false)) { Stampa(); t.Text = "pagato " + DateTime.Now.Ticks; } } catch (Exception e) { t.Text = "errore POS lento " + e.GetType().Name; } });
      P("POS17 fretta", () => { var q = System.IO.File.ReadAllText(@"C:\finto_pos.txt").Trim().Split('|'); if (Pos17Fretta(q[0], q.Length > 1 ? int.Parse(q[1]) : 1500)) { Stampa(); t.Text = "pagato " + DateTime.Now.Ticks; } else t.Text = "torna alla vendita " + DateTime.Now.Ticks; });
      P("POS17 ciclo valuta", () => { try { Pos17Ciclo("127.0.0.55", false, true); } catch (Exception e) { var x = e as SocketException; t.Text = "errore POS " + (x != null ? x.ErrorCode.ToString() : e.GetType().Name); } });
      P("POS17 ciclo sordo", () => { Pos17Ciclo("127.0.0.54", true); });
      P("POS17 ciclo imprevisto", () => { Pos17Ciclo("127.0.0.54", false); });
      P("POS17 non legge", () => { Pos17("127.0.0.52", sec, false); t.Text = "non letto " + DateTime.Now.Ticks; });
      P("POS17 ok e poi ferma", () => { Pos17("127.0.0.52", 60, true); Thread.Sleep(sec * 1000); t.Text = "ripartita " + DateTime.Now.Ticks; });
      P("Cifra", () => { cifre.Text = cifre.Text.Length > 18 ? "7" : cifre.Text + "7"; });
      P("POS17 ignora l esito", () => { Pos17("127.0.0.52", sec, true, true); t.Text = "errore di rete " + DateTime.Now.Ticks; });
      P("POS17 perso e poi ferma", () => { Pos17("127.0.0.53", sec, true); Thread.Sleep(sec * 1000); t.Text = "ripartita " + DateTime.Now.Ticks; });
      return;
    }
    Shown += (s, e) => { if (lenta) BeginInvoke((Action)(() => Thread.Sleep(12000))); };
    P("Paga normale", () => { if (Pos("127.0.0.50", 60)) { Stampa(); t.Text = "pagato " + DateTime.Now.Ticks; BackColor = Color.LightGreen; } });
    P("Paga e si blocca", () => { Pos("127.0.0.50", 60); Thread.Sleep(sec * 1000); t.Text = "ripartita"; BackColor = Color.LightBlue; });
    P("POS muto", () => { Pos("127.0.0.51", sec + 10); t.Text = "pos muto"; });
    P("POS spento", () => { try { Pos("192.0.2.10", 5); } catch { } t.Text = "pos spento"; });
    P("Blocco interno", () => { Thread.Sleep(sec * 1000); t.Text = "ok"; });
    P("Ciclo", () => { var f = DateTime.Now.AddSeconds(sec); double z = 0; while (DateTime.Now < f) for (int i = 1; i < 300000; i++) z += 1.0 / i; t.Text = z > 0 ? "ok" : ""; });
    P("Viva ma ferma", () => { Enabled = false; var f = DateTime.Now.AddSeconds(sec + 20); while (DateTime.Now < f) { Application.DoEvents(); Thread.Sleep(50); } Enabled = true; BackColor = Color.LightYellow; t.Text = "ok"; });
    P("Errore POS", () => { MessageBox.Show("Errore di comunicazione con il POS (timeout)", "TS Retail", MessageBoxButtons.OK, MessageBoxIcon.Error); });
    P("Articolo sconosciuto", () => { MessageBox.Show("Articolo non trovato: codice non valido 8001234567890", "TS Retail"); });
    P("Messaggio disegnato", () => {
      var f = new Form(); f.Text = "Avviso"; f.Width = 620; f.Height = 220; f.StartPosition = FormStartPosition.CenterParent; f.BackColor = Color.White; f.TopMost = true;
      f.Paint += (s, e) => { e.Graphics.DrawString("Errore stampante fiscale: coperchio aperto", new Font("Segoe UI", 18), Brushes.Black, 20, 50); }; f.Owner = this; f.ShowDialog(this);
    });
    P("Domanda nascosta", () => {
      var f = new Form(); f.Text = "Conferma chiusura cassa"; f.Width = 300; f.Height = 160; f.StartPosition = FormStartPosition.Manual; f.Location = new Point(0, 0); var l = new Label(); l.Text = "Vuoi chiudere la cassa?"; l.AutoSize = true; l.SetBounds(10, 10, 250, 30); f.Controls.Add(l);
      var b = new Button(); b.Text = "Si"; b.DialogResult = DialogResult.OK; b.SetBounds(10, 60, 80, 30); f.Controls.Add(b); f.ShowDialog(this);
    });
    P("Stampa e si blocca", () => { if (Pos("127.0.0.50", 60)) { Stampa(); Thread.Sleep(sec * 1000); t.Text = "ripartita"; } });
    P("Paypod lento", () => { using (var c = new TcpClient()) { c.Connect("127.0.0.70", 8080); var s = c.GetStream(); for (int i = 0; i < 24; i++) { s.Write(new byte[120], 0, 120); s.Read(new byte[500], 0, 500); Thread.Sleep(500); } } t.Text = "paypod ok"; BackColor = Color.LightPink; });
    P("Va in errore", () => { throw new InvalidOperationException("Riferimento a un oggetto non impostato (prova)"); });
    P("Esce con codice 3", () => { Environment.Exit(3); });
    P("Cifra", () => { cifre.Text = cifre.Text.StartsWith("art") || cifre.Text.Length > 18 ? "7" : cifre.Text + "7"; });
    P("Ferma poi bloccata", () => { Enabled = false; var f = DateTime.Now.AddSeconds(38); while (DateTime.Now < f) { Application.DoEvents(); Thread.Sleep(50); } Thread.Sleep(14000); Enabled = true; BackColor = Color.Khaki; t.Text = "ok"; });
    P("Paga e stampa piano", () => { if (Pos("127.0.0.50", 60)) { Stampa("127.0.0.61"); t.Text = "pagato e stampato " + DateTime.Now.Ticks; } });
    P("Contanti", () => { Stampa("127.0.0.61"); t.Text = "contanti " + DateTime.Now.Ticks; });
    P("Chiude piano", () => { chiudePiano = true; Close(); });
    P("Chiusa da Windows", () => { Thread.Sleep(9000); Environment.Exit(unchecked((int)0xCFFFFFFF)); });
    // un database che accetta il collegamento e poi non risponde piu, senza passare dalla rete (come SQL sullo stesso PC)
    P("Database fermo", () => {
      var tubo = new System.IO.Pipes.NamedPipeServerStream("dbfinto", System.IO.Pipes.PipeDirection.InOut, 9, System.IO.Pipes.PipeTransmissionMode.Byte, System.IO.Pipes.PipeOptions.Asynchronous, 8192, 8192); tubo.BeginWaitForConnection(x => { }, null);
      try { using (var c = new System.Data.SqlClient.SqlConnection(@"Server=np:\\.\pipe\dbfinto;Database=x;Integrated Security=true;Connect Timeout=" + sec)) c.Open(); } catch { } tubo.Dispose(); t.Text = "database ok " + DateTime.Now.Ticks;
    });
    // la casella in alto diventa una password e ci si scrive toccando i pulsanti
    P("Password", () => { t.UseSystemPasswordChar = !t.UseSystemPasswordChar; t.Focus(); });
  }
  // come i programmi fatti in Delphi: una finestra visibile di 0 x 0 punti possiede quella vera; e il display del cliente sta in un altro thread, sempre sopra
  static Form display;
  static void ComeDelphi() {
    var th = new Thread(() => {
      display = new Form(); display.Text = "Display cliente"; display.FormBorderStyle = FormBorderStyle.None; display.StartPosition = FormStartPosition.Manual; display.SetBounds(0, 0, 160, 120); display.TopMost = true; display.ShowInTaskbar = false; display.BackColor = Color.Black;
      Application.Run(display); }); th.IsBackground = true; th.SetApartmentState(ApartmentState.STA); th.Start();
    var app = new Form(); app.Text = "TApplication"; app.FormBorderStyle = FormBorderStyle.None; app.ShowInTaskbar = false; app.StartPosition = FormStartPosition.Manual; app.MinimumSize = Size.Empty; app.SetBounds(300, 300, 0, 0); app.Show(); app.Size = new Size(0, 0);
    var c = new Cassa(); c.P("Display bloccato", () => { display.BeginInvoke((Action)(() => Thread.Sleep(12000))); }); c.FormClosed += (s, e) => Application.Exit(); c.Show(app); Application.Run();
  }
  [STAThread] static void Main(string[] a) {
    if (a.Length > 0) sec = int.Parse(a[0]); lenta = a.Length > 1 && a[1] == "lenta"; conFile = a.Length > 1 && a[1] == "file"; pos17 = a.Length > 1 && a[1] == "pos17";
    Application.SetUnhandledExceptionMode(UnhandledExceptionMode.ThrowException);
    Application.EnableVisualStyles(); if (a.Length > 1 && a[1] == "delphi") ComeDelphi(); else Application.Run(new Cassa());
  }
}
