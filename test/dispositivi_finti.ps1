# POS e stampante finti: 127.0.0.50 = POS che risponde dopo 8 s, 127.0.0.51 = POS che non manda mai l esito, 127.0.0.60 = stampante, 127.0.0.61 = stampante che ci mette 9 secondi, 127.0.0.70 = Paypod,
# 127.0.0.71 e .62 = Paypod e stampante a cui la cassa chiede lo stato di continuo, in sottofondo
# 127.0.0.52 e .53 = POS come quelli italiani (protocollo 17): ricevuto, avvisi da 22 byte (a volte due insieme), esito da 74 ripetuto finche la cassa non risponde. Il .53 finisce, ma l esito non lo manda mai
$codice = {
    param($ip, $porta, $modo)
    $l = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Parse($ip), $porta); $l.Start()
    $nc = 0
    while ($true) {
        $c = $l.AcceptTcpClient(); $nc++
        try {
            $s = $c.GetStream(); $s.ReadTimeout = 90000; $b = New-Object byte[] 2000; $n = $s.Read($b, 0, 2000)
            if ($modo -eq 'paypod') { while ($n -gt 0) { $s.Write((New-Object byte[] 300), 0, 300); $n = $s.Read($b, 0, 2000) } }
            elseif ($modo -eq 'muta') { while ($n -gt 0) { $n = $s.Read($b, 0, 2000) } }
            elseif ($modo -like 'stampante*') { if ($modo -eq 'stampante piano') { Start-Sleep 9 }; $s.Write((New-Object byte[] 24), 0, 24); Start-Sleep -Milliseconds 300 }
            elseif ($modo -like 'pos17*') {
                # POS che non dicono "ricevuto" in tempo. 'tardi': la prima volta subito, la quarta mai, le altre dopo 2,6 secondi; 'chiude': appena ha letto; 'altro': dice che non ha capito; 'zitto': mai
                if ($modo -eq 'pos17 chiude') { $c.Close(); continue }
                if ($modo -eq 'pos17 altro') { $s.Write([byte[]](21, 3, 105), 0, 3); Start-Sleep 6; $c.Close(); continue }
                if ($modo -eq 'pos17 zitto' -or ($modo -eq 'pos17 tardi' -and $nc -eq 4)) { Start-Sleep 45; $c.Close(); continue }
                if ($modo -eq 'pos17 tardi' -and $nc -gt 1) { Start-Sleep -Milliseconds 2600 }
                $av = New-Object byte[] 22; $s.Write([byte[]](6, 3, 122), 0, 3); Start-Sleep 1
                foreach ($q in $(if ($modo -eq 'pos17') { 1, 2, 1 } elseif ($modo -eq 'pos17 valuta') { 1 } else { 2, 1, 2 })) { $s.Write((New-Object byte[] (22 * $q)), 0, 22 * $q); Start-Sleep 2 }
                if ($modo -ne 'pos17 perso') { if ($modo -eq 'pos17 lento') { Start-Sleep 30 }; $y = $(if ($modo -eq 'pos17 valuta') { 120 } else { 74 }); $s.ReadTimeout = 2500; for ($k = 0; $k -lt 3; $k++) { $s.Write((New-Object byte[] $y), 0, $y); try { [void]$s.Read($b, 0, 2000); break } catch { } } }
                $s.ReadTimeout = 400000; while ($s.Read($b, 0, 2000) -gt 0) { }
            }
            else {
                $s.Write([byte[]](6, 3, 122), 0, 3)
                if ($modo -eq 'pos') { Start-Sleep 8; $s.Write((New-Object byte[] 152), 0, 152); $n = $s.Read($b, 0, 2000) } else { while ($s.Read($b, 0, 2000) -gt 0) { } }
            }
        } catch { }
        $c.Close()
    }
}
foreach ($x in @('127.0.0.50', 1024, 'pos'), @('127.0.0.51', 1024, 'muto'), @('127.0.0.60', 9100, 'stampante'), @('127.0.0.61', 9100, 'stampante piano'), @('127.0.0.70', 8080, 'paypod'), @('127.0.0.71', 8080, 'paypod'), @('127.0.0.62', 9100, 'paypod'), @('127.0.0.63', 9100, 'muta'), @('127.0.0.52', 1470, 'pos17'), @('127.0.0.53', 1470, 'pos17 perso'), @('127.0.0.54', 1470, 'pos17 perso'), @('127.0.0.55', 1470, 'pos17 valuta'), @('127.0.0.56', 1470, 'pos17 lento'), @('127.0.0.57', 1470, 'pos17 tardi'), @('127.0.0.58', 1470, 'pos17 chiude'), @('127.0.0.59', 1470, 'pos17 altro'), @('127.0.0.64', 1470, 'pos17 zitto')) { $ps = [powershell]::Create().AddScript($codice).AddArgument($x[0]).AddArgument($x[1]).AddArgument($x[2]); [void]$ps.BeginInvoke() }
while ($true) { Start-Sleep 5 }
