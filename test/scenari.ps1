# Scenari in piu, su un Windows pulito SENZA SQL e in ITALIANO:
# nome del file strano, tasti sbagliati nel menu, due avvii insieme, FAI TUTTO senza SQL, versione di Windows finita,
# ripristino, controllo PSScriptAnalyzer
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$orig = Join-Path $root 'manutenzione_negozi.bat'
$ris = Join-Path $root 'risultati'
New-Item -ItemType Directory -Force $ris | Out-Null
$M = 'C:\Manutenzione'
$logf = "$M\log_$env:COMPUTERNAME.txt"
$righe = Get-Content $orig
$script:falliti = 0
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:falliti++ } }
function Lancia($file, $arg, $tasti, $secondi, $nome) {
    $out = Join-Path $ris ('out_' + $nome + '.txt'); $inp = Join-Path $env:TEMP ('in_' + $nome + '.txt')
    if ($null -ne $tasti) { $env:NEGOZIO_FINESTRA = '1'; Set-Content $inp -Value $tasti -Encoding ASCII } else { Set-Content $inp -Value '' -Encoding ASCII }
    $t0 = Get-Date
    $errf = $out + '.errori.txt'
    $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $file + '" ' + $arg + '"') -RedirectStandardInput $inp -RedirectStandardOutput $out -RedirectStandardError $errf -NoNewWindow -PassThru
    $finito = $p.WaitForExit($secondi * 1000)
    if (-not $finito) {
        Write-Host ('   !!! BLOCCATO: fermato dopo ' + $secondi + ' secondi')
        Get-CimInstance Win32_Process | Where-Object { $_.ParentProcessId -eq $p.Id } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
    }
    Remove-Item Env:\NEGOZIO_FINESTRA -ErrorAction SilentlyContinue
    $o = @(@(Get-Content $out -ErrorAction SilentlyContinue) + @(Get-Content $errf -ErrorAction SilentlyContinue | ForEach-Object { 'STDERR: ' + $_ }) | Where-Object { $_ -ne '' } | ForEach-Object { $_ -replace [char]12, '' })
    $o | ForEach-Object { '   | ' + $_ } | Write-Host
    Write-Host ('   (' + $nome + ': ' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min, finito da solo: ' + $finito + ', codice ' + $(if ($finito) { $p.ExitCode } else { '-' }) + ')')
    [pscustomobject]@{ Finito = $finito; Righe = $o; Testo = ($o -join "`n") }
}
function ValoriWU { $k = Get-Item -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue; foreach ($n in 'TargetReleaseVersion', 'ProductVersion', 'TargetReleaseVersionInfo', 'ExcludeWUDriversInQualityUpdate') { $n + '=' + $(if ($k -and ($k.GetValueNames() -contains $n)) { $k.GetValue($n) } else { '(assente)' }) } }

Titolo 'PSScriptAnalyzer: regole che trovano errori veri (ogni blocco)'
try {
    Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
    Set-PSRepository PSGallery -InstallationPolicy Trusted
    Install-Module PSScriptAnalyzer -Force -Scope CurrentUser -ErrorAction Stop
    $regole = 'PSAvoidAssignmentToAutomaticVariable', 'PSUseCmdletCorrectly', 'PSPossibleIncorrectUsageOfAssignmentOperator', 'PSPossibleIncorrectUsageOfRedirectionOperator', 'PSMisleadingBacktick', 'PSUseDeclaredVarsMoreThanAssignments', 'PSAvoidUsingEmptyCatchBlock', 'PSReviewUnusedParameter', 'PSAvoidGlobalVars', 'PSUseCorrectCasing'
    $dir = Join-Path $env:TEMP 'blocchi'; New-Item -ItemType Directory -Force $dir | Out-Null
    $nomi = @($righe | Where-Object { $_ -match '^#INIZIO_(\w+)$' } | ForEach-Object { $Matches[1] })
    foreach ($n in $nomi) { $s = [array]::IndexOf($righe, '#INIZIO_' + $n); $e = [array]::IndexOf($righe, '#FINE_' + $n); Set-Content (Join-Path $dir ($n + '.ps1')) -Value $righe[($s + 1)..($e - 1)] -Encoding UTF8 }
    $tutti = @(Invoke-ScriptAnalyzer -Path $dir -IncludeRule $regole)
    foreach ($g in ($tutti | Group-Object RuleName)) {
        Write-Host ('--- ' + $g.Name + ': ' + $g.Count)
        # vuoti catch e variabili non usate sono tanti e quasi sempre voluti: ne mostro solo alcuni
        $quanti = 400; if ($g.Name -in 'PSAvoidUsingEmptyCatchBlock', 'PSUseCorrectCasing') { $quanti = 5 }
        $g.Group | Select-Object -First $quanti | ForEach-Object { '   ' + $_.ScriptName + ':' + $_.Line + '  ' + $_.Message } | Write-Host
    }
} catch { Write-Host ('PSScriptAnalyzer non disponibile: ' + $_.Exception.Message) }

