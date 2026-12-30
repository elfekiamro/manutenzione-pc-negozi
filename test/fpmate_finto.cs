// EpsonFpMate finto: legge le cartelle da Settings.xml, guarda ogni 125 ms se c e uno scontrino, lo manda alla stampante, scrive l esito e toglie il file.
// Il file modo.txt dice come si deve comportare: normale, piano (9 secondi), muta (la stampante non risponde), ignora (non prende i file), messaggio (stampante non collegata, chiede se riprovare), errore (si chiude da solo)
using System; using System.IO; using System.Net.Sockets; using System.Threading; using System.Windows.Forms; using System.Xml;
class FpMateFinto {
  static string Voce(XmlDocument x, string n) { return x.SelectSingleNode("//" + n).InnerText; }
  static void Giro() {
    var x = new XmlDocument(); x.Load(@"C:\ProgramData\EPSON\EpsonFpMate\Settings.xml"); string da = Voce(x, "InputFolder"), a = Voce(x, "OutputFolder");
    while (true) {
      Thread.Sleep(125); string modo = "normale"; try { modo = File.ReadAllText(@"C:\Scontrini\modo.txt").Trim(); } catch { }
      if (modo == "ignora") continue; if (modo == "errore") throw new InvalidOperationException("prova");
      foreach (var f in Directory.GetFiles(da, "*.txt")) {
        if (modo == "messaggio") { MessageBox.Show("Stampante fiscale non collegata (192.168.1.60). Riprovare?", "EpsonFpMate", MessageBoxButtons.RetryCancel, MessageBoxIcon.Warning); }
        string esito = "ok";
        try {
          var testo = File.ReadAllBytes(f); var c = new TcpClient(); c.Connect(modo == "muta" ? "127.0.0.63" : modo == "piano" ? "127.0.0.61" : "127.0.0.60", 9100);
          var s = c.GetStream(); s.ReadTimeout = 80000; s.Write(testo, 0, testo.Length); s.Read(new byte[200], 0, 200); c.Close();
        } catch (Exception e) { esito = "ko " + e.Message; }
        File.WriteAllText(Path.Combine(a, Path.GetFileNameWithoutExtension(f) + ".out"), esito); File.Delete(f);
        File.AppendAllText(@"C:\ProgramData\EPSON\EpsonFpMate\EpsonFpMateLog.txt", DateTime.Now.ToString("HH:mm:ss") + " " + Path.GetFileName(f) + " " + esito + "\r\n");
      }
    }
  }
  [STAThread] static void Main() { var t = new Thread(Giro); t.IsBackground = true; t.SetApartmentState(ApartmentState.STA); t.Start(); Application.Run(); }
}
