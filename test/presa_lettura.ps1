# Esperimento: trovare nella memoria di un programma .NET le sue prese di rete, in due modi (dallo stack del thread, dagli oggetti da finalizzare)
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
function Presa($h, $a) {
    $ty = $h.GetObjectType($a); $p = [uint64]$ty.GetFieldByName('m_Handle').GetValue($a); $n = [int64]$h.GetObjectType($p).GetFieldByName('handle').GetValue($p)
    $e = [uint64]$ty.GetFieldByName('m_RemoteEndPoint').GetValue($a); $q = 'remoto'; if (-not $e) { $q = 'right'; $e = [uint64]$ty.GetFieldByName('m_RightEndPoint').GetValue($a) }; $et = $h.GetObjectType($e); $i = [uint64]$et.GetFieldByName('m_Address').GetValue($e)
    'presa ' + $n + ' ' + (New-Object System.Net.IPAddress ([int64]$h.GetObjectType($i).GetFieldByName('m_Address').GetValue($i))) + ':' + $et.GetFieldByName('m_Port').GetValue($e) + ' (' + $q + ', chiusa ' + $ty.GetFieldByName('m_IntCleanedUp').GetValue($a) + ')'
}
foreach ($k in 1..6) {
    $rt.Flush(); $h = $rt.Heap; $t = @($rt.Threads | Where-Object { $_.OSThreadId -eq $tid })[0]; $w = [Diagnostics.Stopwatch]::StartNew(); $tipi = @{}; $err = ''
    try { foreach ($o in $t.EnumerateStackObjects()) { if ($o.Type.Name -like 'System.Net.Sockets.*') { $tipi[$o.Type.Name + ' ' + $o.Object] = $o } } } catch { $err = $_.Exception.Message }
    'STACK ' + $w.ElapsedMilliseconds + ' ms, base ' + $t.StackBase.ToString('x') + ' limite ' + $t.StackLimit.ToString('x') + ', funzioni ' + @($t.StackTrace).Count + ': ' + (@($tipi.Keys) -join ', ') + ' ' + $err
    foreach ($o in $tipi.Values) { if ($o.Type.Name -eq 'System.Net.Sockets.Socket') { try { '     ' + (Presa $h ([uint64]$o.Object)) } catch { '     errore: ' + $_.Exception.Message + ' ' + $_.InvocationInfo.OffsetInLine } } }
    $w.Restart(); $n = 0; $s = @(); $err = ''
    try { foreach ($a in $h.EnumerateFinalizableObjectAddresses()) { $n++; $ty = $h.GetObjectType($a); if ($ty -and $ty.Name -eq 'System.Net.Sockets.Socket') { $s += $a } } } catch { $err = $_.Exception.Message }
    'FINAL ' + $w.ElapsedMilliseconds + ' ms, oggetti ' + $n + ', prese ' + $s.Count + ' ' + $err
    foreach ($a in $s) { try { '     ' + (Presa $h $a) } catch { '     errore: ' + $_.Exception.Message + ' ' + $_.InvocationInfo.OffsetInLine } }
}
$dt.Dispose()
'@
foreach ($e in 'c64', 'c32') {
    $p = Start-Process "C:\pr\$e.exe" -ArgumentList '120', 'pos17' -PassThru; Start-Sleep 5; $w = [System.Windows.Automation.AutomationElement]::FromHandle((Get-Process -Id $p.Id).MainWindowHandle)
    $b = $w.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'POS17 ciclo sordo'))); $r = $b.Current.BoundingRectangle
    [void][T]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 200; [T]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [T]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 9
    Write-Host ("== $e, risponde: " + (Get-Process -Id $p.Id).Responding); $ps = $(if ($e -eq 'c32') { 'C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe' } else { 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' })
    & $ps -NoProfile -ExecutionPolicy Bypass -File C:\pr\leggi.ps1 $p.Id 2>&1 | ForEach-Object { Write-Host ([string]$_) }
    Stop-Process -Id $p.Id -Force
}
Stop-Process -Id $dv.Id -Force
