# Esperimenti 2: rete (byte del POS), finestre, eventi SQL su LocalDB
$ErrorActionPreference = 'Continue'
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
$qui = Join-Path (Get-Location).Path 'test\esp'
Add-Type -TypeDefinition (Get-Content "$qui\regnet.cs" -Raw)
Add-Type -TypeDefinition (Get-Content "$qui\regfin.cs" -Raw)

Titolo '1) rete: POS finto su 127.0.0.50 (ACK subito, esito dopo 6 s, poi chiude)'
$pos = {
    param($ip, $porta, $sec)
    $l = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Parse($ip), $porta); $l.Start()
    while ($true) {
        $c = $l.AcceptTcpClient(); $s = $c.GetStream(); $b = New-Object byte[] 1000
        $n = $s.Read($b, 0, 1000); $s.Write([byte[]](6, 3, 0x7A), 0, 3)
        Start-Sleep $sec; $r = New-Object byte[] 152; $s.Write($r, 0, 152); $n = $s.Read($b, 0, 1000); Start-Sleep 1; $c.Close()
    }
}
$mio = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress
Write-Host ('   IP di questo PC: ' + $mio)
foreach ($x in @('127.0.0.50', 1024), @($mio, 1025)) { $ps = [powershell]::Create().AddScript($pos).AddArgument($x[0]).AddArgument($x[1]).AddArgument(6); [void]$ps.BeginInvoke() }
$nomi = New-Object 'System.Collections.Generic.Dictionary[string,string]'; $nomi['127.0.0.50'] = 'POS finto'; $nomi[$mio] = 'POS su IP vero'; $nomi['192.0.2.10'] = 'POS spento'
[RegNet]::Nomi = $nomi
$pids = New-Object 'System.Collections.Generic.HashSet[uint32]'; [void]$pids.Add([uint32]$PID); [RegNet]::Pids = $pids
$b1 = New-Object RegNet+Bers; $b1.Nome = 'POS finto'; $b1.Ip = '127.0.0.50'; $b2 = New-Object RegNet+Bers; $b2.Nome = 'POS spento'; $b2.Ip = '192.0.2.10'
$gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Select-Object -First 1).NextHop; $b3 = New-Object RegNet+Bers; $b3.Nome = 'router'; $b3.Ip = $gw
[RegNet]::Bersagli = @($b1, $b2, $b3)
[RegNet]::Avvia(); Start-Sleep 2
foreach ($x in @('127.0.0.50', 1024), @($mio, 1025)) {
    $c = New-Object System.Net.Sockets.TcpClient($x[0], $x[1]); $s = $c.GetStream(); $r = New-Object byte[] 62; $s.Write($r, 0, 62)
    Start-Sleep 3
    foreach ($q in [RegNet]::Situazione()) { Write-Host ('   dopo 3 s: ' + $q.Ip + ':' + $q.Porta + ' stato ' + $q.Stato + ' out ' + $q.Out + ' in ' + $q.In + ' richiesta ' + $q.Richiesta.ToString('HH:mm:ss.f') + ' risposta ' + $q.Risposta.ToString('HH:mm:ss.f') + ' IN ATTESA ' + ($q.Richiesta -gt $q.Risposta)) }
    $b = New-Object byte[] 1000; $n = $s.Read($b, 0, 1000); $n = $s.Read($b, 0, 1000); $s.Write([byte[]](6, 3, 0x7A), 0, 3); Start-Sleep 3
    foreach ($q in [RegNet]::Situazione()) { Write-Host ('   dopo la risposta: ' + $q.Ip + ':' + $q.Porta + ' stato ' + $q.Stato + ' out ' + $q.Out + ' in ' + $q.In + ' IN ATTESA ' + ($q.Richiesta -gt $q.Risposta) + ' ultima risposta ' + $q.UltRisposta) }
    $c.Close()
}
$c = New-Object System.Net.Sockets.TcpClient; $a = $c.BeginConnect('192.0.2.10', 1024, $null, $null); Start-Sleep 4
foreach ($q in [RegNet]::Situazione()) { Write-Host ('   POS spento: ' + $q.Ip + ':' + $q.Porta + ' stato ' + $q.Stato) }
$c.Close(); Start-Sleep 2
Write-Host ('   negato (serve admin): ' + [RegNet]::Negato)
foreach ($f in [RegNet]::Fatti((Get-Date).AddMinutes(-5), (Get-Date))) { Write-Host ('     ' + $f.Da.ToString('HH:mm:ss.f') + ' - ' + $f.A.ToString('HH:mm:ss.f') + ' ' + $f.Ip + ':' + $f.Porta + ' ' + $f.Testo + ' out ' + $f.Out + ' in ' + $f.In) }
foreach ($b in [RegNet]::Bersagli) { Write-Host ('   ping ' + $b.Nome + ' ' + $b.Ip + ': risposto ' + $b.HaRisposto + ' ' + $b.Ms + ' ms, MAC ' + $b.Mac) }

