# Menu usato a mano (tasti scritti come li scrive una persona): dispositivi, Google, email
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$bat = Join-Path $root 'manutenzione_negozi.bat'
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Lancia($nome, $tasti, $sec) {
    $out = Join-Path $env:TEMP ('int_' + $nome + '.txt'); $inp = Join-Path $env:TEMP ('int_in_' + $nome + '.txt')
    Set-Content $inp -Value $tasti -Encoding ASCII
    $env:NEGOZIO_FINESTRA = '1'
    $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $bat + '""') -RedirectStandardInput $inp -RedirectStandardOutput $out -RedirectStandardError ($out + '.err') -NoNewWindow -PassThru
    $fin = $p.WaitForExit($sec * 1000)
    if (-not $fin) { Write-Host ('   !!! fermato dopo ' + $sec + ' s'); Get-CimInstance Win32_Process | Where-Object { $_.ParentProcessId -eq $p.Id } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item Env:\NEGOZIO_FINESTRA
    @(Get-Content $out) + @(Get-Content ($out + '.err') | ForEach-Object { 'STDERR ' + $_ }) | Where-Object { $_.Trim() -ne '' } | ForEach-Object { '   | ' + ($_ -replace [char]12, '') } | Write-Host
    Write-Host ('   finito da solo: ' + $fin)
}
Titolo 'DISPOSITIVI a mano: aggiungi giusto, IP sbagliato, uno che non risponde (no), togli, cerca in rete'
Lancia 'dispositivi' @('3', '2', 'A', 'Stampante prova', '127.0.0.1', 'A', 'Nome', 'non-e-un-ip', 'A', 'Muto', '10.255.255.1', 'N', 'T', '9', 'T', '1', 'C', '', '', '0', '0', '0') 100
Titolo 'DISPOSITIVI: il registratore ha riconosciuto POS e stampante, basta dire S / N'
New-Item -ItemType Directory -Force 'C:\Manutenzione\blocchi' | Out-Null
Set-Content 'C:\Manutenzione\blocchi\apparecchi.txt' @('192.168.250.5|1024|29/12/2026 10:00|POS carte', '192.168.250.6|9100|29/12/2026 10:00|Stampante fiscale', '192.168.250.7|8080|29/12/2026 10:00|') -Encoding ASCII
Lancia 'riconosciuti' @('3', '2', 'S', 'N', 'A', '3', '3', 'N', '', '', '0', '0', '0') 100
$d = @(Get-Content 'C:\Manutenzione\dispositivi.txt'); $d | ForEach-Object { Write-Host ('   ' + $_) }
if (@($d | Where-Object { $_ -eq 'POS carte|192.168.250.5|1024' }).Count -eq 1 -and -not ($d -match '192.168.250.6')) { Write-Host '   OK il POS riconosciuto e in elenco, la stampante no (risposto N)' } else { Write-Host '   !!! NO riconosciuti'; $script:male = 1 }
Remove-Item 'C:\Manutenzione\blocchi\apparecchi.txt', 'C:\Manutenzione\dispositivi.txt' -Force
Titolo 'DISPOSITIVI: il POS scritto nelle impostazioni di TS Retail, basta dire S. Un altro aggiunto a mano: avvisa'
$cfg = 'C:\TeamSystem Software\Retail 6.2\FrontEnd\POSConfig'; New-Item -ItemType Directory -Force $cfg | Out-Null
$rt = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -AddressFamily IPv4 | Sort-Object RouteMetric | Select-Object -First 1; $b3 = $rt.NextHop -replace '\.\d+$', '.'
New-NetNeighbor -InterfaceIndex $rt.ifIndex -IPAddress ($b3 + '68') -LinkLayerAddress 'B400164C0472' -State Permanent | Out-Null
Set-Content "$cfg\TSRetailPOSPayment.config" ("HOST=" + $b3 + "68`r`nPORT=4016`r`nSEND_TIMEOUT=10000`r`nSTOPWATCH_TIMER=50000") -NoNewline
Lancia 'posconfig' @('3', '2', 'S', 'C', '', '', '0', '0', '0') 100
$d = @(Get-Content 'C:\Manutenzione\dispositivi.txt'); $u = [string](Get-Content "$env:TEMP\int_posconfig.txt" -Raw)
if ($d -contains ('POS carte|' + $b3 + '68|') -and $u -match 'nelle impostazioni di TS Retail il POS e \S+68 porta 4016 \(in rete c e\)' -and $u -match '68 - risponde' -and $u -match 'B4-00-16-4C-04-72 +POS Ingenico, non risponde al ping') { Write-Host '   OK trovato da solo, in rete c e, nessuna porta da provare' } else { Write-Host ('   !!! NO POS dalle impostazioni: ' + ($d -join ' / ')); $script:male = 1 }
Set-Content 'C:\Manutenzione\dispositivi.txt' 'POS carte|127.0.0.1|'; Lancia 'posdiverso' @('3', '2', 'N', '', '', '0', '0', '0') 100
if ([string](Get-Content "$env:TEMP\int_posdiverso.txt" -Raw) -match 'ATTENZIONE: in elenco il POS e 127\.0\.0\.1, ma nelle impostazioni di TS Retail e \S+68') { Write-Host '   OK avvisa che sono diversi' } else { Write-Host '   !!! NO avviso POS diverso'; $script:male = 1 }
Remove-NetNeighbor -IPAddress ($b3 + '68') -Confirm:$false; Remove-Item $cfg -Recurse -Force; Remove-Item 'C:\Manutenzione\dispositivi.txt' -Force
Titolo 'REGISTRATORE da solo (singoli passaggi > 8): prima chiede POS, stampante e Paypod'
Lancia 'registratore' @('8', '8', 'A', '1', '127.0.0.1', '', '', '0', '0', '0') 200
$d = @(Get-Content 'C:\Manutenzione\dispositivi.txt'); $ta = Get-ScheduledTask -TaskName 'Registratore blocchi cassa' -ErrorAction SilentlyContinue
if ($d -contains 'POS carte|127.0.0.1|' -and $ta) { Write-Host ('   OK dispositivo in elenco e registratore installato (' + $ta.State + ')') } else { Write-Host ('   !!! NO registratore da solo: ' + ($d -join ' / ') + ' - attivita ' + [bool]$ta); $script:male = 1 }
Remove-Item 'C:\Manutenzione\dispositivi.txt' -Force
Titolo 'GOOGLE a mano: link sbagliato, poi togli'
Lancia 'google' @('3', '3', 'http//sbagliato', '', '3', '3', 'NO', '', '0', '0', '0') 90
Titolo 'EMAIL a mano: nome negozio e password'
Lancia 'email' @('3', '1', 'Negozio Prova', 'abcdabcdabcdabcd', 'abcdabcdabcdabcd', '', '0', '0', '0') 90
Titolo 'IP FISSO a mano (impostazioni del negozio > 4): NO = niente cambiato'
Lancia 'ipfisso' @('3', '4', 'NO', '', '0', '0', '0', '0') 150
Titolo 'DIAGNOSI a mano: risultati senza diagnosi'
Lancia 'diagnosi' @('4', '2', '', '0', '0') 90
exit [int]$script:male