Titolo 'WINDOWS IN ITALIANO (formato data, ora e numeri italiani)'
Set-Culture it-IT
if (Get-Command Copy-UserInternationalSettingsToSystem -ErrorAction SilentlyContinue) { Copy-UserInternationalSettingsToSystem -WelcomeScreen $true -NewUser $true }
Set-Content "$env:TEMP\cultura.ps1" -Value "(Get-Culture).Name + ' ' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + ' ' + (1.5).ToString()"
$cul = [string](& powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\cultura.ps1")
Write-Host ('   nuovo processo: ' + $cul)
Controlla 'i processi nuovi partono in italiano' ($cul -match '^it-IT')
& cmd.exe /c 'echo    data e ora di cmd: %date% %time%'

Titolo 'SQL su questo PC (deve essere nessuno)'
$k = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue
Write-Host ('   istanze: ' + (($k.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { $_.Name }) -join ', '))

# il file con un nome come lo salva il browser alla seconda volta, in una cartella con spazi, apostrofo e parentesi
$cartStrana = "C:\Users\Public\Desktop\File dall'ufficio (2)"
New-Item -ItemType Directory -Force $cartStrana | Out-Null
$strano = Join-Path $cartStrana 'manutenzione_negozi (1).bat'
Copy-Item $orig $strano -Force
$cartE = 'C:\Prova Top & Super\nuovo (3)'
New-Item -ItemType Directory -Force $cartE | Out-Null
$stranoE = Join-Path $cartE "manutenzione_negozi (1) l'ultimo.bat"
Copy-Item $orig $stranoE -Force

Titolo 'FAI TUTTO automatico (11) su PC SENZA SQL, dal file col nome strano, in italiano'
$r = Lancia $strano 11 $null 5400 'fai_tutto_senza_sql'
Controlla 'FAI TUTTO finisce da solo' $r.Finito
Controlla 'FAI TUTTO arriva alla fine (verifica finale e niente riavvio automatico)' ($r.Testo -match 'Verifica finale' -and $r.Testo -match 'riavvio NON eseguito')
Controlla 'nessun errore di PowerShell (testo rosso)' (-not ($r.Testo -match 'CategoryInfo|FullyQualifiedErrorId|ParserError|non riconosciuto come nome|is not recognized as'))
Controlla 'nessuna riga ERRORE' (-not ($r.Testo -cmatch 'ERRORE'))
Controlla 'copia salvata in C:\Manutenzione' (Test-Path "$M\manutenzione_negozi.bat")
foreach ($n in 'shutdown', 'Controllo giornaliero', 'Pulizia settimanale', 'Manutenzione SQL') { $t = Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue; Write-Host ('   attivita ' + $n + ': ' + $(if ($t) { $t.State } else { 'ASSENTE' })) }
Controlla 'senza SQL non crea la manutenzione SQL' (-not (Get-ScheduledTask -TaskName 'Manutenzione SQL' -ErrorAction SilentlyContinue))
Write-Host '   righe del log (formato data):'
Get-Content $logf -Tail 8 | ForEach-Object { '   LOG | ' + $_ } | Write-Host

Titolo 'VERIFICA (22) e STATO (23) senza SQL'
$r = Lancia $strano 22 $null 600 'verifica'
Controlla 'VERIFICA finisce' ($r.Finito -and $r.Testo -match 'RISULTATO')
Controlla 'VERIFICA dice SQL non installato' ($r.Testo -match 'SQL Server\s+non installato')
$r = Lancia $strano 23 $null 900 'stato'
Controlla 'STATO finisce' $r.Finito
Controlla 'STATO dice che qui la manutenzione SQL non serve' ($r.Testo -match 'su questo PC non c e SQL' -and $r.Testo -notmatch 'NON IMPOSTATA \(opzione 1, FAI TUTTO\)')

Titolo 'Opzioni SQL su PC senza SQL: 6 (impostazioni), 2 (nuova versione), 17 (aggiornamenti), 25 (modello)'
foreach ($c in 6, 2, 17, 25) {
    $r = Lancia $strano $c $null 900 ('sql_' + $c)
    Controlla ('opzione automatica ' + $c + ' senza SQL finisce senza bloccarsi') $r.Finito
}

Titolo 'NOME CON & NELLA CARTELLA: VERIFICA (22) automatica'
$r = Lancia $stranoE 22 $null 600 'verifica_e_commerciale'
Controlla 'con & nel percorso funziona' ($r.Finito -and $r.Testo -match 'RISULTATO')

Titolo 'MENU a mano dal file col nome strano: tasti sbagliati (lettere, virgolette, vuoto, 99, &, %PATH%) poi 0'
$r = Lancia $strano '' @('abc', '"', '', '99', 'x&echo INIETTATO', '%PATH%', '((', '0') 90 'menu_tasti_sbagliati'
Controlla 'il menu resiste ai tasti sbagliati e si chiude con 0' $r.Finito
Controlla 'nessun comando eseguito dai tasti (niente INIETTATO)' (-not ($r.Righe | Where-Object { $_.Trim() -eq 'INIETTATO' }))
Controlla 'il menu e comparso piu volte (tasti sbagliati = di nuovo il menu)' (@($r.Righe | Where-Object { $_ -match 'Scegli un numero' }).Count -ge 1 -and @($r.Righe | Where-Object { $_ -match 'MANUTENZIONE PC NEGOZI' }).Count -ge 7)
$r = Lancia $stranoE '' @('0') 60 'menu_e_commerciale'
Controlla 'menu dal percorso con & si apre e si chiude' ($r.Finito -and $r.Testo -match 'MANUTENZIONE PC NEGOZI')

Titolo 'DOPPIO CLIC: il file si riapre da solo nella sua finestra (nome strano e con &)'
foreach ($f in $strano, $stranoE) {
    $n0 = @(Select-String -LiteralPath $logf -Pattern 'Avviato file versione').Count
    $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $f + '""') -PassThru
    Start-Sleep 25
    $n1 = @(Select-String -LiteralPath $logf -Pattern 'Avviato file versione').Count
    Controlla ('finestra nuova partita per ' + (Split-Path $f -Leaf) + ' (avvii nel log ' + $n0 + ' -> ' + $n1 + ')') ($n1 -gt $n0)
    Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*manutenzione_negozi (1)*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
}

