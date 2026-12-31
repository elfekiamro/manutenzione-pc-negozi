$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Threading; using System.Windows.Forms;
public class Prova : Form {
  TableLayoutPanel t = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 3, BackColor = Color.White }; ListBox l = new ListBox { Dock = DockStyle.Fill, Font = new Font("Segoe UI", 16), BackColor = Color.White, ForeColor = Color.Black }; Button b = new Button { Text = "Termina", BackColor = Color.Red, Size = new Size(200, 80), FlatStyle = FlatStyle.Flat }; Label s = new Label { Text = "0,00", ForeColor = Color.Blue, Font = new Font("Segoe UI", 20), AutoSize = true, BackColor = Color.White };
  public static string Esito = ""; readonly bool forza; System.Windows.Forms.Timer tm = new System.Windows.Forms.Timer { Interval = 900 };
  static void Ridisegna(Control c) { c.Refresh(); foreach (Control x in c.Controls) if (x.Visible) Ridisegna(x); }
  Bitmap Foto(Rectangle r) { var m = new Bitmap(r.Width, r.Height); using (var g = Graphics.FromImage(m)) g.CopyFromScreen(r.Location, Point.Empty, r.Size); return m; }
  static int Conta(Bitmap m, Func<Color, bool> f) { int n = 0; for (int x = 0; x < m.Width; x += 2) for (int y = 0; y < m.Height; y += 2) if (f(m.GetPixel(x, y))) n++; return n; }
  public Prova(bool f) { forza = f; ClientSize = new Size(600, 500); TopMost = true; StartPosition = FormStartPosition.CenterScreen; t.RowStyles.Add(new RowStyle(SizeType.Absolute, 60)); t.RowStyles.Add(new RowStyle(SizeType.Absolute, 300)); t.RowStyles.Add(new RowStyle(SizeType.Absolute, 100)); t.Controls.Add(s, 0, 0); t.Controls.Add(l, 0, 1); t.Controls.Add(b, 0, 2); Controls.Add(t);
    tm.Tick += delegate { tm.Stop(); var rb = b.RectangleToScreen(b.ClientRectangle); var rl = l.RectangleToScreen(l.ClientRectangle);
      new Thread(() => { Thread.Sleep(1200); var a = Foto(rb); var c = Foto(rl); int rossi = Conta(a, p => p.R > 200 && p.G < 60), scuri = Conta(c, p => p.R < 90 && p.G < 90 && p.B < 90); Esito = "tasto ancora disegnato: " + (rossi > 500) + ", scritta disegnata: " + (scuri > 100) + " (" + rossi + "/" + scuri + ")"; }) { IsBackground = true }.Start();
      b.Visible = false; s.Text = "20,00"; l.Items.Add("Pagamento completo, aspettare lo scontrino."); l.Items.Add("NON chiudere TS Retail."); if (forza) Ridisegna(this); Thread.Sleep(2500); Close(); }; Shown += delegate { tm.Start(); }; }
}
'@
foreach ($f in $false, $true) { [Windows.Forms.Application]::Run((New-Object Prova $f)); "forzando il disegno = $f : $([Prova]::Esito)" }
if ([Prova]::Esito -notlike 'tasto ancora disegnato: False, scritta disegnata: True*') { exit 1 }
