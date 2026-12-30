# Prova ripetuta: numeri scritti con il dito molte volte. Se il registratore dice "la finestra non cambia" stampo cosa c era davvero sullo schermo
$src = Get-Content (Join-Path $PSScriptRoot 'registratore.ps1') -Raw -Encoding UTF8
$pre = $src.Substring(0, $src.IndexOf("Titolo 'A) pagamento normale")).Replace('$PSScriptRoot', "'" + $PSScriptRoot + "'")
. ([scriptblock]::Create($pre))
$env:REG_DEBUG = '1'; Add-Type -AssemblyName WindowsBase
$c = Cassa; $falsi = 0; $dir0 = $blocchi
$h = [T]::FindWindow([NullString]::Value, 'Cassa finta - vendita'); $r = [System.Windows.Automation.AutomationElement]::FromHandle($h).Current.BoundingRectangle
$pt = New-Object System.Windows.Point(($r.X + 456), ($r.Y + 62))
function Etichetta { try { $e = [System.Windows.Automation.AutomationElement]::FromPoint($pt); $e.Current.ControlType.ProgrammaticName + ' "' + $e.Current.Name + '" pid ' + $e.Current.ProcessId } catch { 'non letta' } }
foreach ($giro in 1..14) {
    Titolo ("giro $giro " + (Get-Date -Format 'HH:mm:ss'))
    if ($giro % 3 -eq 1) { Clic $c.B['Paga normale']; Start-Sleep 14 }
    $letti = @(); foreach ($i in 1..15) { Clic $c.B['Cifra']; Start-Sleep -Milliseconds 900; $letti += (Get-Date -Format 'HH:mm:ss.f') + ' ' + (Etichetta); Start-Sleep -Milliseconds 400 }
    Start-Sleep $(if ($giro % 2) { 16 } else { 5 })
    $n = @(Nuove 2)
    if ($n.Count) {
        $falsi++; Write-Host '   !!! registrato un blocco che non c e'
        $letti | ForEach-Object { Write-Host ('      ' + $_) }
        foreach ($x in $n) { if ($x.Cartella) { Get-Content "$blocchi\$($x.Cartella)\RAPPORTO.txt" -Encoding UTF8 | Where-Object { $_ -match 'Cosa:|Quando|Prima|Come finisce|Ultima|CASSA|\*\*\*\*' } | Select-Object -Last 45 | ForEach-Object { Write-Host ('      | ' + $_) } } }
        Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'la finestra cambia' } | Select-Object -Last 45 | ForEach-Object { Write-Host ('      ' + $_) }
    } else { Write-Host ('   OK niente. Ultima lettura: ' + $letti[-1]) }
}
$cambi = @(Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'la finestra cambia' }); Write-Host ''; Write-Host ('cambiamenti visti: ' + $cambi.Count); $cambi | Select-Object -Last 12 | Write-Host
Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue | Select-Object -First 20 | Write-Host
Stop-Process -Id $reg.Id -Force -ErrorAction SilentlyContinue; $c.P.Kill(); Stop-Process -Id $fin.Id -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force risultati | Out-Null; 'fatto' | Set-Content risultati\fatto.txt
Write-Host ("RISULTATO: " + $(if ($falsi) { "$falsi giri con un blocco falso" } else { 'tutto OK' }))
exit $falsi
