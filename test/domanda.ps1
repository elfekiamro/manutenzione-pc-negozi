$ErrorActionPreference = 'Continue'
$t = Get-Content '.\test\registratore.ps1' -Raw; . ([scriptblock]::Create($t.Substring(0, $t.IndexOf("Titolo 'A) pagamento normale"))))
$c = Cassa
Start-Sleep 35; foreach ($i in 1..5) { Clic $c.B['Cifra']; Start-Sleep 4 }   # (mezzo minuto senza tocchi: impara l orologio)
foreach ($giro in 1..7) {
    Titolo ('domanda aperta, giro ' + $giro + ' ' + (Get-Date -Format 'HH:mm:ss'))
    Clic $c.B['Domanda nascosta']; Start-Sleep 2
    $r = New-Object T+RC; Write-Host ('   davanti: ' + [System.Windows.Automation.AutomationElement]::FocusedElement.Current.Name)
    foreach ($i in 1..8) { Start-Sleep 3; Clic $c.B['Ciclo'] }
    Start-Sleep 12
    $dom = Trova ([System.Windows.Automation.AutomationElement]::RootElement) 'Conferma chiusura cassa'
    if ($dom) { $si = Trova $dom 'Si'; Clic (Centro $si) } else { Write-Host '   !!! finestra della domanda non trovata' }
    $x = Atteso 'messaggio aperto' 30 'MESSAGGIO' 'MESSAGGIO APERTO' 'Vuoi chiudere la cassa'
    if (-not $x) { Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match 'la finestra cambia' } | Select-Object -Last 14 | Write-Host }
    Start-Sleep (Get-Random -Minimum 3 -Maximum 12); foreach ($i in 1..2) { Clic $c.B['Cifra']; Start-Sleep 4 }
}
Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
Stop-Process -Id $reg.Id -Force; Stop-Process -Id $fin.Id -Force; Stop-Process -Id $c.P.Id -Force
[Environment]::Exit([math]::Min(1, $script:no))