Titolo '2) finestre: MessageBox, WinForms, WPF'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, PresentationFramework
$pr = @{
    mb = 'Add-Type -AssemblyName System.Windows.Forms; [void][System.Windows.Forms.MessageBox]::Show("Errore di comunicazione con il POS (timeout)", "TS Retail", "OK", "Error")'
    wf = 'Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.Form; $f.Text = "Attenzione"; $l = New-Object System.Windows.Forms.Label; $l.Text = "Impossibile collegarsi alla stampante fiscale"; $l.AutoSize = $true; $l.Left = 20; $l.Top = 20; $f.Controls.Add($l); $p = New-Object System.Windows.Forms.TextBox; $p.UseSystemPasswordChar = $true; $p.Text = "segretissima"; $p.Top = 60; $f.Controls.Add($p); $b = New-Object System.Windows.Forms.Button; $b.Text = "&Riprova"; $b.Top = 100; $f.Controls.Add($b); [void]$f.ShowDialog()'
    wpf = 'Add-Type -AssemblyName PresentationFramework; $w = New-Object System.Windows.Window; $w.Title = "Errore"; $w.Width = 600; $w.Height = 250; $t = New-Object System.Windows.Controls.TextBlock; $t.Text = "Errore: transazione annullata dal terminale"; $t.FontSize = 22; $w.Content = $t; [void]$w.ShowDialog()'
}
foreach ($k in 'mb', 'wf', 'wpf') {
    $f = "$env:TEMP\fin_$k.ps1"; Set-Content $f $pr[$k]
    $p = Start-Process powershell.exe -ArgumentList '-NoProfile', '-Sta', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Minimized', '-File', $f -PassThru; Start-Sleep 8
    $h = New-Object 'System.Collections.Generic.HashSet[uint32]'; [void]$h.Add([uint32]$p.Id)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    foreach ($w in [RegFin]::Elenco($h)) { Write-Host ('   ' + $k + ': classe ' + $w.Classe + ' titolo "' + $w.Titolo + '" ' + $w.L + 'x' + $w.A + ' figlia ' + $w.Figlia + ' testo: ' + [RegFin]::Testo($w.H, 1000)) }
    Write-Host ('   ms ' + $sw.ElapsedMilliseconds + ', finestra principale ' + [RegFin]::Principali()[[uint32]$p.Id])
    Stop-Process -Id $p.Id -Force
}
$sw = [Diagnostics.Stopwatch]::StartNew(); foreach ($i in 1..50) { $null = [RegFin]::Principali() }; Write-Host ('   Principali: ' + $sw.ElapsedMilliseconds / 50 + ' ms a giro')
$sw.Restart(); foreach ($i in 1..10) { $null = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 }) }; Write-Host ('   Get-Process con MainWindowHandle: ' + $sw.ElapsedMilliseconds / 10 + ' ms a giro')
$sw.Restart(); foreach ($i in 1..10) { $null = @(Get-Process) }; Write-Host ('   Get-Process da solo: ' + $sw.ElapsedMilliseconds / 10 + ' ms a giro')

