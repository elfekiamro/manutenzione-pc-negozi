# Pulsante "!" > CHIUDI E RIAPRI TS RETAIL, tutto a tocchi: salva le prove, chiude la cassa bloccata, la riapre uguale, e avvisa se c e un pagamento da controllare
$ErrorActionPreference = 'Continue'
$t = Get-Content '.\test\registratore.ps1' -Raw; . ([scriptblock]::Create($t.Substring(0, $t.IndexOf("Titolo 'A) pagamento normale"))))
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class Fin2 { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); }'
# Il dito. Quando davanti c e la finestra "Non risponde" (la disegna Windows) i tocchi finti di un programma normale vengono scartati, quelli veri no:
# per provare davvero il pulsante "!" li fa un processo di sistema
$t1 = $t.IndexOf('Add-Type -TypeDefinition @"'); $dito = $t.Substring($t1, $t.IndexOf("`n" + '"@', $t1) + 3 - $t1) + @'

[void][T]::InitializeTouchInjection(1, 1); Set-Content C:\dito_pronto.txt ok
while ($true) { if (Test-Path C:\dito.txt) { $x = @([string](Get-Content C:\dito.txt -TotalCount 1) -split ','); Remove-Item C:\dito.txt; if ($x.Count -eq 2) { Set-Content C:\dito_fatto.txt ([T]::Tocca([int]$x[0], [int]$x[1])) } }; Start-Sleep -Milliseconds 40 }
'@
Set-Content C:\dito.ps1 $dito -Encoding ASCII
Invoke-WebRequest 'https://download.sysinternals.com/files/PSTools.zip' -OutFile "$env:TEMP\pstools.zip" -UseBasicParsing; Expand-Archive "$env:TEMP\pstools.zip" "$env:TEMP\pstools" -Force
& "$env:TEMP\pstools\PsExec64.exe" -accepteula -nobanner -s -i (Get-Process -Id $PID).SessionId -d powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\dito.ps1 2>&1 | Out-Null
for ($i = 0; $i -lt 40 -and -not (Test-Path C:\dito_pronto.txt); $i++) { Start-Sleep -Milliseconds 500 }; Controlla 'il dito di prova e pronto' (Test-Path C:\dito_pronto.txt)
function Tocco($q) { Remove-Item C:\dito_fatto.txt -Force -ErrorAction SilentlyContinue; Set-Content C:\dito.tmp ([string]$q[0] + ',' + $q[1]); Move-Item C:\dito.tmp C:\dito.txt -Force; for ($i = 0; $i -lt 60 -and -not (Test-Path C:\dito_fatto.txt); $i++) { Start-Sleep -Milliseconds 50 }; [string](Get-Content C:\dito_fatto.txt -ErrorAction SilentlyContinue) }
function Rapporto($x) { [string](Get-Content ("$blocchi\" + $x.Cartella + '\RAPPORTO.txt') -Raw -Encoding UTF8) }
function Registro($rx) { @(Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -match $rx }).Count }
function FotoSchermo($nome) {
    $s = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $b = New-Object System.Drawing.Bitmap $s.Width, $s.Height; $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0, 0, 0, 0, $b.Size); $g.Dispose(); $m = New-Object IO.MemoryStream; $b.Save($m, [System.Drawing.Imaging.ImageFormat]::Jpeg); $b.Dispose()
    $x = [Convert]::ToBase64String($m.ToArray()); for ($k = 0; $k -lt $x.Length; $k += 3000) { Write-Host ('FOTO|' + $nome + '|' + $x.Substring($k, [math]::Min(3000, $x.Length - $k))) }
}
$radice = [System.Windows.Automation.AutomationElement]::RootElement; $titolo = 'Cassa bloccata: cosa e successo?'
# (cercata per titolo: mentre la cassa e bloccata una ricerca tra tutte le finestre resta ferma ad aspettarla)
function Finestra { $h = [T]::FindWindow([NullString]::Value, $titolo); if ($h -ne [IntPtr]::Zero) { [System.Windows.Automation.AutomationElement]::FromHandle($h) } }
$esclama = Centro (Trova $radice 'Segnala blocco cassa' 'Children')
function ApriNota {
    $z = Tocco $esclama; if ($z -ne 'True/True') { Write-Host ('   tocco sul !: ' + $z) }; $n = $null
    for ($i = 0; $i -lt 40 -and -not $n; $i++) { Start-Sleep -Milliseconds 700; $n = Finestra }; Start-Sleep 1; $n
}
# un pulsante della finestra, cercato per una parte del nome (alcuni hanno due righe)
function Pulsante($rx, $sec = 12) {
    for ($i = 0; $i -lt $sec * 2; $i++) {
        $n = Finestra; if ($n) { $c = $n.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition); foreach ($e in $c) { if ($e.Current.Name -match $rx -and $e.Current.IsEnabled -and -not $e.Current.IsOffscreen) { return $e } } }
        Start-Sleep -Milliseconds 500
    }
}
function Premi($rx, $sec = 12) { $e = Pulsante $rx $sec; if (-not $e) { $script:no++; Write-Host ('   !!! NO pulsante non trovato: ' + $rx); return $false }; [void](Tocco (Centro $e)); Start-Sleep 1; $true }
function Scritte { $n = Finestra; if (-not $n) { return '' }; $c = $n.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition); (@(foreach ($e in $c) { if (-not $e.Current.IsOffscreen) { $e.Current.Name } }) -join ' | ') }
function Aspetta($rx, $sec) { for ($i = 0; $i -lt $sec * 2; $i++) { $x = Scritte; if ($x -match $rx) { return $x }; Start-Sleep -Milliseconds 500 }; Write-Host ('   scritte: ' + $x); '' }
function Cassa2($vecchia) { for ($i = 0; $i -lt 60; $i++) { $p = Get-Process CassaFinta -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $vecchia -and $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1; if ($p) { return $p }; Start-Sleep -Milliseconds 500 } }
function CassaPronta($sec) { $x = Cassa $sec; Start-Sleep 36; $x }
# la cassa riaperta: stessi argomenti, stessa cartella, priorita normale
function Uguale($nome, $p, $sec) {
    $w = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $p.Id); $pa = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $w.ParentProcessId)
    Controlla ($nome + ': aperta come prima') ($w.CommandLine -match ('CassaFinta\.exe" ' + $sec + '\s*$') -and $p.PriorityClass -eq 'Normal') ($w.CommandLine + ', priorita ' + $p.PriorityClass + ', padre ' + $pa.Name)
}
function Chiudi2 { Get-Process CassaFinta -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 25; $null = @(Nuove 1) }
for ($i = 0; $i -lt 60 -and -not (Test-Path "$blocchi\Microsoft.Diagnostics.Runtime.dll"); $i++) { Start-Sleep 1 }

