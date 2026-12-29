# Prova: gli eventi di rete di Windows (ETW) vedono ogni invio e ricezione, anche su collegamenti che durano pochi millesimi?
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$fin = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$root\test\dispositivi_finti.ps1" -WindowStyle Hidden -PassThru
Start-Sleep 5
$cs = (Get-Content "$root\test\esp\regetw.cs" -Raw) + @"

public static class RegNet { public static System.Collections.Concurrent.ConcurrentQueue<string> Q = new System.Collections.Concurrent.ConcurrentQueue<string>(); public static long Tot = 0; public static uint Io = 0;
  static string I(uint a) { return (a & 255) + "." + ((a >> 8) & 255) + "." + ((a >> 16) & 255) + "." + (a >> 24); }
  public static void Evento(int id, uint pid, uint dim, uint da, int dp, uint sa, int sp, System.DateTime t) { Tot++; if (pid != Io && !I(da).StartsWith("127.0.0.") && !I(sa).StartsWith("127.0.0.")) return; Q.Enqueue(t.ToString("HH:mm:ss.fff") + " (visto " + System.DateTime.Now.ToString("ss.fff") + ") id " + id + " pid " + pid + " " + dim + " byte  daddr " + I(da) + ":" + dp + "  saddr " + I(sa) + ":" + sp); } }
"@
$sw = [Diagnostics.Stopwatch]::StartNew(); Add-Type -TypeDefinition $cs; Write-Host ('compilato in ' + $sw.ElapsedMilliseconds + ' ms')
[RegNet]::Io = $PID
Write-Host ('avvio: ' + [RegEtw]::Avvia() + ' errore ' + [RegEtw]::Errore + ', attivo ' + [RegEtw]::Attivo + ', io sono ' + $PID)
function Vedi($t) { [RegEtw]::Svuota(); Start-Sleep -Milliseconds 400; Write-Host ('--- ' + $t); $x = ''; while ([RegNet]::Q.TryDequeue([ref]$x)) { Write-Host ('  ' + $x) } }
Start-Sleep 2; Vedi 'prima'
Write-Host ('stampante (collegamento cortissimo) alle ' + (Get-Date).ToString('HH:mm:ss.fff'))
$c = New-Object Net.Sockets.TcpClient; $c.Connect('127.0.0.60', 9100); $s = $c.GetStream(); $s.Write((New-Object byte[] 210), 0, 210); $n = $s.Read((New-Object byte[] 200), 0, 200); $c.Close()
Write-Host ('chiuso alle ' + (Get-Date).ToString('HH:mm:ss.fff')); Vedi 'stampante'
Write-Host ('POS alle ' + (Get-Date).ToString('HH:mm:ss.fff'))
$c = New-Object Net.Sockets.TcpClient; $c.Connect('127.0.0.50', 1024); $s = $c.GetStream(); $s.Write((New-Object byte[] 62), 0, 62); $b = New-Object byte[] 2000
$n = 0; while ($n -lt 40) { $n = $s.Read($b, 0, 2000); Write-Host ('   letti ' + $n + ' alle ' + (Get-Date).ToString('HH:mm:ss.fff')) }
$s.Write([byte[]](6, 3, 122), 0, 3); $c.Close()
Write-Host ('chiuso alle ' + (Get-Date).ToString('HH:mm:ss.fff')); Vedi 'POS'
Write-Host 'indirizzo di questo PC (non 127) e collegamento che fallisce'
$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254*' } | Select-Object -First 1).IPAddress
$l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Parse($ip), 5555); $l.Start(); $c = New-Object Net.Sockets.TcpClient; $c.Connect($ip, 5555); $a = $l.AcceptTcpClient(); $c.GetStream().Write((New-Object byte[] 77), 0, 77); $null = $a.GetStream().Read($b, 0, 200); $a.GetStream().Write((New-Object byte[] 88), 0, 88); $null = $c.GetStream().Read($b, 0, 200); $c.Close(); $a.Close(); $l.Stop()
$c = New-Object Net.Sockets.TcpClient; try { $c.Connect('127.0.0.60', 9999) } catch { Write-Host ('   ' + $_.Exception.InnerException.Message) }
Vedi ('locale ' + $ip)
Write-Host 'Internet'
try { $null = Invoke-WebRequest 'https://www.microsoft.com' -UseBasicParsing -TimeoutSec 20 } catch { }
Vedi 'internet'
Write-Host ('eventi in tutto: ' + [RegNet]::Tot)
$p0 = (Get-Process -Id $PID).TotalProcessorTime.TotalMilliseconds; Start-Sleep 20; $p1 = (Get-Process -Id $PID).TotalProcessorTime.TotalMilliseconds
Write-Host ('processore usato in 20 s: ' + ($p1 - $p0) + ' ms; eventi ' + [RegNet]::Tot)
Write-Host 'secondo avvio con lo stesso nome (il registratore riparte)'
Write-Host ('avvio: ' + [RegEtw]::Avvia() + ' errore ' + [RegEtw]::Errore)
$c = New-Object Net.Sockets.TcpClient; $c.Connect('127.0.0.60', 9100); $s = $c.GetStream(); $s.Write((New-Object byte[] 33), 0, 33); $n = $s.Read((New-Object byte[] 200), 0, 200); $c.Close()
Vedi 'dopo il secondo avvio'
& logman.exe query -ets | Select-String 'Negozio' | Write-Host
[RegEtw]::Ferma(); Start-Sleep 1; Write-Host ('fermato, attivo ' + [RegEtw]::Attivo)
& logman.exe query -ets | Select-String 'Negozio' | Write-Host
# utente non amministratore: cosa succede?
Stop-Process -Id $fin.Id -Force
New-Item -ItemType Directory -Force risultati | Out-Null; 'ok' | Set-Content risultati\ok.txt
[Environment]::Exit(0)