Titolo '3) eventi SQL (LocalDB)'
$ErrorActionPreference = 'Continue'
function SqlValore($cn, $q) { $c = $cn.CreateCommand(); $c.CommandTimeout = 0; $c.CommandText = $q; return $c.ExecuteScalar() }
function SqlEsegui($cn, $q, $timeout) { $c = $cn.CreateCommand(); $c.CommandTimeout = 0; if ($timeout) { $c.CommandTimeout = $timeout }; $c.CommandText = $q; [void]$c.ExecuteNonQuery() }
function SqlRighe($cn, $q) { $c = $cn.CreateCommand(); $c.CommandTimeout = 0; $c.CommandText = $q; $out = New-Object System.Collections.ArrayList; $rd = $c.ExecuteReader(); try { while ($rd.Read()) { $r = New-Object object[] $rd.FieldCount; [void]$rd.GetValues($r); [void]$out.Add($r) } } finally { $rd.Close() }; return , ($out.ToArray()) }
. "$qui\sqlprob.ps1"
& SqlLocalDB.exe create prova -s | Write-Host
function Apri($app, $pc) { $cn = New-Object System.Data.SqlClient.SqlConnection ('Server=(localdb)\prova;Integrated Security=True;Connect Timeout=60;Application Name=' + $app + ';Workstation ID=' + $pc); $cn.Open(); $cn }
$noi = Apri 'Manutenzione negozi' $env:COMPUTERNAME
Write-Host ('   versione ' + (SqlValore $noi 'SELECT @@VERSION').Split("`n")[0])
$t0 = Get-Date
Write-Host ('   accendi: ' + (AccendiProblemiSql $noi))
Write-Host ('   accendi di nuovo: ' + (AccendiProblemiSql $noi) + ' in ' + [int]((Get-Date) - $t0).TotalMilliseconds + ' ms')
SqlEsegui $noi "CREATE TABLE tempdb.dbo.scontrini(id int primary key, tot money); INSERT tempdb.dbo.scontrini VALUES (1, 10), (2, 20)"
$c1 = Apri 'TS Retail' 'CASSA-1'; $c2 = Apri 'TS Retail' 'CASSA-2'
SqlEsegui $c1 'BEGIN TRAN; UPDATE tempdb.dbo.scontrini SET tot = 11 WHERE id = 1'
$cmd = $c2.CreateCommand(); $cmd.CommandText = 'SELECT tot FROM tempdb.dbo.scontrini WHERE id = 1'; $cmd.CommandTimeout = 60
$as = $cmd.BeginExecuteReader(); Start-Sleep 13; SqlEsegui $c1 'COMMIT'; $rd = $cmd.EndExecuteReader($as); $rd.Close()
# tempo scaduto
SqlEsegui $c1 'BEGIN TRAN; UPDATE tempdb.dbo.scontrini SET tot = 12 WHERE id = 1'
try { SqlEsegui $c2 'UPDATE tempdb.dbo.scontrini SET tot = 13 WHERE id = 1' 4 } catch { Write-Host ('   atteso: ' + $_.Exception.InnerException.Message) }
SqlEsegui $c1 'ROLLBACK'
# errore e richiesta lenta
try { SqlEsegui $c2 'SELECT * FROM tabella_che_non_esiste' } catch { }
SqlEsegui $c2 "WAITFOR DELAY '00:00:09'"
# deadlock
SqlEsegui $c1 'BEGIN TRAN; UPDATE tempdb.dbo.scontrini SET tot = 1 WHERE id = 1'; SqlEsegui $c2 'BEGIN TRAN; UPDATE tempdb.dbo.scontrini SET tot = 2 WHERE id = 2'
$cmd = $c1.CreateCommand(); $cmd.CommandText = 'UPDATE tempdb.dbo.scontrini SET tot = 3 WHERE id = 2'; $as = $cmd.BeginExecuteNonQuery()
try { SqlEsegui $c2 'UPDATE tempdb.dbo.scontrini SET tot = 4 WHERE id = 1' 30 } catch { Write-Host '   c2 vittima' }; try { [void]$cmd.EndExecuteNonQuery($as) } catch { Write-Host '   c1 vittima' }
Start-Sleep 7
$sw = [Diagnostics.Stopwatch]::StartNew()
foreach ($p in (LeggiProblemiSql $noi $t0 (Get-Date))) { Write-Host ('   ' + $p.Quando.ToString('HH:mm:ss') + ' ' + $p.Tipo + ' ' + $p.Sec + ' s: ' + $p.Testo) }
Write-Host ('   letto in ' + $sw.ElapsedMilliseconds + ' ms')
Write-Host ('   blocchi dopo la fine: ' + (LeggiProblemiSql $noi (Get-Date).AddMinutes(5) (Get-Date).AddMinutes(9)).Count)
exit 0
