# esperimento: leggere dove e fermo un programma .NET (32 e 64 bit) senza fermarlo
$ErrorActionPreference = 'Continue'; $root = (Get-Location).Path; $w = 'C:\stackprova'; New-Item -ItemType Directory -Force $w | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.IO.Compression.FileSystem
foreach ($v in '0.9.180305.1', '1.0.5', '1.1.57604', '1.1.142101') {
    $f = "$w\$v.zip"; $u = "https://www.nuget.org/api/v2/package/Microsoft.Diagnostics.Runtime/$v"
    try { Invoke-WebRequest $u -OutFile $f -UseBasicParsing -ErrorAction Stop } catch { Write-Host "$v : NO $($_.Exception.Message)"; continue }
    Write-Host ("== $v  zip " + (Get-Item $f).Length + ' byte')
    [IO.Compression.ZipFile]::ExtractToDirectory($f, "$w\$v")
    Get-ChildItem "$w\$v\lib" -Recurse -File | ForEach-Object { $s = Get-AuthenticodeSignature $_.FullName; Write-Host ('   ' + $_.FullName.Substring($w.Length) + ' ' + $_.Length + ' ' + $s.Status + ' ' + [string]$s.SignerCertificate.Subject + ' ' + (Get-FileHash $_.FullName).Hash) }
    Select-String -Path (Get-ChildItem "$w\$v" -Filter *.nuspec).FullName -Pattern 'dependency |group |license|<version' | ForEach-Object { Write-Host ('   nuspec| ' + $_.Line.Trim()) }
}
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
foreach ($p in 'x86', 'x64') { & $csc /nologo /target:winexe "/platform:$p" "/out:$w\Cassa_$p.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll "$root\test\cassa_finta.cs" }
$fin = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$root\test\dispositivi_finti.ps1" -WindowStyle Hidden -PassThru; Start-Sleep 5
@'
param($dll, $id, $tid)
$ErrorActionPreference = 'Stop'; $t0 = Get-Date
[void][Reflection.Assembly]::LoadFrom($dll)
$dt = [Microsoft.Diagnostics.Runtime.DataTarget]::AttachToProcess([int]$id, [uint32]3000, [Microsoft.Diagnostics.Runtime.AttachFlag]::Passive)
try {
    'puntatori ' + [IntPtr]::Size + ', versioni CLR: ' + (@($dt.ClrVersions | ForEach-Object { $_.Version.ToString() + ' ' + $_.Flavor }) -join ', ')
    $rt = $dt.ClrVersions[0].CreateRuntime()
    foreach ($t in $rt.Threads) { if (-not $t.IsAlive) { continue }; $s = @($t.StackTrace); 'thread ' + $t.OSThreadId + $(if ($t.OSThreadId -eq [uint32]$tid) { ' <== FINESTRA' } else { '' }) + ' righe ' + $s.Count; foreach ($f in $s | Select-Object -First 30) { '     ' + $f.Kind + ' ' + $f.DisplayString } }
} finally { $dt.Dispose() }
'ms ' + [int]((Get-Date) - $t0).TotalMilliseconds
'@ | Set-Content "$w\leggi.ps1"
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class W { [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p); }'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function Premi($nome) { $h = [W]::FindWindow([NullString]::Value, 'Cassa finta - vendita'); $e = [System.Windows.Automation.AutomationElement]::FromHandle($h).FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $nome))); $j = Start-Job { param($n) Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes; $r = [System.Windows.Automation.AutomationElement]::RootElement.FindFirst('Children', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Cassa finta - vendita'))); $e = $r.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $n))); $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() } -ArgumentList $nome; Start-Sleep 6; $h }
foreach ($p in 'x86', 'x64') {
    foreach ($nome in 'Blocco interno', 'POS muto', 'Contanti', 'Errore POS') {
        $c = Start-Process "$w\Cassa_$p.exe" -ArgumentList '20' -PassThru; Start-Sleep 6
        $h = Premi $nome; $q = [uint32]0; $tid = [W]::GetWindowThreadProcessId($h, [ref]$q)
        Write-Host "######## $p - $nome - pid $($c.Id) tid $tid"
        $ps = $(if ($p -eq 'x86') { "$env:windir\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" } else { "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" })
        foreach ($v in '1.0.5', '1.1.142101') {
            $dll = Get-ChildItem "$w\$v\lib" -Recurse -Filter Microsoft.Diagnostics.Runtime.dll | Where-Object { $_.FullName -match 'net4' } | Select-Object -First 1; if (-not $dll) { continue }
            Write-Host "--- ClrMD $v $($dll.FullName)"; $o = "$w\out.txt"; $pp = Start-Process $ps -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$w\leggi.ps1", $dll.FullName, $c.Id, $tid -RedirectStandardOutput $o -RedirectStandardError "$w\err.txt" -PassThru -WindowStyle Hidden; $null = $pp.Handle; if (-not $pp.WaitForExit(30000)) { $pp.Kill(); Write-Host '   !!! troppo lento' }
            Get-Content $o | Select-Object -First 60 | ForEach-Object { Write-Host ('   ' + $_) }; Get-Content "$w\err.txt" | Select-Object -First 6 | ForEach-Object { Write-Host ('   err: ' + $_) }
        }
        if (-not $c.HasExited) { $c.Kill() }; Start-Sleep 2
    }
}
$fin.Kill()
