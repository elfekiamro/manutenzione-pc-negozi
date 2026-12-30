@echo off
setlocal EnableExtensions
title Scambio - file corretto
:: Mette il file del Scambio corretto (FileProva.dll) tenendo una copia dell'originale di Fornitore.
:: Doppio clic = finestra con i tasti.   Da comando: metti - rimetti - stato
set "SELF=%~f0"
if /i not "%SELF:\Temp\=%"=="%SELF%" (
    echo.
    echo    Il file e' dentro uno ZIP o in una cartella temporanea.
    echo    Copialo sul Desktop e avvialo da li'.
    echo.
    pause
    exit /b 1
)
net session >nul 2>&1
if %errorlevel% equ 0 goto gia_admin
if "%~1"=="" powershell -NoProfile -Command "Start-Process -FilePath $env:SELF -Verb RunAs"
if not "%~1"=="" powershell -NoProfile -Command "Start-Process -FilePath $env:SELF -ArgumentList '%~1' -Verb RunAs"
exit /b
:gia_admin
set "SCAMBIO_AZIONE=%~1"
echo.
echo    Un momento...
powershell -NoProfile -STA -ExecutionPolicy Bypass -Command "$f=Get-Content -LiteralPath $env:SELF; $s=[array]::IndexOf($f,'#INIZIO_SCAMBIO'); $e=[array]::IndexOf($f,'#FINE_SCAMBIO'); Invoke-Expression ($f[($s+1)..($e-1)] -join [Environment]::NewLine)"
exit /b %errorlevel%
#INIZIO_SCAMBIO
$ErrorActionPreference = 'Stop'
$ImprontaOriginale = '99CC980A11A385C974AE939C094916A5C74E563960DE64B86B44153420C83EEF'   # FileProva.dll di Fornitore, versione di prova
$ImprontaCorretto  = '28A3802A1717FDCE3CD1DD657AD60928389D8F37CDDF891393463228F8448515'    # lo stesso file con le correzioni
$NomeDll = 'FileProva.dll'

function Impronta([string]$File) {
    if (-not (Test-Path -LiteralPath $File)) { return '' }
    $h = [Security.Cryptography.SHA256]::Create(); $s = [IO.File]::Open($File, 'Open', 'Read', 'ReadWrite, Delete')
    try { return ([BitConverter]::ToString($h.ComputeHash($s)) -replace '-', '') } finally { $s.Dispose() }
}
function Trova-Cartella {
    if ($env:SCAMBIO_CARTELLA) { return $env:SCAMBIO_CARTELLA }
    $c = @()
    foreach ($d in 'C:\Fornitore Software', 'D:\Fornitore Software') {
        if (Test-Path -LiteralPath $d) { $c += @(Get-ChildItem -LiteralPath $d -ErrorAction SilentlyContinue | Where-Object { $_.PSIsContainer } | ForEach-Object { Join-Path $_.FullName 'FrontEnd' }) }
    }
    $c = @($c | Where-Object { Test-Path -LiteralPath (Join-Path $_ $NomeDll) } | Sort-Object { $_ -notlike '*Prova 6.2*' })
    if ($c.Count) { return $c[0] }
    return ''
}
$Cartella = Trova-Cartella
$Dll = $(if ($Cartella) { Join-Path $Cartella $NomeDll } else { '' })

