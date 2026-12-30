# esperimento: come rispondono SendARP e ResolveIpNetEntry2 (apparecchi che non rispondono al ping, come certi POS)
Add-Type @'
using System; using System.Net; using System.Runtime.InteropServices;
public static class Arp {
  [DllImport("iphlpapi.dll")] static extern int SendARP(uint ip, uint src, byte[] mac, ref int len);
  [DllImport("iphlpapi.dll")] static extern int GetBestInterface(uint dst, out uint idx);
  [DllImport("iphlpapi.dll")] static extern int ResolveIpNetEntry2(byte[] row, IntPtr src);
  [DllImport("iphlpapi.dll")] static extern int GetIpNetEntry2(byte[] row);
  static uint U(string ip) { return BitConverter.ToUInt32(IPAddress.Parse(ip).GetAddressBytes(), 0); }
  public static string Send(string ip) { byte[] m = new byte[8]; int len = 6; int e = SendARP(U(ip), 0, m, ref len); return e + " " + (e == 0 && len >= 6 ? BitConverter.ToString(m, 0, 6) : ""); }
  static byte[] Riga(string ip) { byte[] r = new byte[88]; uint idx; GetBestInterface(U(ip), out idx); r[0] = 2; Array.Copy(IPAddress.Parse(ip).GetAddressBytes(), 0, r, 4, 4); Array.Copy(BitConverter.GetBytes(idx), 0, r, 28, 4); return r; }
  static string Leggi(int e, byte[] r) { int len = BitConverter.ToInt32(r, 72); return e + " len " + len + " " + (len >= 6 ? BitConverter.ToString(r, 40, 6) : "") + " stato " + BitConverter.ToInt32(r, 76) + " flags " + r[80]; }
  public static string Resolve(string ip) { var r = Riga(ip); int e = ResolveIpNetEntry2(r, IntPtr.Zero); return Leggi(e, r); }
  public static string Get(string ip) { var r = Riga(ip); int e = GetIpNetEntry2(r); return Leggi(e, r); }
}
'@
function T($che, $b) { $w = [Diagnostics.Stopwatch]::StartNew(); $r = & $b; Write-Host ($che.PadRight(52) + ' ' + ([string]$w.ElapsedMilliseconds).PadLeft(6) + ' ms  ' + $r) }
function Vic($ip) { (@(Get-NetNeighbor -IPAddress $ip -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.State + ' ' + $_.LinkLayerAddress + ' if' + $_.ifIndex }) -join '; ') }
$rt = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -AddressFamily IPv4 | Sort-Object RouteMetric | Select-Object -First 1
$gw = $rt.NextHop; $if = $rt.ifIndex; $mio = (Get-NetIPAddress -InterfaceIndex $if -AddressFamily IPv4).IPAddress
Write-Host ("Windows " + [Environment]::OSVersion.Version + "  io $mio  gw $gw  if $if")
Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { Write-Host ('  ' + $_.InterfaceAlias + ' ' + $_.IPAddress + '/' + $_.PrefixLength) }
$pg = New-Object System.Net.NetworkInformation.Ping
T 'ping router' { [string]$pg.Send($gw, 1000).Status }
T 'SendARP router' { [Arp]::Send($gw) }
T 'SendARP router (di nuovo)' { [Arp]::Send($gw) }
T 'Resolve router' { [Arp]::Resolve($gw) }
T 'Get router' { [Arp]::Get($gw) }
$b = $gw -replace '\.\d+$', '.'; $x = $b + '77'; $y = $b + '78'
T "indirizzo libero $x ping" { [string]$pg.Send($x, 1000).Status }
T "indirizzo libero $x SendARP" { [Arp]::Send($x) }
Write-Host ('   vicini: ' + (Vic $x))
# un vicino finto e fisso: come un POS che non risponde al ping
New-NetNeighbor -InterfaceIndex $if -IPAddress $y -LinkLayerAddress 'B400164C0472' -State Permanent | Out-Null
Write-Host ('   finto fisso: ' + (Vic $y))
T "finto fisso $y ping" { [string]$pg.Send($y, 1000).Status }
T "finto fisso $y SendARP" { [Arp]::Send($y) }
T "finto fisso $y Get" { [Arp]::Get($y) }
Write-Host ('   dopo: ' + (Vic $y))
T "finto fisso $y Resolve" { [Arp]::Resolve($y) }
Write-Host ('   dopo Resolve: ' + (Vic $y))
Remove-NetNeighbor -IPAddress $y -Confirm:$false
# lo stesso, ma in memoria come se avesse appena risposto
New-NetNeighbor -InterfaceIndex $if -IPAddress $y -LinkLayerAddress 'B400164C0472' -State Reachable | Out-Null
Write-Host ('   finto raggiungibile: ' + (Vic $y))
T "finto raggiungibile $y SendARP" { [Arp]::Send($y) }
Write-Host ('   dopo SendARP: ' + (Vic $y))
T "finto raggiungibile $y ping" { [string]$pg.Send($y, 1000).Status }
Write-Host ('   dopo ping: ' + (Vic $y))
Remove-NetNeighbor -IPAddress $y -Confirm:$false -ErrorAction SilentlyContinue
New-NetNeighbor -InterfaceIndex $if -IPAddress $y -LinkLayerAddress 'B400164C0472' -State Stale | Out-Null
Write-Host ('   finto vecchio: ' + (Vic $y))
T "finto vecchio $y SendARP" { [Arp]::Send($y) }
Write-Host ('   dopo SendARP: ' + (Vic $y))
Remove-NetNeighbor -IPAddress $y -Confirm:$false -ErrorAction SilentlyContinue
# una rete dove nessuno risponde: scheda virtuale (se c e), oppure un indirizzo in piu su questa
$v = Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceIndex -ne $if -and $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1
if (-not $v) { New-NetIPAddress -InterfaceIndex $if -IPAddress 192.168.35.10 -PrefixLength 24 | Out-Null; Start-Sleep 4; $v = Get-NetIPAddress -IPAddress 192.168.35.10; Write-Host 'aggiunto 192.168.35.10/24' }
$z = ($v.IPAddress -replace '\.\d+$', '.') + '68'; $vi = $v.InterfaceIndex
Write-Host ('rete vuota: ' + $v.InterfaceAlias + ' ' + $v.IPAddress + ' -> ' + $z)
T "nessuno $z ping" { [string]$pg.Send($z, 1000).Status }
T "nessuno $z SendARP" { [Arp]::Send($z) }
Write-Host ('   ' + (Vic $z))
T "nessuno $z Resolve" { [Arp]::Resolve($z) }
Write-Host ('   ' + (Vic $z))
foreach ($st in 'Reachable', 'Stale', 'Permanent') {
    Remove-NetNeighbor -IPAddress $z -Confirm:$false -ErrorAction SilentlyContinue
    New-NetNeighbor -InterfaceIndex $vi -IPAddress $z -LinkLayerAddress 'B400164C0472' -State $st | Out-Null
    Write-Host ("$st" + ': ' + (Vic $z))
    T "   SendARP" { [Arp]::Send($z) }
    Write-Host ('   dopo: ' + (Vic $z))
}
# quanto ci mette Windows ad accorgersi che non c e piu: ping ogni secondo, stato del vicino
Remove-NetNeighbor -IPAddress $z -Confirm:$false -ErrorAction SilentlyContinue
New-NetNeighbor -InterfaceIndex $vi -IPAddress $z -LinkLayerAddress 'B400164C0472' -State Reachable | Out-Null
$t0 = Get-Date; $pr = ''
while (((Get-Date) - $t0).TotalSeconds -lt 75) { try { [void]$pg.Send($z, 700) } catch { }; $s = Vic $z; if ($s -ne $pr) { Write-Host ('   +' + [int]((Get-Date) - $t0).TotalSeconds + ' s: ' + $s); $pr = $s }; Start-Sleep -Milliseconds 300 }