Titolo 'DUE AVVII INSIEME: FAI TUTTO automatico e VERIFICA nello stesso momento'
$oa = Join-Path $ris 'out_doppio_11.txt'; $ob = Join-Path $ris 'out_doppio_22.txt'; $vuoto = Join-Path $env:TEMP 'vuoto.txt'; Set-Content $vuoto ''
$pa = Start-Process cmd.exe -ArgumentList '/c', ('""' + $strano + '" 11"') -RedirectStandardInput $vuoto -RedirectStandardOutput $oa -RedirectStandardError ($oa + '.err') -NoNewWindow -PassThru
Start-Sleep 5
$pb = Start-Process cmd.exe -ArgumentList '/c', ('""' + "$M\manutenzione_negozi.bat" + '" 22"') -RedirectStandardInput $vuoto -RedirectStandardOutput $ob -RedirectStandardError ($ob + '.err') -NoNewWindow -PassThru
$fa = $pa.WaitForExit(5400000); $fb = $pb.WaitForExit(600000)
$ta = (@(Get-Content $oa, ($oa + '.err') -ErrorAction SilentlyContinue)) -join "`n"; $tb = (@(Get-Content $ob, ($ob + '.err') -ErrorAction SilentlyContinue)) -join "`n"
Write-Host ('   FAI TUTTO finito: ' + $fa + ', VERIFICA finita: ' + $fb)
Controlla 'tutti e due finiti' ($fa -and $fb)
foreach ($x in @(@{ N = 'FAI TUTTO'; T = $ta }, @{ N = 'VERIFICA'; T = $tb })) {
    $brutte = @(($x.T -split "`n") | Where-Object { $_ -match 'being used by another process|utilizzato da un altro processo|in uso da un altro|CategoryInfo|FullyQualifiedErrorId' })
    $brutte | Select-Object -First 10 | ForEach-Object { '   ' + $x.N + ' | ' + $_.Trim() } | Write-Host
    Controlla ($x.N + ' insieme all altro: nessun errore di file occupato') ($brutte.Count -eq 0)
}
Controlla 'VERIFICA insieme a FAI TUTTO arriva al risultato' ($tb -match 'RISULTATO')

