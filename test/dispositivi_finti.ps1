# POS e stampante finti: 127.0.0.50 = POS che risponde dopo 8 s, 127.0.0.51 = POS che non manda mai l esito, 127.0.0.60 = stampante
$codice = {
    param($ip, $porta, $modo)
    $l = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Parse($ip), $porta); $l.Start()
    while ($true) {
        $c = $l.AcceptTcpClient()
        try {
            $s = $c.GetStream(); $s.ReadTimeout = 90000; $b = New-Object byte[] 2000; $n = $s.Read($b, 0, 2000)
            if ($modo -eq 'stampante') { $s.Write((New-Object byte[] 24), 0, 24); Start-Sleep -Milliseconds 300 }
            else {
                $s.Write([byte[]](6, 3, 122), 0, 3)
                if ($modo -eq 'pos') { Start-Sleep 8; $s.Write((New-Object byte[] 152), 0, 152); $n = $s.Read($b, 0, 2000) } else { while ($s.Read($b, 0, 2000) -gt 0) { } }
            }
        } catch { }
        $c.Close()
    }
}
foreach ($x in @('127.0.0.50', 1024, 'pos'), @('127.0.0.51', 1024, 'muto'), @('127.0.0.60', 9100, 'stampante')) { $ps = [powershell]::Create().AddScript($codice).AddArgument($x[0]).AddArgument($x[1]).AddArgument($x[2]); [void]$ps.BeginInvoke() }
while ($true) { Start-Sleep 5 }
