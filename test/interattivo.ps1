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