Titolo 'VERSIONE DI WINDOWS FINITA (simulata): niente blocco, Windows Update puo aggiornarla'
Write-Host ('   prima: ' + ((ValoriWU) -join ', '))
$env:FINE_SUPPORTO_FINTA = '1'
$r = Lancia $strano 4 $null 600 'wu_versione_finita'
$v = (ValoriWU) -join ', '; Write-Host ('   dopo: ' + $v)
Controlla 'avvisa che la versione e finita' ($r.Testo -match 'non riceve piu aggiornamenti')
Controlla 'blocco della versione tolto' ($v -match 'TargetReleaseVersion=\(assente\)' -and $v -match 'TargetReleaseVersionInfo=\(assente\)')
Controlla 'driver sempre esclusi' ($v -match 'ExcludeWUDriversInQualityUpdate=1')
$r = Lancia $strano 22 $null 600 'verifica_versione_finita'
Controlla 'VERIFICA non lo segna come errore' (($r.Righe | Where-Object { $_ -match 'Versione di Windows' }) -match '\[--\]')
Remove-Item Env:\FINE_SUPPORTO_FINTA
$r = Lancia $strano 4 $null 600 'wu_versione_normale'
$v = (ValoriWU) -join ', '; Write-Host ('   versione normale: ' + $v)
Controlla 'versione normale: di nuovo bloccata' ($v -match 'TargetReleaseVersion=1' -and $v -notmatch 'TargetReleaseVersionInfo=\(assente\)')

Titolo 'TUTTE LE ALTRE OPZIONI automatiche, una per una (IPv6 spento/acceso, firewall spento poi riacceso, pulizia, spegnimento, avvio, email)'
foreach ($c in 9, 14, 15, 5, 1, 3, 8, 18) {
    $r = Lancia $strano $c $null 1200 ('opzione_' + $c)
    Controlla ('opzione automatica ' + $c + ' finisce') $r.Finito
    Controlla ('opzione automatica ' + $c + ': nessun errore di PowerShell') (-not ($r.Testo -match 'CategoryInfo|FullyQualifiedErrorId|ParserError|is not recognized as|non riconosciuto come'))
    Controlla ('opzione automatica ' + $c + ': nessuna riga ERRORE') (-not ($r.Testo -cmatch 'ERRORE'))
    if ($c -eq 15) { Write-Host ('   firewall dopo 15: ' + ((Get-NetFirewallProfile | ForEach-Object { $_.Name + '=' + $_.Enabled }) -join ', ')) }
    if ($c -eq 5) { Controlla 'firewall di nuovo acceso dopo la 5' (@(Get-NetFirewallProfile | Where-Object { -not $_.Enabled }).Count -eq 0) }
}

Titolo 'RIPRISTINO (16) dal file col nome strano: tutto come prima'
$r = Lancia $strano 16 $null 1800 'ripristino'
Controlla 'ripristino finisce' ($r.Finito -and $r.Testo -match 'RIPRISTINO COMPLETATO')
foreach ($n in 'Controllo giornaliero', 'Pulizia settimanale', 'File dall ufficio', 'Avvio PC', 'Diagnosi PC') { Controlla ('attivita ' + $n + ' tolta') (-not (Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue)) }
$v = (ValoriWU) -join ', '; Write-Host ('   Windows Update dopo il ripristino: ' + $v)
Controlla 'blocco versione e driver tolti (come Windows appena installato)' ($v -match 'TargetReleaseVersion=\(assente\)' -and $v -match 'ExcludeWUDriversInQualityUpdate=\(assente\)')

Titolo 'LOG (ultime righe)'
Get-Content $logf -Tail 60 | ForEach-Object { '   LOG | ' + $_ } | Write-Host

Titolo ('RISULTATO: ' + $script:falliti + ' controlli NO')
if ($script:falliti -gt 0) { exit 1 }
exit 0
