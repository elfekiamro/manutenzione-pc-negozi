@echo off
setlocal EnableExtensions
title Scambio - file corretto
:: Mette il file del Scambio corretto (FileProva.dll) tenendo una copia dell'originale di Fornitore.
:: Il terzo tasto riguarda la stampante Epson: quando non risponde, Il programma resta fermo 15 secondi prima dello scontrino. Si puo' portare a 6 e tornare a 15.
:: Doppio clic = finestra con i tasti.   Da comando: metti - rimetti - epson - epson15 - stato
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
$ImprontaOriginale = '99CC980A11A385C974AE939C094916A5C74E563960DE64B86B44153420C83EEF'   # FileProva.dll di Fornitore, 229.376 byte, 4/9/2026
$ImprontaCorretto  = 'D96D91308CAEF77CADB3BF113E0AFC0C628B544E06BBA41534E266A7A84725DA'    # lo stesso file con le correzioni, versione 2
$ImpronteVecchie   = @('F1200A31C38AFE2464CF9DC09694CE31AA54660F6D80A2F0BC9FEAEA431D02E4')    # versioni corrette di prima: si possono sostituire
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
$Config = $(if ($Cartella) { Join-Path $Cartella 'Programma.exe.config' } else { '' })

function Stato {
    if (-not $Dll -or -not (Test-Path -LiteralPath $Dll)) { return 'MANCA' }
    $i = Impronta $Dll
    if ($i -eq $ImprontaOriginale) { return 'ORIGINALE' }; if ($i -eq $ImprontaCorretto) { return 'CORRETTO' }; if ($ImpronteVecchie -contains $i) { return 'VECCHIO' }
    return 'ALTRO'
}
function In-Uso {
    if (@(Get-Process -Name Programma -ErrorAction SilentlyContinue).Count) { return $true }
    try { $s = [IO.File]::Open($Dll, 'Open', 'ReadWrite', 'None'); $s.Dispose(); return $false } catch [UnauthorizedAccessException] { throw } catch { return $true }
}
function Copie-Originale { @(Get-ChildItem -LiteralPath $Cartella -Filter 'FileProva*.dll' -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne $NomeDll -and (Impronta $_.FullName) -eq $ImprontaOriginale }) }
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
        if ($s -eq 'VECCHIO') { return 'NO - nella cartella non trovo la copia dell''originale di Fornitore: rimetti prima il tuo originale, poi premi di nuovo.' }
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
    if ((Stato) -eq 'CORRETTO') { return "OK - file corretto (versione 2) al suo posto. La copia dell'originale e' nella stessa cartella: $(@(Copie-Originale)[0].Name)" }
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
# attesa della stampante Epson, in Programma.exe.config: si cambia solo il numero, tutto il resto del file resta uguale byte per byte
$ModelloEpson = '(?s)(<Stampa\.Impostazioni>(?:(?!</Stampa\.Impostazioni>).)*?<setting name="ElapsedMilliseconds"[^>]*>\s*<value>)\s*(\d+)\s*(</value>)'
$Latin = [Text.Encoding]::GetEncoding(28591)
function Attesa-Epson([string]$File) {
    if (-not $File -or -not (Test-Path -LiteralPath $File)) { return 0 }
    $m = [regex]::Match($Latin.GetString([IO.File]::ReadAllBytes($File)), $ModelloEpson)
    if ($m.Success) { return [int]$m.Groups[2].Value }
    return 0
}
function Epson([bool]$Corta) {
    $ora = Attesa-Epson $Config; $copia = "$Config.prima-attesa-epson"
    if ($ora -eq 0) { return 'NO - su questo PC non trovo l''attesa della stampante Epson. Non ho toccato niente.' }
    $vuole = 6000
    if (-not $Corta) { $vuole = Attesa-Epson $copia; if ($vuole -le 6000) { $vuole = 15000 } }
    if ($ora -eq $vuole -or ($Corta -and $ora -lt 6000)) { return "OK - l'attesa della stampante e' gia' di $($ora / 1000) secondi." }
    if (In-Uso) { return 'NO - Il programma e'' aperto. Chiudilo e premi di nuovo.' }
    if ($Corta) { Copy-Item -LiteralPath $Config -Destination $copia -Force }
    $testo = $Latin.GetString([IO.File]::ReadAllBytes($Config)); $m = [regex]::Match($testo, $ModelloEpson); $n = $m.Groups[2]
    $nuovo = "$Config.nuovo"; [IO.File]::WriteAllBytes($nuovo, $Latin.GetBytes($testo.Substring(0, $n.Index) + $vuole + $testo.Substring($n.Index + $n.Length)))
    if ((Attesa-Epson $nuovo) -ne $vuole) { Remove-Item -LiteralPath $nuovo -Force; return 'NO - non sono riuscito a preparare il file. Non ho toccato niente.' }
    try { [IO.File]::Replace($nuovo, $Config, $null) } catch { Copy-Item -LiteralPath $nuovo -Destination $Config -Force; Remove-Item -LiteralPath $nuovo -Force -ErrorAction SilentlyContinue }
    if ((Attesa-Epson $Config) -eq $vuole) { return "OK - attesa della stampante: $($vuole / 1000) secondi (prima $($ora / 1000))." }
    return 'NO - il file non e'' cambiato. Chiudi Il programma e riprova.'
}
function Testo-Stato {
    $t = $(switch (Stato) { 'ORIGINALE' { 'file ORIGINALE di Fornitore' } 'CORRETTO' { 'file CORRETTO, versione 2' } 'VECCHIO' { 'file corretto VECCHIO: premi il primo tasto' } 'ALTRO' { 'un''altra versione (non si tocca)' } default { 'Scambio non trovato su questo PC' } })
    return "Adesso: $t"
}
function Testo-Epson {
    $x = Attesa-Epson $Config
    if ($x -eq 0) { return 'Stampante Epson: niente da cambiare qui' }
    if ($x -gt 6000) { return "STAMPANTE LENTA: ATTESA DA $($x / 1000) A 6 SECONDI" }
    return 'STAMPANTE: RIMETTI L''ATTESA DI PRIMA'
}
function Prova([scriptblock]$Cosa) {
    try { $r = & $Cosa } catch { $r = 'NO - ' + $_.Exception.Message }
    try { if (Test-Path -LiteralPath 'C:\Manutenzione') { Add-Content -LiteralPath 'C:\Manutenzione\scambio_corretto.log' -Value ((Get-Date).ToString('dd/MM/yyyy HH:mm:ss') + ' ' + $r) } } catch { }
    return $r
}
$az = "$env:SCAMBIO_AZIONE".Trim().ToLower()
if ($az) {
    $r = $(switch ($az) { 'metti' { Prova { Metti } } 'rimetti' { Prova { Rimetti } } 'epson' { Prova { Epson $true } } 'epson15' { Prova { Epson $false } } 'stato' { "$(Stato) - attesa stampante $(Attesa-Epson $Config)" } default { 'NO - scrivi metti, rimetti, epson, epson15 o stato' } })
    Write-Output $r; if ("$r" -like 'NO*') { exit 1 }; exit 0
}
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$w = New-Object Windows.Forms.Form; $w.Text = 'Scambio - file corretto, versione 2'; $w.ClientSize = New-Object Drawing.Size(720, 510); $w.StartPosition = 'CenterScreen'; $w.FormBorderStyle = 'FixedDialog'; $w.MaximizeBox = $false; $w.TopMost = $true
$t = New-Object Windows.Forms.Label; $t.SetBounds(20, 15, 680, 40); $t.Font = New-Object Drawing.Font('Segoe UI', 16, [Drawing.FontStyle]::Bold); $t.Text = Testo-Stato
$e = New-Object Windows.Forms.Label; $e.SetBounds(20, 60, 680, 90); $e.Font = New-Object Drawing.Font('Segoe UI', 12); $e.Text = 'Prima chiudi Il programma, poi premi il primo tasto.'
$b1 = New-Object Windows.Forms.Button; $b1.SetBounds(20, 160, 680, 80); $b1.Font = New-Object Drawing.Font('Segoe UI', 15, [Drawing.FontStyle]::Bold); $b1.Text = 'METTI IL FILE CORRETTO'; $b1.Name = 'metti'
$b2 = New-Object Windows.Forms.Button; $b2.SetBounds(20, 250, 680, 70); $b2.Font = New-Object Drawing.Font('Segoe UI', 15); $b2.Text = 'RIMETTI L''ORIGINALE DI FORNITORE'; $b2.Name = 'rimetti'
$b4 = New-Object Windows.Forms.Button; $b4.SetBounds(20, 330, 680, 70); $b4.Font = New-Object Drawing.Font('Segoe UI', 13); $b4.Text = Testo-Epson; $b4.Name = 'epson'; $b4.Enabled = ((Attesa-Epson $Config) -ne 0)
$b3 = New-Object Windows.Forms.Button; $b3.SetBounds(20, 420, 680, 70); $b3.Font = New-Object Drawing.Font('Segoe UI', 13); $b3.Text = 'Chiudi'; $b3.Name = 'chiudi'
$dopo = { param($r) $e.Text = $r; $e.ForeColor = $(if ($r -like 'OK*') { [Drawing.Color]::DarkGreen } else { [Drawing.Color]::DarkRed }); $t.Text = Testo-Stato; $b4.Text = Testo-Epson }
$b1.Add_Click({ $e.Text = 'Un momento...'; $w.Refresh(); & $dopo (Prova { Metti }) })
$b2.Add_Click({ $e.Text = 'Un momento...'; $w.Refresh(); & $dopo (Prova { Rimetti }) })
$b4.Add_Click({ $e.Text = 'Un momento...'; $w.Refresh(); $corta = ((Attesa-Epson $Config) -gt 6000); & $dopo (Prova { Epson $corta }) })
$b3.Add_Click({ $w.Close() })
$w.Controls.AddRange(@($t, $e, $b1, $b2, $b4, $b3))
[void]$w.ShowDialog()
#FINE_SCAMBIO
#INIZIO_DLL
H4sIAAAAAAAC/+1XzW8bRRT/je0EJ2lKgmiVNG3YNClEEV05jZsmUin+ihtDvlqnaYWqJGt7mixd71qzm5D0ALmAVAkQlVDVSyUO3LhwQKJCqsQ/EAkJJK49
cYUDB8SB8mZ2HduJVaSekJpZz8x7b968j9k3b59n3/sCYQAR6k+fAo/gtwT+u+1QP/raD0fxXdvuwCM2szuwuG66WkU4a8Ioa0XDth1PK3BNbNiaaWuZ+bxW
dkpc7+xsHwpkLEwBMyzSIPcJQgMdLAq0EhL1actyg1Y1LOHDId9uoDbjqxoSRuJjoEv9avPe5MMk910JrAJ/hJo7eQTP0bQ901WLEj5dh+se3/JoLkUCv1rr
ndgTsaq7JcMzAlkJ32e0N/IR+UdduKKIwIfVQNaRA3wJXXDLKQZLO4G8rgN8KRy2F6Ilgos4rUKhBVsUdJ9SQmDPKa8/NExb20dOCJoqI8t9n1GAsTM/yas6
TEP7DtEjI0jl30mxQIuMxc24HtPHYmOjk5LSAovGRVoe/JCCm+abEs57wrTXXMlxkmx8lebBa3nEwn4ID16+lstInwifkXjKcgqBXaS66/qX0NpkvP/NxnDc
9zEaXJWQyhc1mDXpwCzz51b00u1sxVk1fo6HNO4q+Gc1/qYo3UzCr7OHag8LRvl0qSvcouAd1oVzCguR9g7CrhB2iqyJYJx8ZBhjy2jDgswS+KTnDbXvhsLu
g7EThK0o7F5PO+snrA2SpxeP0YlRBSfVqGMQp1FEH44RV+B5Qvob2dn/HvtYYzpKIsP8PBv2CRdnndKGxS8ha1p8QTibBha462C+8D4veshvux4vQy96jkBq
2+O4uCDMTcPjuXLF4mVue4ZnOnaGe4ZpuZcwlBTC2F7crvC3JjB0y+RW6Wzq/Pj50dRYNk2BkZyKj8XT6XhmciKeHh8/l45lk9nU5IVsKjmBqxu2Z5b5NLcq
XLiBcj2g6mmnXCEjRZ6LTbPIXeRs0zMNy7zDlVL4Y8CelaqnDbtkcVR3XuY2F2R7KelRCBY2yJ0lUkT2c3JR+bhkWBtcml87kFRVpBRD3hZMy/S2ayLKbtER
llmo26GXLIr87iIcCHo4PHoo/eObr//89fb03cy90/r90StrGsKtp1rCGli4tbvrJYTYK93dxyLMj+Kj8gL3y+BaDB2/LozKnGNPbRV5RZ744rpwPnBZ9Ps7
N5d640/uNr73iaEaPFf95j4jbwAraUdkLGvWMG3fI859L2RFcQZa4jDJ/o8bC4UjLYfHcNiCr5P8jvb4lWEDXWaWWBN6tXa4QTXng7r6+UEoTuMS8lihcQpX
CcphHnOE52jMEizb48jv/zSrNt6uq+v3l+UZpXmJ8qIgOSbVCpxk2rhFWVO2IbVrkVYNorq0blAWNWnVVusf4dvIX0zKyBNd0IqNtSaSflE8MXouECWGOAry
DHCSLGJIE0+ZHk78HtwgVQ7VrVWU/m3y1lB8QU2PNxVPVV+GuktfZWlHpcFOTZ15tI53ibog7hpPjL7qtU75Gx3En1M2SV6bdFt1FlQlLdCag02i+6X+sLJp
hlbW1A7pQYVsl1atYR1eg+01Pv+US4SX1fu4rU7C553Gy8Q7H8gwA1uqFtjPtEknmRas4H1Knf5qCRt0Vt6BMx1uwrP/tLTDC970f6qsv1fjh0fxIrZ/AYu1
HA4AEgAA
#FINE_DLL
