# Esperimenti (solo per capire come si comporta Windows, non e un test)
$ErrorActionPreference = 'Continue'
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$d = Join-Path $env:TEMP 'esp'; New-Item -ItemType Directory -Force $d | Out-Null

Titolo '1) eventi di errore con WerSvc spento'
@'
using System; using System.Runtime.InteropServices; using System.Windows.Forms; using System.Threading;
class P {
  [DllImport("kernel32.dll")] static extern void RaiseException(uint c, uint f, uint n, IntPtr a);
  [STAThread] static void Main(string[] a) {
    if (a[0] == "net") throw new InvalidOperationException("errore finto di prova");
    if (a[0] == "nat") { RaiseException(0xC0000005, 1, 0, IntPtr.Zero); }
    if (a[0] == "blocco") { var f = new Form(); f.Text = "Finta bloccata"; f.Shown += (s, e) => Thread.Sleep(600000); Application.Run(f); }
  }
}
'@ | Set-Content "$d\crash.cs"
& $csc /nologo /target:exe /out:"$d\crash_finto.exe" /r:System.Windows.Forms.dll "$d\crash.cs"
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class U { [DllImport("user32.dll", SetLastError=true)] public static extern bool EndTask(IntPtr h, bool shut, bool force);
 [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i); }
"@
function ProvaCrash($nome) {
    foreach ($m in 'net', 'nat', 'blocco') {
        $t0 = (Get-Date).AddSeconds(-1)
        $p = Start-Process "$d\crash_finto.exe" -ArgumentList $m -PassThru; $null = $p.Handle
        if ($m -eq 'blocco') { Start-Sleep 12; $p.Refresh(); $r = [U]::EndTask($p.MainWindowHandle, $false, $true); Write-Host ('   EndTask: ' + $r) }
        if (-not $p.WaitForExit(60000)) { Write-Host '   non finito'; Stop-Process -Id $p.Id -Force }
        Start-Sleep 4
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $t0 } -ErrorAction SilentlyContinue | Where-Object { $_.Id -in 1000, 1001, 1002, 1026 -and [string]$_.Message -match 'crash_finto' } | ForEach-Object { $_.ProviderName + ' ' + $_.Id })
        Write-Host ('   ' + $nome + ' / ' + $m + ': codice ' + $p.ExitCode + ', eventi: ' + ($ev -join ', '))
    }
}
$w = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' -ErrorAction SilentlyContinue
Write-Host ('   impostazioni WER del runner: Disabled=' + $w.Disabled + ' DontShowUI=' + $w.DontShowUI + ' servizio ' + (Get-Service WerSvc).Status + '/' + (Get-Service WerSvc).StartType)
ProvaCrash 'come trovato'
$k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'
New-Item $k -Force | Out-Null; New-ItemProperty $k -Name Disabled -Value 1 -PropertyType DWord -Force | Out-Null
ProvaCrash 'criterio Disabled=1, servizio come trovato'
& sc.exe stop WerSvc | Out-Null; & sc.exe config WerSvc start= disabled | Out-Null
ProvaCrash 'criterio Disabled=1 + servizio disattivato'
Remove-ItemProperty $k -Name Disabled
ProvaCrash 'solo servizio disattivato'
& sc.exe config WerSvc start= demand | Out-Null

Titolo '2) OCR di Windows'
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime, System.Drawing, System.Windows.Forms
    [void][Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
    [void][Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
    [void][Windows.Storage.StorageFile, Windows.Foundation, ContentType = WindowsRuntime]
    Write-Host ('   lingue OCR: ' + (([Windows.Media.Ocr.OcrEngine]::AvailableRecognizerLanguages | ForEach-Object { $_.LanguageTag }) -join ', '))
    $asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
    function Aspetta($op, $tipo) { $t = $asTask.MakeGenericMethod($tipo).Invoke($null, @($op)); [void]$t.Wait(15000); $t.Result }
    $bmp = New-Object System.Drawing.Bitmap 700, 200; $g = [System.Drawing.Graphics]::FromImage($bmp); $g.Clear([System.Drawing.Color]::White)
    $g.DrawString("Errore di comunicazione con il POS`nTempo scaduto (timeout)", (New-Object System.Drawing.Font('Segoe UI', 22)), [System.Drawing.Brushes]::Black, 20, 30)
    $f = "$d\ocr.png"; $bmp.Save($f); $g.Dispose(); $bmp.Dispose()
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $file = Aspetta ([Windows.Storage.StorageFile]::GetFileFromPathAsync($f)) ([Windows.Storage.StorageFile])
    $st = Aspetta ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    $dec = Aspetta ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($st)) ([Windows.Graphics.Imaging.BitmapDecoder])
    $sb = Aspetta ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
    $eng = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
    Write-Host ('   motore: ' + $(if ($eng) { $eng.RecognizerLanguage.LanguageTag } else { 'NESSUNO' }))
    $res = Aspetta ($eng.RecognizeAsync($sb)) ([Windows.Media.Ocr.OcrResult])
    Write-Host ('   testo letto in ' + $sw.ElapsedMilliseconds + ' ms: ' + (($res.Lines | ForEach-Object { $_.Text }) -join ' / '))
} catch { Write-Host ('   OCR non disponibile: ' + $_.Exception.Message) }

Titolo '3) procdump con clone (-r)'
$zf = "$d\Procdump.zip"; [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
Invoke-WebRequest 'https://download.sysinternals.com/files/Procdump.zip' -OutFile $zf -UseBasicParsing
Expand-Archive $zf "$d\pd" -Force
$p = Start-Process powershell.exe -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 300' -PassThru -WindowStyle Hidden; Start-Sleep 5
$sw = [Diagnostics.Stopwatch]::StartNew(); & "$d\pd\procdump64.exe" -accepteula -ma -r $p.Id "$d\clone.dmp" 2>&1 | ForEach-Object { '   | ' + $_ } | Write-Host; Write-Host ('   -ma -r: ' + $sw.ElapsedMilliseconds + ' ms')
$sw.Restart(); & "$d\pd\procdump64.exe" -accepteula -ma $p.Id "$d\normale.dmp" 2>&1 | Out-Null; Write-Host ('   -ma normale: ' + $sw.ElapsedMilliseconds + ' ms')
Get-ChildItem $d -Filter '*.dmp' | ForEach-Object { Write-Host ('   ' + $_.Name + ' ' + [math]::Round($_.Length / 1MB) + ' MB') }
Stop-Process -Id $p.Id -Force
Write-Host ('   schermo touch (SM_DIGITIZER): ' + [U]::GetSystemMetrics(94) + ', tocchi massimi ' + [U]::GetSystemMetrics(95))

Titolo '4) LocalDB per provare gli eventi SQL'
& SqlLocalDB.exe info 2>&1 | Write-Host
& SqlLocalDB.exe versions 2>&1 | Write-Host
exit 0
