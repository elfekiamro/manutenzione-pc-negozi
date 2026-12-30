# Esperimento: leggere le funzioni aperte di un thread che lavora di continuo (non aspetta mai), senza fermarlo. Quante volte riesce, a 64 e a 32 bit
$ErrorActionPreference = 'Continue'
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'; $root = (Get-Location).Path
New-Item -ItemType Directory -Force C:\pr | Out-Null
& $csc /nologo /target:winexe '/out:C:\pr\c64.exe' /r:System.Windows.Forms.dll /r:System.Drawing.dll "$root\test\cassa_finta.cs"; & $csc /nologo /target:winexe /platform:x86 '/out:C:\pr\c32.exe' /r:System.Windows.Forms.dll /r:System.Drawing.dll "$root\test\cassa_finta.cs"
$t = Get-Content '.\test\registratore.ps1' -Raw; $i = $t.IndexOf('Add-Type -TypeDefinition @"'); $j = $t.IndexOf("`n" + '"@', $i) + 3; Invoke-Expression $t.Substring($i, $j - $i)
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$dv = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$root\test\dispositivi_finti.ps1" -PassThru -WindowStyle Hidden; Start-Sleep 4
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; Invoke-WebRequest 'https://www.nuget.org/api/v2/package/Microsoft.Diagnostics.Runtime/1.1.142101' -OutFile C:\pr\p.zip -UseBasicParsing; Expand-Archive C:\pr\p.zip C:\pr\p -Force; Copy-Item C:\pr\p\lib\net45\Microsoft.Diagnostics.Runtime.dll C:\pr\
Set-Content C:\pr\leggi.ps1 @'
param([int]$id)
[void][Reflection.Assembly]::LoadFrom('C:\pr\Microsoft.Diagnostics.Runtime.dll')
$tid = (Get-Process -Id $id).Threads | Sort-Object StartTime | Select-Object -First 1 -ExpandProperty Id
$dt = [Microsoft.Diagnostics.Runtime.DataTarget]::AttachToProcess($id, [uint32]3000, [Microsoft.Diagnostics.Runtime.AttachFlag]::Passive); $rt = $dt.ClrVersions[0].CreateRuntime()
$casi = @{}; $tot = [Diagnostics.Stopwatch]::StartNew()
foreach ($k in 1..80) {
    if ($k -gt 1) { Start-Sleep -Milliseconds 30; $rt.Flush() }
    $w = [Diagnostics.Stopwatch]::StartNew(); $t = @($rt.Threads | Where-Object { $_.IsAlive -and $_.OSThreadId -eq $tid })[0]; $err = ''; $f = @(try { foreach ($x in $t.StackTrace) { [string]$x.Kind + ':' + ([string]$x.DisplayString -replace '\(.*$', '') } } catch { $err = $_.Exception.Message }); $ms = $w.ElapsedMilliseconds
    $st = [string]((Get-Process -Id $id).Threads | Where-Object { $_.Id -eq $tid }).ThreadState
    $c = [string]$f.Count + ' funzioni, le prime: ' + (@($f | Where-Object { $_ -notlike 'Runtime:*' } | Select-Object -First 3) -join ' / ') + ' ' + $err; if (-not $casi[$c]) { $casi[$c] = @(0, $st, $ms) }; $casi[$c][0]++
}
'80 letture in ' + $tot.ElapsedMilliseconds + ' ms'
foreach ($c in $casi.Keys) { '   ' + $casi[$c][0] + ' volte (' + $casi[$c][1] + ', ' + $casi[$c][2] + ' ms): ' + $c }
$dt.Dispose()
'@
foreach ($pul in 'Ciclo', 'Blocco interno') { foreach ($e in 'c64', 'c32') {
    $p = Start-Process "C:\pr\$e.exe" -ArgumentList $(if ($pul -like 'POS17*') { '60', 'pos17' } else { '60' }) -PassThru; Start-Sleep 5; $w = [System.Windows.Automation.AutomationElement]::FromHandle((Get-Process -Id $p.Id).MainWindowHandle)
    $b = $w.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $pul))); $r = $b.Current.BoundingRectangle
    [void][T]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 200; [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 8
    Write-Host ("== $pul, $e, risponde: " + (Get-Process -Id $p.Id).Responding); $ps = $(if ($e -eq 'c32') { 'C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe' } else { 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' })
    & $ps -NoProfile -ExecutionPolicy Bypass -File C:\pr\leggi.ps1 $p.Id 2>&1 | ForEach-Object { Write-Host ([string]$_) }
    Stop-Process -Id $p.Id -Force
} }
Stop-Process -Id $dv.Id -Force
