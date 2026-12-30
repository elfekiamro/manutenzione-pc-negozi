# la giornata finta di durata.ps1, solo 22 minuti
$env:DURATA_MIN = '22'
& (Join-Path (Get-Location).Path 'test\durata.ps1')
