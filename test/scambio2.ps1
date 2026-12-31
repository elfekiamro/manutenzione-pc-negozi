# prova di un piccolo file che scambia una libreria tenendo la copia dell'originale
$ErrorActionPreference = 'Continue'; $Q = Split-Path -Parent $MyInvocation.MyCommand.Path; $err = 0
function Esito($nome, $ok, $altro = '') { if ($ok) { "OK    $nome $altro" } else { $script:err++; "NO    $nome $altro" } }
$c = 'C:\Fornitore\Prova 6.2\FrontEnd'; New-Item -ItemType Directory -Force $c | Out-Null; $env:SCAMBIO_CARTELLA = $c; $dll = "$c\FileProva.dll"
New-Item -ItemType Directory -Force 'C:\Prove con spazi (1)' | Out-Null; $bat = 'C:\Prove con spazi (1)\scambio_prova.bat'; Copy-Item "$Q\scambio_prova.bat" $bat
Set-Content -LiteralPath $bat -Stream Zone.Identifier -Value "[ZoneTransfer]`r`nZoneId=3"
function Fai($a) { $r = cmd /c "`"$bat`" $a" 2>&1; $script:cod = $LASTEXITCODE; ($r | Out-String).Trim() -replace '\s+', ' ' }
"PowerShell $($PSVersionTable.PSVersion)  admin: $(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(544))"
$r = Fai 'metti'; Esito 'manca il file' ($r -like '*non trovo*' -and $cod -eq 1) $r
Copy-Item "$Q\FileProvaA.dll" $dll; $o = (Get-FileHash $dll).Hash; $r = Fai 'stato'; Esito 'stato originale' ($r -like '*ORIGINALE*') $r
$p = Start-Process powershell -ArgumentList '-NoProfile', '-Command', "[void][Reflection.Assembly]::LoadFrom('$dll'); Start-Sleep 25" -PassThru -WindowStyle Hidden; Start-Sleep 6
$r = Fai 'metti'; Esito 'programma aperto: non tocca' ($r -like '*aperto*' -and (Get-FileHash $dll).Hash -eq $o) $r; Stop-Process -Id $p.Id -Force; Start-Sleep 2
$r = Fai 'metti'; Esito 'metti' ($r -like '*OK - *' -and $cod -eq 0) $r; Esito 'file nuovo' ((Get-FileHash $dll).Hash -eq (Get-FileHash "$Q\FileProvaB.dll").Hash); Esito 'copia originale' ((Get-FileHash "$c\FileProva-originale.dll").Hash -eq $o)
Esito 'dice versione 2' ($r -like '*versione 2*'); $r = Fai 'stato'; Esito 'stato corretto' ($r -like '*CORRETTO*') $r
Esito 'nessun segno di Internet sul file nuovo' (-not (Get-Item $dll -Stream Zone.Identifier -ErrorAction SilentlyContinue)); $v = powershell -NoProfile -Command "Add-Type -Path '$dll'; [FileProva]::Versione()"; Esito 'si carica' ($v -eq 'corretta') $v; Esito 'nessun resto' (-not (Test-Path "$dll.nuovo"))
$r = Fai 'rimetti'; Esito 'rimetti' ($r -like '*OK - *' -and (Get-FileHash $dll).Hash -eq $o) $r
Copy-Item "$Q\FileProvaV.dll" $dll -Force; $r = Fai 'stato'; Esito 'riconosce la versione corretta di prima' ($r -like '*VECCHIO*') $r
$r = Fai 'metti'; Esito 'versione di prima: la sostituisce' ($r -like '*OK - *' -and (Get-FileHash $dll).Hash -eq (Get-FileHash "$Q\FileProvaB.dll").Hash) $r; $r = Fai 'rimetti'; Esito 'e torna all originale' ((Get-FileHash $dll).Hash -eq $o) $r
# attesa della stampante
$cfg = "$c\Programma.exe.config"; $testo = "<?xml version=`"1.0`" encoding=`"utf-8`"?>`r`n<configuration>`r`n  <altro><setting name=`"ElapsedMilliseconds`" serializeAs=`"String`"><value>15000</value></setting></altro>`r`n  <Stampa.Impostazioni>`r`n      <setting name=`"Percorso`" serializeAs=`"String`">`r`n        <value>C:\Perch$([char]0xE9)</value>`r`n      </setting>`r`n      <setting name=`"ElapsedMilliseconds`" serializeAs=`"String`">`r`n        <value>15000</value>`r`n      </setting>`r`n  </Stampa.Impostazioni>`r`n</configuration>"
$r = Fai 'epson'; Esito 'stampante: senza file di configurazione non tocca' ($r -like '*NO - *' -and $cod -eq 1) $r
[IO.File]::WriteAllText($cfg, $testo, (New-Object Text.UTF8Encoding($true))); $h = (Get-FileHash $cfg).Hash; $r = Fai 'epson'; $dopo = [IO.File]::ReadAllText($cfg); Esito 'stampante a 6 secondi' ($r -like '*OK - *6 secondi*' -and $dopo -eq ($testo.Substring(0, $testo.LastIndexOf('15000')) + '6000' + $testo.Substring($testo.LastIndexOf('15000') + 5))) $r
$r = Fai 'epson15'; Esito 'stampante di nuovo a 15, file identico' ($r -like '*15 secondi*' -and (Get-FileHash $cfg).Hash -eq $h) $r
[IO.File]::WriteAllText($dll, 'altra'); $r = Fai 'metti'; Esito 'altra versione: non tocca' ($r -like '*altra versione*' -and [IO.File]::ReadAllText($dll) -eq 'altra') $r; Copy-Item "$Q\FileProvaA.dll" $dll -Force
# la finestra con i tasti
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes; $A = [Windows.Automation.AutomationElement]
Start-Process cmd -ArgumentList '/c', "`"`"$bat`"`""; $w = $null; for ($i = 0; $i -lt 60 -and -not $w; $i++) { Start-Sleep 1; $w = $A::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition($A::NameProperty, 'Scambio - file corretto, versione 2'))); if ($w -and $w.Current.ClassName -like 'Console*') { $w = $null } }
Esito 'finestra aperta' ($null -ne $w)
function Tasti { $w.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { "$($_.Current.ControlType.ProgrammaticName)|$($_.Current.Name)|$($_.Current.BoundingRectangle)" } }
if ($w) { Tasti; Add-Type -Namespace U -Name M -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(int f, int x, int y, int d, int e);'; function Premi($n) { $b = $w.FindFirst('Descendants', (New-Object Windows.Automation.PropertyCondition($A::NameProperty, $n))); $r = $b.Current.BoundingRectangle; [void][U.M]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 300; [U.M]::mouse_event(2, 0, 0, 0, 0); [U.M]::mouse_event(4, 0, 0, 0, 0); Start-Sleep 5 }
  Premi 'METTI IL FILE CORRETTO'; Esito 'tasto metti' ((Get-FileHash $dll).Hash -eq (Get-FileHash "$Q\FileProvaB.dll").Hash); Tasti | Select-Object -First 3
  Premi 'STAMPANTE LENTA: ATTESA DA 15 A 6 SECONDI'; Esito 'tasto stampante' ([IO.File]::ReadAllText($cfg) -like '*<value>6000</value>*'); Tasti | Select-Object -Last 4; Premi "STAMPANTE: RIMETTI L'ATTESA DI PRIMA"; Esito 'tasto stampante indietro' ((Get-FileHash $cfg).Hash -eq $h)
  Premi "RIMETTI L'ORIGINALE DI FORNITORE"; Esito 'tasto rimetti' ((Get-FileHash $dll).Hash -eq $o); Tasti | Select-Object -First 3; Premi 'Chiudi'; Start-Sleep 2; $w2 = $A::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition($A::NameProperty, 'Scambio - file corretto, versione 2'))); Esito 'si chiude' ($null -eq $w2 -or $w2.Current.ClassName -like 'Console*') }
# antivirus
$mp = @(Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe', 'C:\Program Files\Windows Defender\MpCmdRun.exe' -ErrorAction SilentlyContinue)[0]; if ($mp) { $r = & $mp.FullName -Scan -ScanType 3 -File $bat -DisableRemediation 2>&1 | Out-String; "Defender: $($r.Trim() -replace '\s+', ' ')" } else { 'Defender non trovato' }
"errori: $err"; if ($err) { exit 1 }; exit 0
