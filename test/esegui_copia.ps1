$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$bat = Join-Path $root 'manutenzione_negozi.bat'
$M = 'C:\Manutenzione'; $dest = "$M\manutenzione_negozi.bat"; $logf = "$M\log_$env:COMPUTERNAME.txt"
$righe = Get-Content $bat
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function VersioneDi($f) { if (Test-Path $f) { (Select-String -LiteralPath $f -Pattern '^set .VERSIONE=([^"]*)' | Select-Object -First 1).Matches[0].Groups[1].Value } else { 'NON ESISTE' } }
function Lancia($file, $arg, $tasti) {
    $out = "$env:TEMP\out_lancia.txt"; $inp = "$env:TEMP\in_lancia.txt"
    Remove-Item $out -Force -ErrorAction SilentlyContinue
    if ($tasti -ne $null) { $env:NEGOZIO_FINESTRA = '1'; Set-Content $inp -Value $tasti -Encoding ASCII } else { Set-Content $inp -Value '' -Encoding ASCII }
    $p = Start-Process cmd.exe -ArgumentList '/c', "`"`"$file`" $arg`"" -RedirectStandardInput $inp -RedirectStandardOutput $out -NoNewWindow -PassThru
    if (-not $p.WaitForExit(120000)) { Write-Host '   !!! BLOCCATO: fermato dopo 2 minuti'; Stop-Process -Id $p.Id -Force; Get-CimInstance Win32_Process -Filter "Name='choice.exe' OR Name='powershell.exe'" | Where-Object { $_.ParentProcessId -eq $p.Id } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force } }
    Remove-Item Env:\NEGOZIO_FINESTRA -ErrorAction SilentlyContinue
    Get-Content $out -ErrorAction SilentlyContinue | Where-Object { $_ -ne '' } | ForEach-Object { '   | ' + ($_ -replace [char]12, '') } | Select-Object -First 14 | Write-Host
    Write-Host ('   codice uscita: ' + $p.ExitCode + '   versione in C:\Manutenzione: ' + (VersioneDi $dest))
}
function FintaVersione($v) { (Get-Content $bat) -replace '^set "VERSIONE=.*', ('set "VERSIONE=' + $v + '"') | Set-Content $dest -Encoding ASCII }

Titolo 'SINTASSI blocchi PowerShell'
$nomi = @($righe | Where-Object { $_ -match '^#INIZIO_(\w+)$' } | ForEach-Object { $Matches[1] } | Where-Object { $_ -ne 'COMUNE' })
$tot = 0
foreach ($n in $nomi) {
    $c = @(); foreach ($b in 'COMUNE', $n) { $s = [array]::IndexOf($righe, '#INIZIO_' + $b); $e = [array]::IndexOf($righe, '#FINE_' + $b); $c += $righe[($s + 1)..($e - 1)] }
    $err = $null; [void][System.Management.Automation.Language.Parser]::ParseInput(($c -join "`n"), [ref]$null, [ref]$err)
    if (@($err).Count) { $tot++; Write-Host ('ERRORE ' + $n + ': ' + (@($err | ForEach-Object { $_.Message }) -join ' / ')) }
}
Write-Host ('Blocchi: ' + $nomi.Count + ', con errori: ' + $tot + '   versione del file: ' + (VersioneDi $bat))

Remove-Item $dest -Force -ErrorAction SilentlyContinue
Titolo '1. Prima volta, senza copia in C:\Manutenzione: deve copiarsi'
Lancia $bat 99
Titolo '2. Di nuovo, stessa versione: non deve fare niente'
Lancia $bat 99
Titolo '3. In C:\Manutenzione una versione VECCHIA (01/01/2026): deve sostituirla'
FintaVersione '01/01/2026'
Lancia $bat 99
Titolo '4. In C:\Manutenzione una versione PIU NUOVA (31/12/2026-1), modo automatico: avvisa e continua'
FintaVersione '31/12/2026-1'
Lancia $bat 99
Titolo '5. Versione PIU NUOVA, a mano, rispondo N: deve chiudersi senza menu'
Lancia $bat '' @('N', '0')
Titolo '6. Versione PIU NUOVA, a mano, rispondo S poi 0: deve aprire il menu'
Lancia $bat '' @('S', '0')
Titolo '7. Aperto da C:\Manutenzione: niente copia, menu normale'
Copy-Item $bat $dest -Force
Lancia $dest '' @('0')
Titolo '8. Stessa versione ma numero dopo il trattino (24/11/2026-9 contro -10)'
FintaVersione '24/11/2026-9'
Lancia $bat 99
Titolo 'LOG'
Get-Content $logf | Write-Host
