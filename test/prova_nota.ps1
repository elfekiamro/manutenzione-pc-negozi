# esperimento: perche la finestra della nota non si trova
$ErrorActionPreference = 'Continue'
$t = Get-Content '.\test\registratore.ps1' -Raw; . ([scriptblock]::Create($t.Substring(0, $t.IndexOf("Titolo 'A) pagamento normale"))))
$radice = [System.Windows.Automation.AutomationElement]::RootElement
$c = Cassa 20
$p = Centro (Trova $radice 'Segnala blocco cassa' 'Children'); Write-Host ('tocco ' + [T]::Tocca($p[0], $p[1])); Start-Sleep 9
foreach ($g in 1..3) {
    $t0 = Get-Date; $l = $radice.FindAll('Children', [System.Windows.Automation.Condition]::TrueCondition); Write-Host ('--- figli ' + $l.Count + ' in ' + [int]((Get-Date) - $t0).TotalMilliseconds + ' ms')
    foreach ($e in $l) { Write-Host ('   [' + $e.Current.Name + '] pid ' + $e.Current.ProcessId + ' ' + $e.Current.ClassName + ' ' + $e.Current.IsOffscreen) }
    $h = [T]::FindWindow([NullString]::Value, 'Cassa bloccata: cosa e successo?'); Write-Host ('FindWindow ' + $h)
    if ($h -ne [IntPtr]::Zero) { $t0 = Get-Date; $n = [System.Windows.Automation.AutomationElement]::FromHandle($h); Write-Host ('FromHandle [' + $n.Current.Name + '] ' + [int]((Get-Date) - $t0).TotalMilliseconds + ' ms'); $t0 = Get-Date; $q = $n.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition); Write-Host ('discendenti ' + $q.Count + ' in ' + [int]((Get-Date) - $t0).TotalMilliseconds + ' ms'); foreach ($e in $q) { Write-Host ('      ' + $e.Current.ControlType.ProgrammaticName + ' [' + $e.Current.Name + '] acceso ' + $e.Current.IsEnabled + ' fuori ' + $e.Current.IsOffscreen) } }
    $x = Trova $radice 'Cassa bloccata: cosa e successo?' 'Children'; Write-Host ('Trova: ' + [bool]$x); Start-Sleep 3
}
Get-Content "$blocchi\registro_*.txt" | Select-Object -Last 5 | Write-Host