Titolo '1) bloccata: la chiude e la riapre'
$c = CassaPronta 90; $v = $c.P.Id; Clic $c.B['Blocco interno']; Start-Sleep 10
$n = ApriNota; Controlla 'finestra aperta' ([bool]$n)
[void](Tocco $esclama); Start-Sleep 6; Controlla 'toccato due volte: una finestra sola' (@(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'registratore\.ps1"? nota' }).Count -eq 1)
if ($n) { $r = $n.Current.BoundingRectangle; Controlla 'sta nello schermo' ($r.Top -ge 0 -and $r.Bottom -le [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Height) ([string]$r) }
$b = Pulsante 'CHIUDI E RIAPRI TS RETAIL'; Start-Sleep 1; FotoSchermo 'nota1'
if (Premi 'CHIUDI E RIAPRI TS RETAIL') { Controlla 'chiede conferma e dice da quanto non risponde' ([bool](Aspetta 'TS Retail non risponde da \d+ secondi' 5)); FotoSchermo 'nota2' }
$t0 = Get-Date
if (Premi 'SI, CHIUDI E RIAPRI') { Start-Sleep 1; FotoSchermo 'nota3' }
$x = Aspetta 'Fatto, TS Retail si sta riaprendo' 60; Controlla 'fatto' ([bool]$x) ('dopo ' + [int]((Get-Date) - $t0).TotalSeconds + ' secondi')
$p = Cassa2 $v; Controlla 'quella vecchia e chiusa, la nuova e aperta' ($c.P.HasExited -and $p)
if ($p) { Uguale 'bloccata' $p 90 }
$x = Atteso 'rapporto' 60 'BLOCCO CHIUSO A MANO' 'TS RETAIL' 'Era nella funzione Cassa'
if ($x) { $r = Rapporto $x; Controlla 'dice come e stata chiusa' ($r -match 'Come finisce: +chi e alla cassa lo ha chiuso e riaperto con il pulsante'); Controlla 'la copia della memoria e intera' (@(Get-ChildItem ("$blocchi\" + $x.Cartella) -Filter '*.dmp' | Where-Object { $_.Length -gt 20MB }).Count -eq 1) }
Start-Sleep 9; Controlla 'la finestra si chiude da sola e la cassa e davanti' (-not (Finestra) -and [T]::FindWindow([NullString]::Value, 'Cassa finta - vendita') -eq [Fin2]::GetForegroundWindow())
Chiudi2

Titolo '2) sta aspettando il POS: avvisa'
$c = CassaPronta 60; $v = $c.P.Id; Clic $c.B['POS muto']; Start-Sleep 9; $n = ApriNota
if (Premi 'CHIUDI E RIAPRI TS RETAIL') {
    Controlla 'dice di aspettare il cliente' ([bool](Aspetta 'TS Retail aspetta ancora la risposta di "POS muto" dalle [\d:]+\. Guarda il POS: ha gia finito' 6)); FotoSchermo 'nota4'
    [void](Premi 'STA ANCORA PAGANDO'); Controlla 'aspetto: torna indietro e non chiude' ((Pulsante 'CHIUDI E RIAPRI TS RETAIL') -and -not $c.P.HasExited)
    [void](Premi 'CHIUDI E RIAPRI TS RETAIL'); [void](Premi 'SBLOCCA LO STESSO')
    $x = Aspetta 'ripartito senza chiuderlo.*Stava aspettando "POS muto": guarda li se il cliente ha pagato' 60; Controlla 'sbloccata senza chiuderla, e dice di guardare il POS' ([bool]$x -and -not $c.P.HasExited); FotoSchermo 'nota5'
    Start-Sleep 10; Controlla 'questo avviso resta finche non lo toccano' ([bool](Finestra)); [void](Premi '^OK$')
}
$x = Atteso 'rapporto' 60 'SEGNALATO' 'POS' 'non ha ancora mandato l esito'; Chiudi2

Titolo '3) il POS ha detto si, lo scontrino non e uscito'
$c = CassaPronta 90; $v = $c.P.Id; Clic $c.B['Paga e si blocca']; Start-Sleep 17; $n = ApriNota
[void](Premi 'Pagamento con bancomat: POS ok')
if ((Premi 'CHIUDI E RIAPRI TS RETAIL') -and (Premi 'SI, CHIUDI E RIAPRI')) { $x = Aspetta 'Il POS aveva gia risposto alle [\d:]+ e non vedo passare lo scontrino' 60; Controlla 'dice di controllare lo scontrino' ([bool]$x); [void](Premi '^OK$') }
$x = Atteso 'rapporto' 60 'BLOCCO CHIUSO A MANO' 'TS RETAIL' 'POS carte. ha risposto alle'
Start-Sleep 6; if ($x) { Controlla 'la nota toccata prima e nel rapporto' ((Rapporto $x) -match 'Chi era alla cassa dice:.*POS ok, scontrino NON stampato') }
Chiudi2

Titolo '4) intanto e ripartita: non la chiude. Risponde: la chiude con le buone'
$c = CassaPronta 20; $v = $c.P.Id; $n = ApriNota
Set-Content "$blocchi\chiudi.txt" "$v|1"; Start-Sleep 12
Controlla 'ripartita: non chiusa' (-not $c.P.HasExited -and [string](Get-Content "$blocchi\riaperto.txt" -ErrorAction SilentlyContinue) -match '^ripartito\|')
if (Premi 'CHIUDI E RIAPRI TS RETAIL') { Controlla 'dice che per Windows risponde' ([bool](Aspetta 'Per Windows TS Retail risponde ancora' 5)); [void](Premi 'NO, TORNA INDIETRO'); [void](Premi 'CHIUDI E RIAPRI TS RETAIL'); [void](Premi 'SI, CHIUDI E RIAPRI') }
$x = Aspetta 'Fatto, TS Retail si sta riaprendo' 60; $cod = $null; try { $cod = $c.P.ExitCode } catch { }
Controlla 'chiusa senza forzare' ([bool]$x -and $cod -eq 0) ('codice ' + $cod)
$p = Cassa2 $v; if ($p) { Uguale 'risponde' $p 20 }
$x = @(Nuove 60) | Where-Object { $_.Tipo -eq 'BLOCCO CHIUSO A MANO' } | Select-Object -First 1; Controlla 'rapporto' ([bool]$x) ([string]$x.Colpa + ': ' + $x.Testo); Chiudi2

Titolo '5) dall icona sul desktop, e la strada di riserva (senza il desktop di Windows)'
Stop-Process -Id $reg.Id -Force; Start-Sleep 2; $env:REG_DESKTOP = '0'; $reg = AvviaRegistratore 'd'; Start-Sleep 25
$c = CassaPronta 90; $v = $c.P.Id; Clic $c.B['Blocco interno']; Start-Sleep 9
$lnk = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'Cassa bloccata - segnala.lnk')); Start-Process $lnk.TargetPath -ArgumentList $lnk.Arguments -WindowStyle Hidden
if ((Premi 'CHIUDI E RIAPRI TS RETAIL' 30) -and (Premi 'SI, CHIUDI E RIAPRI')) { $x = Aspetta 'Fatto, TS Retail si sta riaprendo' 80; Controlla 'riaperta con una attivita di Windows' ([bool]$x) }
$p = Cassa2 $v; if ($p) { Uguale 'riserva' $p 90 }
Controlla 'attivita tolta' (-not (Get-ScheduledTask -TaskName 'Riapri cassa' -ErrorAction SilentlyContinue))
$x = Atteso 'rapporto' 60 'BLOCCO CHIUSO A MANO' 'TS RETAIL' '.'
Titolo '6) nessuna cassa aperta: il pulsante non si accende'
Get-Process CassaFinta -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 12; $null = @(Nuove 1); $n = ApriNota; Start-Sleep 14
Controlla 'pulsante spento' ((Scritte) -match 'Tocca quello che e successo' -and -not (Pulsante 'CHIUDI E RIAPRI TS RETAIL' 1)); FotoSchermo 'nota6'; [void](Premi 'ANNULLA')

Titolo 'Errori del registratore'
Controlla 'registratore ancora acceso' (-not $reg.HasExited)
$e = @(Get-Content (Join-Path $env:TEMP 'reg_err*.txt') -ErrorAction SilentlyContinue); Controlla 'nessun errore' ($e.Count -eq 0); $e | Select-Object -First 40 | Write-Host
$min = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { [string]$_.Resources -match 'registratore|Manutenzione' }); Controlla 'Defender non segnala niente' ($min.Count -eq 0) ($min | ForEach-Object { [string]$_.Resources })
Get-Content "$blocchi\registro_*.txt" | Where-Object { $_ -notmatch 'debug:' } | Write-Host
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*C:\dito.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Bat 30 | Write-Host
Stop-Process -Id $fin.Id -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
