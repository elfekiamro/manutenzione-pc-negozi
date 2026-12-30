# POS e stampante finti: 127.0.0.50 = POS che risponde dopo 8 s, 127.0.0.51 = POS che non manda mai l esito, 127.0.0.60 = stampante, 127.0.0.61 = stampante che ci mette 9 secondi, 127.0.0.70 = Paypod,
# 127.0.0.71 e .62 = Paypod e stampante a cui la cassa chiede lo stato di continuo, in sottofondo
$codice = {
    param($ip, $porta, $modo)
    $l = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Parse($ip), $porta); $l.Start()
    while ($true) {
        $c = $l.AcceptTcpClient()
        try {
            $s = $c.GetStream(); $s.ReadTimeout = 90000; $b = New-Object byte[] 2000; $n = $s.Read($b, 0, 2000)
            if ($modo -eq 'paypod') { while ($n -gt 0) { $s.Write((New-Object byte[] 300), 0, 300); $n = $s.Read($b, 0, 2000) } }
            elseif ($modo -eq 'muta') { while ($n -gt 0) { $n = $s.Read($b, 0, 2000) } }
            elseif ($modo -like 'stampante*') { if ($modo -eq 'stampante piano') { Start-Sleep 9 }; $s.Write((New-Object byte[] 24), 0, 24); Start-Sleep -Milliseconds 300 }
            else {
                $s.Write([byte[]](6, 3, 122), 0, 3)
                if ($modo -eq 'pos') { Start-Sleep 8; $s.Write((New-Object byte[] 152), 0, 152); $n = $s.Read($b, 0, 2000) } else { while ($s.Read($b, 0, 2000) -gt 0) { } }
            }
        } catch { }
        $c.Close()
    }
}
foreach ($x in @('127.0.0.50', 1024, 'pos'), @('127.0.0.51', 1024, 'muto'), @('127.0.0.60', 9100, 'stampante'), @('127.0.0.61', 9100, 'stampante piano'), @('127.0.0.70', 8080, 'paypod'), @('127.0.0.71', 8080, 'paypod'), @('127.0.0.62', 9100, 'paypod'), @('127.0.0.63', 9100, 'muta')) { $ps = [powershell]::Create().AddScript($codice).AddArgument($x[0]).AddArgument($x[1]).AddArgument($x[2]); [void]$ps.BeginInvoke() }
while ($true) { Start-Sleep 5 }
