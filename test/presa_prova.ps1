# Esperimento: chiudere una presa di rete dentro un altro programma, e occupare il suo numero
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction SilentlyContinue
& $csc /nologo /platform:x86 '/out:C:\bers32.exe' .\test\presa_prova.cs; & $csc /nologo /platform:x64 '/out:C:\bers64.exe' .\test\presa_prova.cs
Write-Host ('processori: ' + $env:NUMBER_OF_PROCESSORS + '   ' + [Environment]::OSVersion.VersionString)
foreach ($b in 'C:\bers32.exe', 'C:\bers64.exe') { Write-Host "== bersaglio $b"; & C:\bers64.exe $b | Write-Host }
Get-MpThreatDetection -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ('DEFENDER ' + [string]$_.Resources) }