function Stato {
    if (-not $Dll -or -not (Test-Path -LiteralPath $Dll)) { return 'MANCA' }
    switch (Impronta $Dll) { $ImprontaOriginale { return 'ORIGINALE' } $ImprontaCorretto { return 'CORRETTO' } default { return 'ALTRO' } }
}
function In-Uso {
    try { $s = [IO.File]::Open($Dll, 'Open', 'ReadWrite', 'None'); $s.Dispose(); return $false } catch [UnauthorizedAccessException] { throw } catch { return $true }
}
function Copie-Originale { @(Get-ChildItem -LiteralPath $Cartella -Filter 'FileProva-originale*.dll' -ErrorAction SilentlyContinue | Where-Object { (Impronta $_.FullName) -eq $ImprontaOriginale }) }
function Metti-Al-Posto([string]$Nuovo) {
    # si scrive accanto e poi si scambia: il file vero non resta mai a meta
    try { [IO.File]::Replace($Nuovo, $Dll, $null) } catch { Copy-Item -LiteralPath $Nuovo -Destination $Dll -Force; Remove-Item -LiteralPath $Nuovo -Force -ErrorAction SilentlyContinue }
}
function Metti {
    $s = Stato
    if ($s -eq 'MANCA') { return 'NO - su questo PC non trovo FileProva.dll (qui non c''e'' il Scambio?).' }
    if ($s -eq 'CORRETTO') { return 'OK - il file corretto c''e'' gia''.' }
    if ($s -eq 'ALTRO') { $i = Get-Item -LiteralPath $Dll; return "NO - qui c'e' un'altra versione del file ($($i.Length) byte, $($i.LastWriteTime.ToString('dd/MM/yyyy'))). Non ho toccato niente: la correzione va rifatta per questa versione." }
    if (In-Uso) { return 'NO - Il programma e'' aperto. Chiudilo e premi di nuovo.' }
    if (@(Copie-Originale).Count -eq 0) {
        $copia = Join-Path $Cartella 'FileProva-originale.dll'
        if (Test-Path -LiteralPath $copia) { $copia = Join-Path $Cartella ('FileProva-originale-' + (Get-Date).ToString('yyyyMMdd-HHmmss') + '.dll') }
        Copy-Item -LiteralPath $Dll -Destination $copia
        if ((Impronta $copia) -ne $ImprontaOriginale) { return 'NO - la copia dell''originale non e'' riuscita. Non ho toccato niente.' }
    }
    $f = Get-Content -LiteralPath $env:SELF; $a = [array]::IndexOf($f, '#INIZIO_DLL'); $b = [array]::IndexOf($f, '#FINE_DLL')
    $z = New-Object IO.Compression.GZipStream((New-Object IO.MemoryStream(, [Convert]::FromBase64String(-join $f[($a + 1)..($b - 1)]))), [IO.Compression.CompressionMode]::Decompress)
    $m = New-Object IO.MemoryStream; $buf = New-Object byte[] 65536; while (($n = $z.Read($buf, 0, $buf.Length)) -gt 0) { $m.Write($buf, 0, $n) }; $z.Dispose()
    $nuovo = "$Dll.nuovo"; [IO.File]::WriteAllBytes($nuovo, $m.ToArray())
    if ((Impronta $nuovo) -ne $ImprontaCorretto) { Remove-Item -LiteralPath $nuovo -Force; return 'NO - questo file e'' rovinato, scaricalo di nuovo. Non ho toccato niente.' }
    Metti-Al-Posto $nuovo
    if ((Stato) -eq 'CORRETTO') { return "OK - file corretto al suo posto. La copia dell'originale e' nella stessa cartella: $(@(Copie-Originale)[0].Name)" }
    return 'NO - il file non e'' cambiato. Chiudi Il programma e riprova.'
}
function Rimetti {
    $s = Stato
    if ($s -eq 'MANCA') { return 'NO - su questo PC non trovo FileProva.dll.' }
    if ($s -eq 'ORIGINALE') { return 'OK - c''e'' gia'' il file originale di Fornitore.' }
    if ($s -eq 'ALTRO') { return 'NO - il file di adesso non e'' ne'' l''originale ne'' quello corretto: forse Fornitore lo ha aggiornato. Non ho toccato niente.' }
    $c = @(Copie-Originale); if ($c.Count -eq 0) { return 'NO - non trovo la copia dell''originale.' }
    if (In-Uso) { return 'NO - Il programma e'' aperto. Chiudilo e premi di nuovo.' }
    $nuovo = "$Dll.nuovo"; Copy-Item -LiteralPath $c[0].FullName -Destination $nuovo -Force; Metti-Al-Posto $nuovo
    if ((Stato) -eq 'ORIGINALE') { return 'OK - rimesso il file originale di Fornitore.' }
    return 'NO - il file non e'' cambiato. Chiudi Il programma e riprova.'
}
function Testo-Stato {
    switch (Stato) { 'ORIGINALE' { 'Adesso: file ORIGINALE di Fornitore' } 'CORRETTO' { 'Adesso: file CORRETTO' } 'ALTRO' { 'Adesso: un''altra versione (non si tocca)' } default { 'Scambio non trovato su questo PC' } }
}
function Prova([scriptblock]$Cosa) {
    try { $r = & $Cosa } catch { $r = 'NO - ' + $_.Exception.Message }
    try { if (Test-Path -LiteralPath 'C:\Manutenzione') { Add-Content -LiteralPath 'C:\Manutenzione\scambio_corretto.log' -Value ((Get-Date).ToString('dd/MM/yyyy HH:mm:ss') + ' ' + $r) } } catch { }
    return $r
}
$az = "$env:SCAMBIO_AZIONE".Trim().ToLower()
if ($az) {
    $r = $(switch ($az) { 'metti' { Prova { Metti } } 'rimetti' { Prova { Rimetti } } 'stato' { Stato } default { 'NO - scrivi metti, rimetti o stato' } })
    Write-Output $r; if ("$r" -like 'NO*') { exit 1 }; exit 0
}
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$w = New-Object Windows.Forms.Form; $w.Text = 'Scambio - file corretto'; $w.ClientSize = New-Object Drawing.Size(720, 430); $w.StartPosition = 'CenterScreen'; $w.FormBorderStyle = 'FixedDialog'; $w.MaximizeBox = $false; $w.TopMost = $true
$t = New-Object Windows.Forms.Label; $t.SetBounds(20, 15, 680, 40); $t.Font = New-Object Drawing.Font('Segoe UI', 16, [Drawing.FontStyle]::Bold); $t.Text = Testo-Stato
$e = New-Object Windows.Forms.Label; $e.SetBounds(20, 60, 680, 90); $e.Font = New-Object Drawing.Font('Segoe UI', 12); $e.Text = 'Prima chiudi Il programma, poi premi il primo tasto.'
$b1 = New-Object Windows.Forms.Button; $b1.SetBounds(20, 160, 680, 80); $b1.Font = New-Object Drawing.Font('Segoe UI', 15, [Drawing.FontStyle]::Bold); $b1.Text = 'METTI IL FILE CORRETTO'; $b1.Name = 'metti'
$b2 = New-Object Windows.Forms.Button; $b2.SetBounds(20, 250, 680, 80); $b2.Font = New-Object Drawing.Font('Segoe UI', 15); $b2.Text = 'RIMETTI L''ORIGINALE DI FORNITORE'; $b2.Name = 'rimetti'
$b3 = New-Object Windows.Forms.Button; $b3.SetBounds(20, 345, 680, 65); $b3.Font = New-Object Drawing.Font('Segoe UI', 13); $b3.Text = 'Chiudi'; $b3.Name = 'chiudi'
$dopo = { param($r) $e.Text = $r; $e.ForeColor = $(if ($r -like 'OK*') { [Drawing.Color]::DarkGreen } else { [Drawing.Color]::DarkRed }); $t.Text = Testo-Stato }
$b1.Add_Click({ $e.Text = 'Un momento...'; $w.Refresh(); & $dopo (Prova { Metti }) })
$b2.Add_Click({ $e.Text = 'Un momento...'; $w.Refresh(); & $dopo (Prova { Rimetti }) })
$b3.Add_Click({ $w.Close() })
$w.Controls.AddRange(@($t, $e, $b1, $b2, $b3))
[void]$w.ShowDialog()
#FINE_SCAMBIO
#INIZIO_DLL
H4sIAAAAAAAC/+0WS2wTR/TN2glOINShgIBSujRAIE1XNnbsmBIUf0laUqzYCfTPej1xBta77uzaYCRQpH6kqqoULlV7aNWKW3voBamIW0XVWyQOHHrogUul
HnvooeqFvpldf0qlVOJWtW+97837zPvNZ73w6joEACCI78OHALfBg1n4Z1jDd/szd7bDraGNg7fJmY2D5VXmqA1u17heVw3dsmxXrVCVNy2VWWrubEmt21Wq
jYwMH/J9FPMAZ4gCr12dutTx+wCeVbeSCEAIGcWTnRhHpHYTC8ux4uUN0KNwoTcnALPvCVPx69EukfDLEYCzmxWJ8bbBY4Dqpd+BEPJzfbzm0isu0rktfl19
tfa5uKBxatqGn8OsbzP8txQz8Jiwf9yjc9L1AKxj0PODAOQx/R1QjmIlwxMnPKoErqGn4MQ+jqQxgdohoX1z30cjGOPwPdx6waNYzvCaWMsJLKT0Yob40UXN
rbgW0WKRWDQlJANgirVG27Hr6A+pmDdWcjmzao6w+BU3wk6kY0slCA54az12emk+h3Qn8jl0PZYx7YqfL04n58qgDgnmDxKD3V7tYRkN5NkY8Fu+FTxd/wvw
DvHoIMyS+2QQLkj8O3xHnoDfiJB/QfYpg7BN4h+gjvhrEDYuuYE4rwj8AAReluPrUp5QhE1NSq6hFroRZX9IGD6FgHK4yx3FuIJT8A3DRbSL4jggJw1LLoC5
HIFPyAYk4BtyD2LkGGxAUew+eH/PLYxD4HyXE35rkvsY1uE+ctZfLFuSu7HnDvkRuSEQM0ZB6PYiHsZ4tzCrlJSkJX4F8W6Yl2Nd4rfhDWU/jMNzMELGYQek
iIZd/gk0eBJ+RvwUBEkWYqjNYg0jxJBjwx+/ADvITSkJYWXPw+y4WK/g2qN78mL//YBwCNwec3LBrjZNegpOFjlr6S6drzdMWqeWq7vMtnLU1ZnpnIJUIRFP
J+PJfDSTShaisWghnckkMvF48ngqkU1lEoXI8Ug0n0wVMrHsVGwqkU9kk8n8NGrS05FEGgrMpEVut3SoO4bNTVaBxablsjotMGpW53SralJYptzBsBTy9Qqt
Vmk17eLmrjRdClm73kAf/DS1KMdE+1RLVotytsL0ikmzeMP2NN3RkqPX+uQ5WmnWasK+JytRo8mZ2y5SXmeOSKOnW6QrJX2Fuu1FbJbzaFKyVYvU1K/IUZ/e
L1GYoarCTPTf02baiLqN0aqmCaW249J6pw/dnNKGcAxF6tigGa7NEUvi2Ws5ptcs23GZ4XREfmit07cS5S1mUMevHW8MXHpkF5jBbcdecTXZOks32w7reukk
oPW64nSqmqNmA/PsNbms8xp1HThbuUgNF+Yt5jLdZFdpmnO9/ahLuf9GDbCB40NxV7p4LgA+bH05e7ewOncz/dVn00vf34WgSkgooAIZwMHoqMS7JD62BRSy
Y2Y0Hfr26uvLe+MPPlj7XCNr726SvLbJMk+qnb05qforMCMuYHwm1WzTdJuczli06XLdnFSLzYrJjJdou2xfotZMJZnUp4ypRDQVi9PIdGoXKSvh0iXWWJZ7
05BbgyiDocDg0wN4L20Xd1OI+J/JA+K+KSu7z3G98bJt5a8YtCEmlFe5fdkRdt7XMSjuwCMep+CEkbRp2pcXMDeG5xYFQ/PWKgbE8wE4aat/zMPjvSM/0fkv
scn30IO3sjbPmeaCzizv1FIqN6mAh4fRR5gogSD8m0H1vrMnk/A//AfhTwCUKukADAAA
#FINE_DLL
