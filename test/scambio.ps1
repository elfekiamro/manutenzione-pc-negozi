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
Esito 'nessun segno di Internet sul file nuovo' (-not (Get-Item $dll -Stream Zone.Identifier -ErrorAction SilentlyContinue)); $v = powershell -NoProfile -Command "Add-Type -Path '$dll'; [FileProva]::Versione()"; Esito 'si carica' ($v -eq 'corretta') $v; Esito 'nessun resto' (-not (Test-Path "$dll.nuovo"))
$r = Fai 'rimetti'; Esito 'rimetti' ($r -like '*OK - *' -and (Get-FileHash $dll).Hash -eq $o) $r
[IO.File]::WriteAllText($dll, 'altra'); $r = Fai 'metti'; Esito 'altra versione: non tocca' ($r -like '*altra versione*' -and [IO.File]::ReadAllText($dll) -eq 'altra') $r; Copy-Item "$Q\FileProvaA.dll" $dll -Force
# la finestra con i tasti
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes; $A = [Windows.Automation.AutomationElement]
Start-Process cmd -ArgumentList '/c', "`"`"$bat`"`""; $w = $null; for ($i = 0; $i -lt 60 -and -not $w; $i++) { Start-Sleep 1; $w = $A::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition($A::NameProperty, 'Scambio - file corretto'))); if ($w -and $w.Current.ClassName -like 'Console*') { $w = $null } }
Esito 'finestra aperta' ($null -ne $w)
function Tasti { $w.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { "$($_.Current.ControlType.ProgrammaticName)|$($_.Current.Name)|$($_.Current.BoundingRectangle)" } }
if ($w) { Tasti; Add-Type -Namespace U -Name M -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(int f, int x, int y, int d, int e);'; function Premi($n) { $b = $w.FindFirst('Descendants', (New-Object Windows.Automation.PropertyCondition($A::NameProperty, $n))); $r = $b.Current.BoundingRectangle; [void][U.M]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 300; [U.M]::mouse_event(2, 0, 0, 0, 0); [U.M]::mouse_event(4, 0, 0, 0, 0); Start-Sleep 5 }
  Premi 'METTI IL FILE CORRETTO'; Esito 'tasto metti' ((Get-FileHash $dll).Hash -eq (Get-FileHash "$Q\FileProvaB.dll").Hash); Tasti | Select-Object -First 3
  Premi "RIMETTI L'ORIGINALE DI FORNITORE"; Esito 'tasto rimetti' ((Get-FileHash $dll).Hash -eq $o); Tasti | Select-Object -First 3; Premi 'Chiudi'; Start-Sleep 2; $w2 = $A::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition($A::NameProperty, 'Scambio - file corretto'))); Esito 'si chiude' ($null -eq $w2 -or $w2.Current.ClassName -like 'Console*') }
# antivirus
$mp = @(Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe', 'C:\Program Files\Windows Defender\MpCmdRun.exe' -ErrorAction SilentlyContinue)[0]; if ($mp) { $r = & $mp.FullName -Scan -ScanType 3 -File $bat -DisableRemediation 2>&1 | Out-String; "Defender: $($r.Trim() -replace '\s+', ' ')" } else { 'Defender non trovato' }
"errori: $err"; if ($err) { exit 1 }; exit 0
