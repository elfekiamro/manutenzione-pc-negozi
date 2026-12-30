# Dove e fermo il programma, dentro (le funzioni .NET), e la foto dello schermo a ogni tocco. Cassa finta a 64 e a 32 bit
$ErrorActionPreference = 'Continue'
# la parte comune con l altra prova: cassa finta, apparecchi finti, registratore installato e acceso
$t = Get-Content '.\test\registratore.ps1' -Raw; . ([scriptblock]::Create($t.Substring(0, $t.IndexOf("Titolo 'A) pagamento normale"))))
$dll = "$blocchi\Microsoft.Diagnostics.Runtime.dll"
function Rapporto($x) { [string](Get-Content ("$blocchi\" + $x.Cartella + '\RAPPORTO.txt') -Raw -Encoding UTF8) }
function Registro($rx) { @(Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match $rx }).Count }
Add-Type -AssemblyName System.Drawing
# una foto nel log, piccola: le prove si guardano da lontano
function Mostra-Foto($f, $nome) {
    if (-not (Test-Path $f)) { return }
    $i = [System.Drawing.Image]::FromFile($f); $w = [math]::Min(1300, $i.Width); $b = New-Object System.Drawing.Bitmap $i, $w, ([int]($i.Height * $w / $i.Width)); $m = New-Object IO.MemoryStream; $b.Save($m, [System.Drawing.Imaging.ImageFormat]::Jpeg); Write-Host ('      ' + $nome + ': ' + $i.Width + 'x' + $i.Height + ', ' + [math]::Round((Get-Item $f).Length / 1KB) + ' KB'); $i.Dispose(); $b.Dispose()
    $s = [Convert]::ToBase64String($m.ToArray()); for ($k = 0; $k -lt $s.Length; $k += 3000) { Write-Host ('FOTO|' + $nome + '|' + $s.Substring($k, [math]::Min(3000, $s.Length - $k))) }
}
# il rapporto dice dove era fermo, e i file ci sono
function Dentro($nome, $x, $cosa, $fun, $foto = $true) {
    if (-not $x) { return }
    $c = "$blocchi\" + $x.Cartella; $r = Rapporto $x; $d = [string](Get-Content "$c\dove_era_fermo.txt" -Raw -Encoding UTF8 -ErrorAction SilentlyContinue)
    Controlla ($nome + ': che cosa faceva e in quale funzione') ($r -match ('Dentro il programma: ' + $cosa + ', nella funzione ' + $fun))
    Controlla ($nome + ': le funzioni aperte, con il file del programma') ($r -match '--- Dove era fermo, dentro il programma ---' -and $r -match 'Come ci e arrivato' -and $r -match ('Cassa\.Main\(System\.String\[\]\)   \[' + [regex]::Escape((Split-Path $exe -Leaf)) + '\]'))
    Controlla ($nome + ': file per chi programma') ($d -match 'thread della finestra:' -and $d -match 'RunMessageLoop\(' -and $d -match 'thread \d+:')
    if ($foto) { Controlla ($nome + ': foto dei tocchi') ((Test-Path "$c\tocchi_prima.jpg") -and $r -match 'CASSA .*\(foto \d+\)') }
    Controlla ($nome + ': niente file a meta') (@(Get-ChildItem $c | Where-Object { $_.Name -like 'pila*' }).Count -eq 0)
}

Titolo '0) la libreria di Microsoft per leggere le funzioni'
for ($i = 0; $i -lt 90 -and -not (Test-Path $dll); $i++) { Start-Sleep 1 }; Start-Sleep 2
Controlla 'scaricata e controllata' ((Test-Path $dll) -and (Registro 'libreria per leggere dove si ferma TS Retail: pronta') -eq 1) ('dopo altri ' + $i + ' secondi')
Controlla 'niente file a meta' (-not (Test-Path "$blocchi\pila.zip") -and -not (Test-Path ($dll + '.tmp')))

$pausa = 'era in pausa, in un attesa scritta nel programma'; $suo = 'Cassa\.<\.ctor>b__\w+'
Titolo '1) 64 bit: fermo da solo'
$c = Cassa
foreach ($i in 1..4) { Clic $c.B['Cifra']; Start-Sleep -Milliseconds 900 }
Clic $c.B['Blocco interno']
$x = Atteso 'verdetto con la funzione' 60 'BLOCCO' 'TS RETAIL' ('Era nella funzione ' + $suo + ': ' + $pausa)
Dentro 'fermo da solo' $x $pausa $suo
if ($x) {
    $r = Rapporto $x; Controlla 'sempre nello stesso punto' ($r -match 'Letto alle [\d:, ]+: sempre nello stesso punto')
    Controlla 'cinque foto: quattro cifre e il pulsante che lo ferma' ($r -match '"Blocco interno".*\(foto 5\)' -and $r -match 'gli ultimi 5 prima del problema')
    Get-Content ("$blocchi\" + $x.Cartella + '\dove_era_fermo.txt') -Encoding UTF8 | Select-Object -First 60 | ForEach-Object { Write-Host ('      # ' + $_) }
    Mostra-Foto ("$blocchi\" + $x.Cartella + '\tocchi_prima.jpg') 'tocchi1'
}
Titolo '2) in un ciclo'
# (a 64 bit la funzione di un thread che lavora senza mai aspettare si legge solo per fortuna: una volta su 80. A 32 bit, come TS Retail, si: guarda il punto 7)
Clic $c.B['Ciclo']
$x = Atteso 'ciclo' 60 'BLOCCO' 'TS RETAIL' 'stava lavorando da solo'
if ($x -and $x.Testo -match 'Era nella funzione') { Dentro 'ciclo' $x 'stava lavorando' $suo } elseif ($x) { Controlla 'ciclo: dice che non e riuscito a leggere la funzione' ((Rapporto $x) -match 'Dentro il programma: stava lavorando, ma non sono riuscito a leggere in quale funzione') }
Titolo '3) database fermo, senza passare dalla rete'
Clic $c.B['Database fermo']
$x = Atteso 'colpa al database' 60 'BLOCCO' 'DATABASE' ('aspettava una risposta dal database \(funzione ' + $suo + '\)')
Dentro 'database' $x 'aspettava il database' $suo
Titolo '4) il POS risponde e poi resta fermo; prima scrivono una password'
Clic $c.B['Password']; Start-Sleep 1; Clic $c.B['Paga normale']; Start-Sleep 16
Clic $c.B['Paga e si blocca']
$x = Atteso 'POS risposto, poi fermo' 70 'BLOCCO' 'TS RETAIL' ('POS.*Era nella funzione ' + $suo + ': ' + $pausa)
Dentro 'dopo il POS' $x $pausa $suo
if ($x) {
    $r = Rapporto $x; Controlla 'della password non salva quale tasto, ne la foto' ($r -match 'stava scrivendo una password: non registro quale tasto\)\r?\n' -and $r -notmatch 'Paga normale' -and $r -match '"Password".*\(foto')
    Mostra-Foto ("$blocchi\" + $x.Cartella + '\tocchi_prima.jpg') 'tocchi4'
}
Titolo '5) messaggio di errore'
Clic $c.B['Password']; Start-Sleep 1; Clic $c.B['Errore POS']
$x = Atteso 'errore' 30 'ERRORE' 'POS' 'Errore di comunicazione'
if ($x) { $r = Rapporto $x; Controlla 'foto dei tocchi anche per gli errori' ((Test-Path ("$blocchi\" + $x.Cartella + '\tocchi_prima.jpg')) -and $r -match '"Errore POS".*\(foto \d+\)' -and $r -match 'tocchi_prima\.jpg: ') }
Tasto 0x0D; Start-Sleep 2; $c.P.CloseMainWindow() | Out-Null; Start-Sleep 6

Titolo '6) chiusa da Task Manager mentre era ferma'
$c = Cassa 60; Start-Sleep 135; Clic $c.B['Blocco interno']; Start-Sleep 11
Start-Process taskmgr.exe; Start-Sleep 7; Stop-Process -Id $c.P.Id -Force
$x = Atteso 'chiusa a mano' 60 'BLOCCO CHIUSO A MANO' 'TS RETAIL' ('Era nella funzione ' + $suo + ': ' + $pausa)
Get-Process Taskmgr -ErrorAction SilentlyContinue | Stop-Process -Force
Dentro 'chiusa a mano' $x $pausa $suo
Start-Sleep 15; $em = [string](Get-Content $env:REG_EMAIL -Raw -ErrorAction SilentlyContinue)
Controlla 'email con foto, tocchi e funzioni' ($em -match 'blocco chiuso a mano' -and $em -match 'Allegati: schermo\.jpg, tocchi_prima\.jpg, dove_era_fermo\.txt')

Titolo '7) cassa a 32 bit'
$exe = 'C:\TeamSystem\TSRetail\CassaFinta32.exe'
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /target:winexe /platform:x86 "/out:$exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll "$root\test\cassa_finta.cs"
$c = Cassa; Start-Sleep 38; Clic $c.B['Blocco interno']
$x = Atteso '32 bit: verdetto con la funzione' 60 'BLOCCO' 'TS RETAIL' ('Era nella funzione ' + $suo + ': ' + $pausa)
Dentro '32 bit' $x $pausa $suo
Clic $c.B['Ciclo']
$x = Atteso '32 bit: in un ciclo' 60 'BLOCCO' 'TS RETAIL' ('stava lavorando da solo .*Era nella funzione ' + $suo + ': stava lavorando')
Dentro '32 bit, ciclo' $x 'stava lavorando' $suo
$c.P.CloseMainWindow() | Out-Null; Start-Sleep 6
$c = Cassa 85; Clic $c.B['POS muto']   # (le prove partono dopo 60 secondi; la prima lettura a 32 bit su un disco lento ne prende anche 12)
$x = Atteso '32 bit: POS muto, la colpa resta al POS' 130 'BLOCCO' 'POS' 'non ha mandato l esito|non ha ancora mandato l esito'
if ($x) { Controlla 'nel verdetto del POS niente funzione' ($x.Testo -notmatch 'Era nella funzione') }
Dentro '32 bit, POS' $x 'aspettava una risposta dalla rete' 'Cassa\.Pos'
$c.P.CloseMainWindow() | Out-Null; Start-Sleep 6

Controlla 'lettura di prova con la cassa che va' ((Registro 'prova: funzioni di CassaFinta.* lette, in') -ge 1)
Titolo '8) libreria rovinata: il rapporto si fa lo stesso, poi la riscarica'
Set-Content $dll 'rovinata'; $c = Cassa; Start-Sleep 38; Clic $c.B['Blocco interno']
$x = Atteso 'senza funzione' 60 'BLOCCO' 'TS RETAIL' 'era fermo da solo'
if ($x) { Controlla 'come prima, senza la funzione' ($x.Testo -notmatch 'Era nella funzione' -and (Rapporto $x) -match 'non letto: libreria rovinata') }
Controlla 'tolta' (-not (Test-Path $dll))
Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $reg = AvviaRegistratore 'c'
for ($i = 0; $i -lt 120 -and -not (Test-Path $dll); $i++) { Start-Sleep 1 }; Controlla 'riscaricata' (Test-Path $dll) ('dopo ' + $i + ' secondi'); Start-Sleep 38
Clic $c.B['Blocco interno']
$x = Atteso 'di nuovo con la funzione' 60 'BLOCCO' 'TS RETAIL' ('Era nella funzione ' + $suo + ': ' + $pausa)
$c.P.CloseMainWindow() | Out-Null; Start-Sleep 5

Titolo 'Errori del registratore, elenco e file per l assistenza'
Controlla 'registratore ancora acceso' (-not $reg.HasExited)
$e = @(Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue); Controlla 'nessun errore' ($e.Count -eq 0); $e | Select-Object -First 40 | Write-Host
$min = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { [string]$_.Resources -match 'registratore|Manutenzione' }); Controlla 'Defender non segnala niente' ($min.Count -eq 0) ($min | ForEach-Object { [string]$_.Resources })
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -notmatch 'debug:' } | Write-Host
$l = Bat 31; $l | Select-Object -First 30 | Write-Host; Controlla 'elenco: dove si ferma piu spesso' ([bool]($l -match 'Dove si ferma TS Retail \(funzioni del programma\): Cassa'))
Bat 29 | Write-Host
$z = Get-ChildItem ([Environment]::GetFolderPath('Desktop')) -Filter 'Blocchi_cassa_*.zip' | Select-Object -First 1
if ($z) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem; $za = [IO.Compression.ZipFile]::OpenRead($z.FullName); $nz = @($za.Entries | ForEach-Object { $_.Name }); Write-Host ('   zip ' + [math]::Round($z.Length / 1MB, 1) + ' MB: ' + (@($nz | Group-Object | ForEach-Object { $_.Name + ' x' + $_.Count }) -join ', '))
    $sr = New-Object IO.StreamReader((@($za.Entries | Where-Object { $_.Name -eq '0_LEGGIMI.txt' })[0]).Open()); $le = $sr.ReadToEnd(); $sr.Close(); $za.Dispose(); $le -split "`n" | Select-Object -First 30 | ForEach-Object { Write-Host ('      | ' + $_.TrimEnd()) }
}
Controlla 'nello zip ci sono foto dei tocchi e funzioni' ($nz -contains 'tocchi_prima.jpg' -and $nz -contains 'dove_era_fermo.txt' -and $le -match 'tocchi_prima\.jpg' -and $le -match 'Dove si ferma TS Retail')
Bat 30 | Write-Host
New-Item -ItemType Directory -Force risultati | Out-Null; Copy-Item $blocchi -Destination risultati -Recurse -Force; Get-ChildItem risultati -Recurse -Include '*.dmp', 'procdump*', '*.dll' | Remove-Item -Force
Stop-Process -Id $fin.Id -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
