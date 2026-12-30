$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$bat = Join-Path $root 'manutenzione_negozi.bat'
$ris = Join-Path $root 'risultati'
New-Item -ItemType Directory -Force $ris | Out-Null
$M = 'C:\Manutenzione'
$logf = "$M\log_$env:COMPUTERNAME.txt"
$righe = Get-Content $bat

function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
$script:no = 0
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:no++ } }
# nessuna opzione deve scrivere ERRORE o il testo rosso di PowerShell ($attesi: righe che in quel punto sono giuste)
function Esegui($opz, $nome, $attesi = '^$') {
    Titolo ('OPZIONE ' + $opz + ' (' + $nome + ')')
    $t0 = Get-Date
    $out = Join-Path $ris ('out_' + $nome + '.txt')
    & cmd.exe /c "`"$bat`" $opz" *> $out
    Get-Content $out | Where-Object { $_ -ne '' } | ForEach-Object { $_ -replace [char]12, '' } | Write-Host
    Write-Host ('---- fine opzione ' + $opz + ' in ' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min')
    $err = @(Get-Content $out | Where-Object { $_ -cmatch 'ERRORE|CategoryInfo|FullyQualifiedErrorId|ParserError' -and $_ -notmatch $attesi })
    Controlla ('opzione ' + $opz + ' (' + $nome + '): nessuna riga di errore' + $(if ($err.Count) { ' - ' + $err[0].Trim() } else { '' })) ($err.Count -eq 0)
}
function Attivita($n) {
    $t = Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue
    if ($t) { $i = $t | Get-ScheduledTaskInfo; '>>> ' + $n + ': ' + $t.Principal.UserId + ' | ' + (@($t.Triggers | ForEach-Object { $_.StartBoundary + ' ' + (@($_.DaysOfWeek) -join ',') }) -join '; ') + ' | prossima ' + $i.NextRunTime + ' | ultimo esito ' + $i.LastTaskResult + ' | ' + $t.Actions[0].Execute + ' ' + $t.Actions[0].Arguments } else { '>>> ' + $n + ': ASSENTE' }
}
function Blocchi($nomi) {
    $out = @()
    foreach ($n in @('COMUNE') + @($nomi)) { $s = [array]::IndexOf($righe, '#INIZIO_' + $n); $e = [array]::IndexOf($righe, '#FINE_' + $n); $out += $righe[($s + 1)..($e - 1)] }
    $out
}
function ComeSystem($nome, $codice, $minuti) {
    $f = "$M\test_$nome.ps1"
    Set-Content -LiteralPath $f -Value $codice -Encoding UTF8
    schtasks /Create /TN "Test $nome" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $f" /SC ONCE /ST 23:59 /RU SYSTEM /RL HIGHEST /F | Out-Null
    schtasks /Run /TN "Test $nome" | Out-Null
    Aspetta "Test $nome" $minuti
    schtasks /Delete /TN "Test $nome" /F | Out-Null
}
function Aspetta($task, $minuti) {
    $t0 = Get-Date; Start-Sleep 3
    while ((Get-ScheduledTask -TaskName $task).State -eq 'Running' -and ((Get-Date) - $t0).TotalMinutes -lt $minuti) { Start-Sleep 5 }
    Write-Host ('   (' + $task + ': ' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min, esito ' + (Get-ScheduledTask -TaskName $task | Get-ScheduledTaskInfo).LastTaskResult + ')')
}
function NuoveRighe($da) { $l = @(Get-Content $logf); if ($l.Count -gt $da) { $l[$da..($l.Count - 1)] | ForEach-Object { '   LOG | ' + $_ } | Write-Host } }

Titolo 'SINTASSI di ogni blocco PowerShell (insieme alle funzioni comuni)'
$nomi = @($righe | Where-Object { $_ -match '^#INIZIO_(\w+)$' } | ForEach-Object { $Matches[1] } | Where-Object { $_ -ne 'COMUNE' })
$tot = 0
foreach ($n in $nomi) {
    $err = $null
    [void][System.Management.Automation.Language.Parser]::ParseInput(((Blocchi $n) -join "`n"), [ref]$null, [ref]$err)
    if (@($err).Count) { $tot++; Write-Host ('ERRORE ' + $n + ': ' + (@($err | ForEach-Object { 'riga ' + $_.Extent.StartLineNumber + ' ' + $_.Message }) -join ' / ')) }
}
Write-Host ('Blocchi controllati: ' + $nomi.Count + ', con errori: ' + $tot)

function Veloci($titolo) {
    Titolo ('VALORI ATLAS: ' + $titolo)
    $c = @(Blocchi @()) + @(
        "foreach (`$v in @(VociVeloci)) { `$k = Get-Item -LiteralPath `$v[0] -ErrorAction SilentlyContinue; `$x = if (`$k -and (`$k.GetValueNames() -contains `$v[1])) { `$k.GetValue(`$v[1]) } else { '(assente)' }; Write-Host ('   ' + `$v[1] + ' = ' + `$x + '   [' + `$v[0] + ']') }",
        "foreach (`$t in @(AttivitaVeloci)) { `$d = DividiAttivita `$t; `$x = Get-ScheduledTask -TaskPath `$d[0] -TaskName `$d[1] -ErrorAction SilentlyContinue; Write-Host ('   attivita ' + `$d[1] + ': ' + `$(if (`$x) { `$x.State } else { '(non esiste)' })) }",
        "Write-Host ('   Teredo = ' + (Get-NetTeredoConfiguration).Type)",
        "Write-Host ('   WSAIFabricSvc = ' + (Get-CimInstance Win32_Service -Filter `"Name='WSAIFabricSvc'`").StartMode)",
        "foreach (`$n in 'TargetReleaseVersion', 'ProductVersion', 'TargetReleaseVersionInfo', 'ExcludeWUDriversInQualityUpdate') { `$k = Get-Item -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue; Write-Host ('   WU ' + `$n + ' = ' + `$(if (`$k -and (`$k.GetValueNames() -contains `$n)) { `$k.GetValue(`$n) } else { '(assente)' })) }",
        "Write-Host ('   Windows adesso: ' + (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion)")
    Set-Content "$M\prova_veloci.ps1" -Value $c -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_veloci.ps1"
}
function StatoSql($titolo) {
    Titolo ('SQL crescita file e verifica pagine: ' + $titolo)
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=.\SQLEXPRESS;Database=master;Integrated Security=True;Connect Timeout=30'
    $cn.Open(); $c = $cn.CreateCommand()
    $c.CommandText = "SELECT d.name COLLATE DATABASE_DEFAULT + ' | ' + f.name COLLATE DATABASE_DEFAULT + ' | crescita ' + CASE WHEN f.is_percent_growth = 1 THEN CAST(f.growth AS varchar(10)) + '%' ELSE CAST(f.growth * 8 / 1024 AS varchar(10)) + ' MB' END + ' | ' + d.page_verify_option_desc COLLATE DATABASE_DEFAULT FROM sys.master_files f JOIN sys.databases d ON d.database_id = f.database_id WHERE d.name LIKE 'Negozio%' ORDER BY 1"
    $rd = $c.ExecuteReader(); while ($rd.Read()) { Write-Host ('   ' + $rd.GetString(0)) }; $rd.Close(); $cn.Close()
    if (Test-Path "$M\backup_originale\sql_file.xml") { Write-Host ('   voci in sql_file.xml: ' + @(Import-Clixml "$M\backup_originale\sql_file.xml").Count) }
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=.\SQLEXPRESS;Database=master;Integrated Security=True;Connect Timeout=30'
    $cn.Open(); $c = $cn.CreateCommand()
    $c.CommandText = "SELECT name + ' = ' + CAST(value AS varchar(10)) + ' (in uso ' + CAST(value_in_use AS varchar(10)) + ')' FROM sys.configurations WHERE name IN ('show advanced options', 'cost threshold for parallelism', 'optimize for ad hoc workloads') ORDER BY name"
    $rd = $c.ExecuteReader(); while ($rd.Read()) { Write-Host ('   ' + $rd.GetString(0)) }; $rd.Close()
    $c.CommandText = "SELECT servicename + ' | ' + service_account + ' | IFI ' + instant_file_initialization_enabled FROM sys.dm_server_services WHERE filename LIKE '%sqlservr.exe%'"; Write-Host ('   ' + $c.ExecuteScalar())
    $c.CommandText = "SELECT CAST(COUNT(*) AS varchar(20)) + ' righe, checksum ' + CAST(CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS varchar(20)) FROM NegozioTest.dbo.Scontrini"; Write-Host ('   DATI NegozioTest.Scontrini (devono restare uguali): ' + $c.ExecuteScalar())
    $c.CommandText = "SELECT STUFF((SELECT ', ' + d.name + ' ' + d.recovery_model_desc + ' VLF ' + CAST((SELECT COUNT(*) FROM sys.dm_db_log_info(d.database_id)) AS varchar(10)) + ' log ' + CAST((SELECT SUM(size) * 8 / 1024 FROM sys.master_files WHERE database_id = d.database_id AND type = 1) AS varchar(10)) + ' MB' FROM sys.databases d WHERE d.name LIKE 'Negozio%' ORDER BY d.name FOR XML PATH('')), 1, 2, '')"; Write-Host ('   LOG: ' + $c.ExecuteScalar())
    $c.CommandText = "SELECT CAST(COUNT(*) AS varchar(20)) + ' righe, checksum ' + CAST(CHECKSUM_AGG(BINARY_CHECKSUM(*)) AS varchar(20)) FROM NegozioVlf.dbo.Righe"; Write-Host ('   DATI NegozioVlf.Righe (devono restare uguali): ' + $c.ExecuteScalar())
    $c.CommandText = 'DBCC CHECKDB(NegozioTest) WITH NO_INFOMSGS'; try { [void]$c.ExecuteNonQuery(); Write-Host '   CHECKDB NegozioTest: OK' } catch { Write-Host ('   CHECKDB NegozioTest: ERRORE ' + $_.Exception.Message) }
    $cn.Close()
    $sec = Join-Path $env:TEMP 'diritti.inf'; & secedit /export /areas USER_RIGHTS /cfg $sec | Out-Null; Write-Host ('   diritto volume: ' + ((Get-Content $sec | Where-Object { $_ -match '^SeManageVolumePrivilege' }) -join ' '))
}
function RiavviaSql($perche) { Write-Host ('   (riavvio SQL: ' + $perche + ')'); Restart-Service 'MSSQL$SQLEXPRESS' -Force; Start-Sleep 5 }
New-Item -ItemType Directory -Force $M | Out-Null
Veloci 'PRIMA di tutto'
StatoSql 'PRIMA di tutto'

Titolo 'MENU'
$env:NEGOZIO_FINESTRA = '1'
'0' | & cmd.exe /c "`"$bat`"" 2>&1 | Select-Object -First 45 | ForEach-Object { $_ -replace [char]12, '' } | Write-Host
Remove-Item Env:\NEGOZIO_FINESTRA

Esegui 11 '11_fai_tutto'
$ft = [IO.File]::ReadAllText((Join-Path $ris 'out_11_fai_tutto.txt'))
Controlla 'FAI TUTTO arriva alla verifica finale' ($ft -match 'Verifica finale' -and $ft -match 'RISULTATO')
Controlla 'spegnimento: la riga e intera' ($ft -match 'aspetta, max 2 ore\)')
Controlla 'ora italiana' ((& tzutil /g) -eq 'W. Europe Standard Time')
foreach ($n in 'shutdown', 'Manutenzione SQL', 'Pulizia settimanale', 'Controllo giornaliero', 'Diagnosi PC', 'Diagnosi PC riprendi', 'Controllo dispositivi') { Attivita $n | Write-Host }
Veloci 'DOPO FAI TUTTO'
RiavviaSql 'il diritto volume vale dal riavvio'
StatoSql 'DOPO FAI TUTTO (64 MB, CHECKSUM, soglia 50, ad hoc 1, IFI Y)'
Write-Host ('File in C:\Manutenzione: ' + (@(Get-ChildItem $M -File | ForEach-Object { $_.Name }) -join ', '))
Write-Host ('versione.txt: ' + (Get-Content "$M\versione.txt"))

Titolo 'SPEGNIMENTO: il comando scrive nel log? (provato senza spegnere)'
$t = Get-ScheduledTask -TaskName 'shutdown'
Write-Host ('   azione: ' + $t.Actions[0].Execute + ' ' + $t.Actions[0].Arguments)
$sp = Join-Path $M 'spegnimento.ps1'
Write-Host ('   spegnimento.ps1 presente: ' + (Test-Path $sp))
function ProvaSpegni($titolo, $max) {
    Write-Host ('   --- ' + $titolo + ' ---')
    $n0 = @(Get-Content $logf).Count
    $env:SPEGNI_PROVA = '1'; $env:SPEGNI_MAX_MINUTI = [string]$max
    $t0 = Get-Date
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $sp
    $env:SPEGNI_PROVA = $null; $env:SPEGNI_MAX_MINUTI = $null
    Write-Host ('   (' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min)')
    NuoveRighe $n0
}
ProvaSpegni 'niente in corso: si spegne subito' 5
# menu aperto a mano (senza numero): NON deve bloccare lo spegnimento
$menu = Start-Process cmd.exe -ArgumentList '/c', 'ping -n 400 127.0.0.1 >nul & rem "C:\Manutenzione\manutenzione_negozi.bat"' -PassThru -WindowStyle Hidden
ProvaSpegni 'menu aperto a mano: si spegne subito lo stesso' 5
Stop-Process -Id $menu.Id -Force -ErrorAction SilentlyContinue
# lavoro notturno lungo (pulizia del martedi): aspetta, e dopo il massimo NON spegne
$lungo = Start-Process powershell.exe -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 400 # C:\Manutenzione\pulizia_settimanale.ps1' -PassThru -WindowStyle Hidden
ProvaSpegni 'pulizia ancora in corso per piu del massimo (1 min): NON spegne' 1
Stop-Process -Id $lungo.Id -Force -ErrorAction SilentlyContinue
# aggiornamento automatico (bat 11) che finisce dopo 2 minuti: aspetta e poi spegne
$corto = Start-Process cmd.exe -ArgumentList '/c', 'ping -n 130 127.0.0.1 >nul & rem "C:\Manutenzione\manutenzione_negozi.bat" 11' -PassThru -WindowStyle Hidden
ProvaSpegni 'aggiornamento automatico che finisce dopo 2 minuti: aspetta e poi spegne' 10

Titolo 'RETE: il PC di test raggiunge smtp.gmail.com sulla porta 587?'
try {
    $tc = New-Object System.Net.Sockets.TcpClient
    $tc.ReceiveTimeout = 15000
    $tc.Connect('smtp.gmail.com', 587)
    $sr = New-Object System.IO.StreamReader($tc.GetStream())
    Write-Host ('Collegato. Risposta del server: ' + $sr.ReadLine())
    $tc.Close()
} catch { Write-Host ('Non raggiungibile da questo PC di test: ' + $_.Exception.Message) }

Titolo 'EMAIL: salvo impostazioni con password FINTA, leggo, provo a mandare (deve dare errore di password)'
$env:LOGDIR = $M; $env:LOG = $logf
# EMAILSETUP con config gia presente deve solo dire "Gia impostata"
$fprova = "$M\prova_admin.ps1"
Set-Content $fprova -Value (@(Blocchi @()) + @(
    "SalvaEmail 'prova.negozi.test@gmail.com' 'destinatario.prova@example.com' 'Negozio Prova' 'abcdabcdabcdabcd'",
    '$c = LeggiEmail',
    "Write-Host ('Letta come admin: account=' + `$c.Account + ' negozio=' + `$c.Negozio + ' password giusta=' + (`$c.Password -eq 'abcdabcdabcdabcd'))",
    "Write-Host ('email.dat (cifrato): ' + ([string](Get-Content 'C:\Manutenzione\email.dat' -Raw)).Substring(0, 30) + '...')",
    "`$ok = InviaEmail `$c 'destinatario.prova@example.com' 'prova' 'prova' `$null 1",
    "Write-Host ('Invio con password finta riuscito: ' + `$ok + '   errore: ' + `$script:ErroreEmail)",
    "`$env:EMAIL_SOLO_SE_MANCA = '1'",
    "Write-Host 'EMAILSETUP con email gia impostata:'"
) + @(Blocchi 'EMAILSETUP' | Select-Object -Skip ((Blocchi @()).Count))) -Encoding UTF8
& powershell -NoProfile -ExecutionPolicy Bypass -File $fprova
& icacls "$M\email.dat"

Titolo 'EMAIL come SYSTEM: la password si legge anche dalle attivita notturne?'
ComeSystem 'leggi' (@(Blocchi @()) + @("`$c = LeggiEmail; Set-Content 'C:\Manutenzione\esito_system.txt' ('utente=' + [Environment]::UserName + ' letta=' + [bool]`$c + ' password giusta=' + (`$c.Password -eq 'abcdabcdabcdabcd'))")) 3
Write-Host (Get-Content "$M\esito_system.txt")

Titolo 'EVENTI FINTI: 2 spegnimenti improvvisi (6008), 3 chiusure di RunPortal e 1 di notepad (non deve contare)'
Write-EventLog -LogName System -Source EventLog -EventId 6008 -EntryType Error -Message 'Prova: arresto imprevisto 1'
Write-EventLog -LogName System -Source EventLog -EventId 6008 -EntryType Error -Message 'Prova: arresto imprevisto 2'
1..3 | ForEach-Object { Write-EventLog -LogName Application -Source 'Application Error' -EventId 1000 -EntryType Error -Message ('Faulting application name: RunPortal.exe, prova ' + $_) }
Write-EventLog -LogName Application -Source 'Application Error' -EventId 1000 -EntryType Error -Message 'Faulting application name: notepad.exe, prova'
Set-Content "$M\prova_eventi.ps1" -Value (@(Blocchi @()) + @("Write-Host ('   SpegnimentiImprovvisi 7 = ' + (SpegnimentiImprovvisi 7) + ' (atteso 2)')", "Write-Host ('   CrashCassa 7 = ' + @(CrashCassa 7).Count + ' (atteso 3)')", "Write-Host ('   CrashCassa 0 giorni = ' + @(CrashCassa 0).Count + ' (atteso 0)')")) -Encoding UTF8
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_eventi.ps1"

Titolo 'CONTENUTO delle email (finto invio: scrive su file invece di mandare)'
$finto = @(
    'function InviaEmail($cfg, $a, $oggetto, $testo, $allegato, $tentativi) { Add-Content -LiteralPath ''C:\Manutenzione\email_finte.txt'' -Value (@(''====== A: '' + $a, ''OGGETTO: '' + $oggetto, ''ALLEGATO: '' + $allegato + '' esiste='' + [bool]($allegato -and (Test-Path -LiteralPath $allegato))) + $testo + @('''')); $script:ErroreEmail = ''''; return $true }'
)
Set-Content "$M\ultimo_stato.txt" -Value @('   (stato di prova)')
Set-Content "$M\prova_finta.ps1" -Value (@(Blocchi @()) + $finto + @("`$env:LOG = '$logf'") + @(Blocchi 'REPORT' | Select-Object -Skip ((Blocchi @()).Count)) + @(Blocchi 'EMAILFINE' | Select-Object -Skip ((Blocchi @()).Count)) + @("Avviso 'Prova avviso' 'Testo di prova dell avviso'", "Avviso 'Prova avviso' 'questo NON deve partire: stesso avviso entro 7 giorni'")) -Encoding UTF8
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_finta.ps1"
Get-Content "$M\email_finte.txt" | Write-Host
Write-Host ('avvisi_inviati.txt: ' + (Get-Content "$M\avvisi_inviati.txt" -ErrorAction SilentlyContinue))
Remove-Item "$M\avvisi_inviati.txt" -Force -ErrorAction SilentlyContinue

Titolo 'ANYDESK: servizio fermo -> il controllo giornaliero lo fa ripartire (provato con W32Time al posto di AnyDesk)'
$svc = Get-Service W32Time
$avvioPrima = [string]$svc.StartType
Write-Host ('   W32Time prima: ' + $svc.Status + ' avvio ' + $avvioPrima)
if ($avvioPrima -eq 'Disabled') { Set-Service W32Time -StartupType Manual }
Stop-Service W32Time -Force -ErrorAction SilentlyContinue
Write-Host ('   W32Time fermato: ' + (Get-Service W32Time).Status)
Remove-Item "$M\email_finte.txt", "$M\avvisi_inviati.txt" -Force -ErrorAction SilentlyContinue
$prova = @(Blocchi @()) + $finto + @("`$env:SERVIZIO_ACCESSO_REMOTO = 'W32Time'") + @(Blocchi 'CONTROLLOJOB' | Select-Object -Skip ((Blocchi @()).Count))
Set-Content "$M\prova_anydesk.ps1" -Value $prova -Encoding UTF8
$n0 = @(Get-Content $logf).Count
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_anydesk.ps1"
Write-Host ('   W32Time dopo il controllo (atteso Running): ' + (Get-Service W32Time).Status)
Write-Host '   -- caso servizio DISATTIVATO: non deve riattivarlo, solo avvisare --'
Stop-Service W32Time -Force -ErrorAction SilentlyContinue
Set-Service W32Time -StartupType Disabled
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_anydesk.ps1"
Write-Host ('   W32Time dopo il controllo (atteso Stopped Disabled): ' + (Get-Service W32Time).Status + ' ' + (Get-Service W32Time).StartType)
Set-Service W32Time -StartupType $avvioPrima
if ($svc.Status -eq 'Running') { Start-Service W32Time -ErrorAction SilentlyContinue }
Write-Host ('   W32Time rimesso: ' + (Get-Service W32Time).Status + ' ' + (Get-Service W32Time).StartType)
Write-Host '   -- controllo senza AnyDesk installato (caso normale del PC di test): nessun avviso AnyDesk --'
Set-Content "$M\prova_anydesk2.ps1" -Value (@(Blocchi @()) + @("Write-Host ('   ControllaAccessoRemoto senza AnyDesk: ' + @(ControllaAccessoRemoto).Count + ' avvisi (atteso 0)')")) -Encoding UTF8
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_anydesk2.ps1"
NuoveRighe $n0
Get-Content "$M\email_finte.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -match '^(======|OGGETTO)' } | Write-Host
Remove-Item "$M\email_finte.txt", "$M\avvisi_inviati.txt" -Force -ErrorAction SilentlyContinue

Titolo 'ORA DEL PC: servizio fermo -> il controllo lo fa ripartire; con soglia 0 secondi deve dare avviso ora sbagliata'
$svc = Get-Service W32Time
$avvioPrima = [string]$svc.StartType
if ($avvioPrima -eq 'Disabled') { Set-Service W32Time -StartupType Manual }
Stop-Service W32Time -Force -ErrorAction SilentlyContinue
Write-Host ('   W32Time fermato: ' + (Get-Service W32Time).Status)
$n0 = @(Get-Content $logf).Count
Set-Content "$M\prova_ora.ps1" -Encoding UTF8 -Value (@(Blocchi @()) + @(
    "Write-Host ('   ScartoOra = ' + (ScartoOra) + ' secondi')",
    "`$env:ORA_SOGLIA_SEC = '0'; foreach (`$x in @(ControllaOra)) { Write-Host ('   soglia 0: ' + `$x.Chiave + ' | ' + `$x.Testo) }",
    "Write-Host ('   W32Time dopo (atteso Running): ' + (Get-Service W32Time).Status)",
    "`$env:ORA_SOGLIA_SEC = ''; Write-Host ('   soglia normale 120 s: ' + @(ControllaOra).Count + ' avvisi (atteso 0)')"))
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_ora.ps1"
NuoveRighe $n0
Set-Service W32Time -StartupType $avvioPrima
if ($svc.Status -ne 'Running') { Stop-Service W32Time -Force -ErrorAction SilentlyContinue }

Titolo 'DISPOSITIVI IN RETE: opzione 20 automatica (elenco + ricerca in rete + attivita del mattino)'
$gw = [string]@(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Sort-Object RouteMetric)[0].NextHop
Set-Content "$M\dispositivi.txt" -Encoding ASCII -Value @('Questo PC|127.0.0.1|', 'SQL sulla porta 1433|127.0.0.1|1433', "Router|$gw", 'Stampante finta|10.255.255.1|')
Esegui 20 '20_dispositivi'
Attivita 'Avvio PC' | Write-Host
Titolo 'DISPOSITIVI IN RETE: controllo del mattino (attesa 1 minuto): solo Stampante finta deve dare avviso, una volta sola'
Remove-Item "$M\email_finte.txt", "$M\avvisi_inviati.txt" -Force -ErrorAction SilentlyContinue
Set-Content "$M\prova_disp.ps1" -Encoding UTF8 -Value (@(Blocchi @()) + $finto + @("`$env:AVVIO_ATTESA = '1'") + @(Blocchi 'AVVIOJOB' | Select-Object -Skip ((Blocchi @()).Count)))
$n0 = @(Get-Content $logf).Count
$t0 = Get-Date
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_disp.ps1"
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_disp.ps1"
Write-Host ('   due controlli in ' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min')
NuoveRighe $n0
Get-Content "$M\ultimo_controllo_dispositivi.txt" | ForEach-Object { '   ultimo_controllo | ' + $_ } | Write-Host
Get-Content "$M\email_finte.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -match '^(======|OGGETTO)|non risponde|ripete' } | Write-Host
Remove-Item "$M\email_finte.txt", "$M\avvisi_inviati.txt" -Force -ErrorAction SilentlyContinue

Titolo 'GOOGLE FINTO: web app finta su http://localhost:8765 (risponde come lo script Google) + AnyDesk finto'
New-Item -ItemType Directory -Force "$M\blocchi" | Out-Null; Set-Content "$M\blocchi\senza_attesa.txt" 'test'   # niente attesa a caso prima di mandare i problemi a Google
New-Item -ItemType Directory -Force "$env:ProgramData\AnyDesk" | Out-Null
Set-Content "$env:ProgramData\AnyDesk\system.conf" -Encoding ASCII -Value @('ad.anynet.alias=', 'ad.anynet.id=987654321')
Remove-Item "$M\web_richieste.txt", "$M\web_stop.txt", "$M\web_modo.txt" -Force -ErrorAction SilentlyContinue
$web = Start-Job -ArgumentList $M -ScriptBlock {
    param($M)
    $l = New-Object System.Net.HttpListener
    $l.Prefixes.Add('http://localhost:8765/')
    $l.Start()
    while (-not (Test-Path "$M\web_stop.txt")) {
        $t = $l.GetContextAsync()
        while (-not $t.Wait(500)) { if (Test-Path "$M\web_stop.txt") { break } }
        if (-not $t.IsCompleted) { break }
        $c = $t.Result
        Add-Content "$M\web_richieste.txt" ((Get-Date -Format 'HH:mm:ss') + ' ' + $c.Request.Url.Query)
        $modo = 'NESSUNO'
        if (Test-Path "$M\web_modo.txt") { $modo = ([string](Get-Content "$M\web_modo.txt" -Raw)).Trim() }
        $tipo = $c.Request.QueryString['tipo']
        if ($tipo -eq 'prova') { $txt = 'OK collegato (finto)' }
        elseif ($tipo -eq 'accensione') { $txt = 'OK' }
        elseif ($tipo -eq 'aggiornamento') {
            if ($modo -eq 'NESSUNO') { $txt = 'NESSUNO' } elseif ($modo -eq 'SPAZZATURA') { $txt = '<html>pagina di errore di Google</html>' } else { $txt = [IO.File]::ReadAllText($modo) }
        } elseif ($tipo -eq 'file') {
            $cartF = "$M\finto_drive"; if ($c.Request.QueryString['subito'] -eq '1') { $cartF = "$M\finto_drive_subito" }
            $lst = @(foreach ($f in @(Get-ChildItem $cartF -File | Where-Object { $_.Extension -ne '.dest' } | Sort-Object Name)) { $ds = ''; if (Test-Path ($f.FullName + '.dest')) { $ds = (Get-Content ($f.FullName + '.dest') -Raw).Trim() }; $h = (Get-FileHash $f.FullName -Algorithm MD5).Hash.ToLower(); if ($f.Name -eq 'senzamd5.bin') { $h = '' }; @{ id = ($f.BaseName -replace '[^A-Za-z0-9]', ''); nome = $f.Name; byte = $f.Length; md5 = $h; ver = $(if ($h) { $h } else { 't123' }); dest = $ds } })
            $txt = ConvertTo-Json @{ file = $lst } -Depth 4 -Compress
        } elseif ($tipo -eq 'pezzo') {
            $n = 0; if (Test-Path "$M\web_pezzi.txt") { $n = [int](Get-Content "$M\web_pezzi.txt") }
            $max = -1; if (Test-Path "$M\web_pezzi_max.txt") { $max = [int](Get-Content "$M\web_pezzi_max.txt") }
            if ($max -ge 0 -and $n -ge $max) { $txt = 'ERRORE: Drive ha risposto 500 (finto)' }
            else {
                $f = Get-ChildItem "$M\finto_drive", "$M\finto_drive_subito" -File -ErrorAction SilentlyContinue | Where-Object { ($_.BaseName -replace '[^A-Za-z0-9]', '') -eq $c.Request.QueryString['id'] } | Select-Object -First 1
                $da = [int64]$c.Request.QueryString['da']; $a = [math]::Min([int64]$c.Request.QueryString['a'], $f.Length - 1)
                $buf = New-Object byte[] ([int]($a - $da + 1))
                $s = [IO.File]::OpenRead($f.FullName); $s.Position = $da; $letti = 0; while ($letti -lt $buf.Length) { $letti += $s.Read($buf, $letti, $buf.Length - $letti) }; $s.Close()
                if ((Test-Path "$M\web_rovina.txt") -and $da -eq 0 -and $c.Request.QueryString['id'] -eq 'rovinato') { $buf[0] = $buf[0] -bxor 255 }
                $txt = [Convert]::ToBase64String($buf)
                Set-Content "$M\web_pezzi.txt" ($n + 1)
            }
        } elseif ($tipo -eq 'statofile') { $txt = 'OK' }
        else { $txt = 'ERRORE' }
        $b = [Text.Encoding]::UTF8.GetBytes($txt)
        $c.Response.ContentType = 'text/plain; charset=utf-8'
        $c.Response.OutputStream.Write($b, 0, $b.Length)
        $c.Response.Close()
    }
    $l.Stop()
}
Start-Sleep 3
Write-Host ('   web app finta: ' + $web.State)
$env:GOOGLE_URL = 'http://localhost:8765/exec'
Esegui 21 '21_google'
$env:GOOGLE_URL = ''
Write-Host ('   google.txt: ' + (Get-Content "$M\google.txt" -ErrorAction SilentlyContinue))
Attivita 'Avvio PC' | Write-Host
Titolo 'FILE DALL UFFICIO: attivita notturna + Drive finto (file da 30 MB a pezzi da 8 MB e listino piccolo)'
Attivita 'File dall ufficio' | Write-Host
# l ora di partenza non deve avere il fuso scritto dentro (+01:00): d estate partirebbero un ora dopo
foreach ($n in 'Avvio PC', 'File dall ufficio') {
    $ore = @((Get-ScheduledTask -TaskName $n).Triggers | ForEach-Object { [string]$_.StartBoundary } | Where-Object { $_ })
    Controlla ($n + ': ora senza fuso (' + ($ore -join ', ') + ')') ($ore.Count -gt 0 -and @($ore | Where-Object { $_ -notmatch '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d$' }).Count -eq 0)
}
New-Item -ItemType Directory -Force "$M\finto_drive" | Out-Null
$rnd = New-Object byte[] (30MB + 12345); (New-Object Random 7).NextBytes($rnd); [IO.File]::WriteAllBytes("$M\finto_drive\grande.bin", $rnd)
Set-Content "$M\finto_drive\listino prezzi.txt" -Value ('prezzi versione 1 ' * 500)
$desk = 'C:\Users\Public\Desktop\File ufficio'
$fu = @("`$env:FILE_SUBITO = '1'", "`$env:FILE_ATTESA = '1'", "& 'C:\Manutenzione\file_ufficio.ps1'")
function Pezzi { $x = 0; if (Test-Path "$M\web_pezzi.txt") { $x = [int](Get-Content "$M\web_pezzi.txt") }; Remove-Item "$M\web_pezzi.txt" -Force -ErrorAction SilentlyContinue; $x }
function StatoDesk {
    foreach ($n in 'grande.bin', 'listino prezzi.txt', 'rovinato.bin') {
        $o = "$M\finto_drive\$n"; $d = Join-Path $desk $n
        Write-Host ('   ' + $n + ': ' + $(if (Test-Path $d) { if (-not (Test-Path $o)) { 'sul desktop' } elseif ((Get-FileHash $d).Hash -eq (Get-FileHash $o).Hash) { 'sul desktop, UGUALE all originale' } else { 'sul desktop, DIVERSO!' } } else { 'non sul desktop' }))
    }
    Write-Host ('   pezzi a meta: ' + (@(Get-ChildItem "$M\file_ufficio" -Filter *.part -ErrorAction SilentlyContinue | ForEach-Object { $_.Name + ' ' + [math]::Round($_.Length / 1MB) + ' MB' }) -join ', '))
}
$n0 = @(Get-Content $logf).Count; Remove-Item "$M\web_richieste.txt" -Force -ErrorAction SilentlyContinue
Write-Host '--- notte 1: Google si ferma dopo 2 pezzi -> deve fermarsi al 53% e riprovare la notte dopo'
Set-Content "$M\web_pezzi_max.txt" 2
ComeSystem 'file1' $fu 5
Remove-Item "$M\web_pezzi_max.txt" -Force
Write-Host ('   pezzi chiesti: ' + (Pezzi)); NuoveRighe $n0; StatoDesk
$n0 = @(Get-Content $logf).Count
Write-Host '--- notte 2: Google risponde -> riprende da 16 MB (solo 2 pezzi) + listino'
ComeSystem 'file2' $fu 5
Write-Host ('   pezzi chiesti (devono essere 3): ' + (Pezzi)); NuoveRighe $n0; StatoDesk
Write-Host ('   permessi cartella: ' + ((@(& icacls $desk) -match 'Users|Utenti|S-1-5-32-545') -join ' '))
$n0 = @(Get-Content $logf).Count
Write-Host '--- notte 3: niente di nuovo -> 0 pezzi'
ComeSystem 'file3' $fu 5
Write-Host ('   pezzi chiesti (0): ' + (Pezzi)); NuoveRighe $n0
$n0 = @(Get-Content $logf).Count
Write-Host '--- notte 4: listino cambiato in Drive + file nuovo arrivato rovinato -> listino nuovo sul desktop, rovinato NO'
Set-Content "$M\finto_drive\listino prezzi.txt" -Value ('prezzi versione 2 ' * 600)
$rnd2 = New-Object byte[] (3MB); (New-Object Random 9).NextBytes($rnd2); [IO.File]::WriteAllBytes("$M\finto_drive\rovinato.bin", $rnd2)
New-Item -ItemType File -Force "$M\web_rovina.txt" | Out-Null
ComeSystem 'file4' $fu 5
Remove-Item "$M\web_rovina.txt" -Force
Write-Host ('   pezzi chiesti: ' + (Pezzi)); NuoveRighe $n0; StatoDesk
$n0 = @(Get-Content $logf).Count
Write-Host '--- notte 5: rovinato riscaricato giusto'
ComeSystem 'file5' $fu 5
Write-Host ('   pezzi chiesti: ' + (Pezzi)); NuoveRighe $n0; StatoDesk
$n0 = @(Get-Content $logf).Count
Write-Host '--- notte 6: file nuovo ma spazio insufficiente (riserva finta 100000 GB) -> non scarica, avviso'
$rnd3 = New-Object byte[] (1MB); [IO.File]::WriteAllBytes("$M\finto_drive\nuovo.bin", $rnd3)
ComeSystem 'file6' (@("`$env:FILE_RISERVA_GB = '100000'") + $fu) 5
Write-Host ('   pezzi chiesti (0): ' + (Pezzi)); NuoveRighe $n0
Remove-Item "$M\finto_drive\nuovo.bin" -Force
Write-Host '--- notte 7: file senza controllo MD5 -> NON va sul desktop'
$n0 = @(Get-Content $logf).Count
[IO.File]::WriteAllBytes("$M\finto_drive\senzamd5.bin", (New-Object byte[] 1000))
ComeSystem 'file7' $fu 5
Write-Host ('   pezzi chiesti (0): ' + (Pezzi) + ', sul desktop: ' + (Test-Path (Join-Path $desk 'senzamd5.bin'))); NuoveRighe $n0
Remove-Item "$M\finto_drive\senzamd5.bin" -Force

Titolo 'FILE DALL UFFICIO IN UNA CARTELLA PRECISA (Descrizione su Drive): sostituisce il vecchio e lo salva'
New-Item -ItemType Directory -Force 'C:\FintoTS\Config' | Out-Null
Set-Content 'C:\FintoTS\Config\impostazioni.xml' -Value '<vecchio/>'
Set-Content "$M\finto_drive\impostazioni.xml" -Value '<nuovo versione="2"/>'
Set-Content "$M\finto_drive\impostazioni.xml.dest" -Value 'C:\FintoTS\Config\'
Set-Content "$M\finto_drive\pericoloso.dll" -Value 'x'
Set-Content "$M\finto_drive\pericoloso.dll.dest" -Value 'C:\Windows\System32'
Set-Content "$M\finto_drive\sbagliato.txt" -Value 'x'
Set-Content "$M\finto_drive\sbagliato.txt.dest" -Value 'C:\NonEsiste\Cartella'
Set-Content "$M\finto_drive\nuovonome.txt" -Value 'rinominato ok'
Set-Content "$M\finto_drive\nuovonome.txt.dest" -Value 'C:\FintoTS\Config\rinominato.ini'
function StatoDest {
    $imp = try { (Get-Content 'C:\FintoTS\Config\impostazioni.xml' -Raw -ErrorAction Stop).Trim() } catch { '(aperto da un programma)' }
    Write-Host ('   impostazioni.xml = ' + $imp + ' | rinominato.ini = ' + $(if (Test-Path 'C:\FintoTS\Config\rinominato.ini') { (Get-Content 'C:\FintoTS\Config\rinominato.ini' -Raw).Trim() } else { '(assente)' }) + ' | in System32: ' + (Test-Path 'C:\Windows\System32\pericoloso.dll') + ' | C:\NonEsiste: ' + (Test-Path 'C:\NonEsiste'))
    Write-Host ('   copie dei vecchi: ' + (@(Get-ChildItem "$M\file_ufficio\sostituiti" -Recurse -File -Filter *.xml -ErrorAction SilentlyContinue | ForEach-Object { $_.Directory.Name + '\' + $_.Name + ' = ' + (Get-Content $_.FullName -Raw).Trim() }) -join ', '))
}
$smk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'
# finta accensione: faccio io gli spostamenti che Windows farebbe all accensione ($fai = $false: accensione andata male)
function Accensione($fai) {
    $v = @((Get-ItemProperty $smk).PendingFileRenameOperations)
    $resto = @(); $nostri = @()
    for ($i = 0; $i + 1 -lt $v.Count; $i += 2) { if (($v[$i] + $v[$i + 1]) -match 'FintoTS') { $nostri += ,@($v[$i], $v[$i + 1]) } else { $resto += $v[$i], $v[$i + 1] } }
    Write-Host ('   Windows ha in attesa per l accensione: ' + ((@($nostri | ForEach-Object { $_[0] + ' -> ' + $_[1] })) -join ' ; '))
    if ($fai) { foreach ($p in $nostri) { Move-Item -LiteralPath ($p[0] -replace '^(\*\d+)?!?\\\?\?\\', '') -Destination ($p[1] -replace '^(\*\d+)?!?\\\?\?\\', '') -Force } }
    if ($resto.Count) { Set-ItemProperty $smk PendingFileRenameOperations -Value ([string[]]$resto) -Type MultiString } else { Remove-ItemProperty $smk PendingFileRenameOperations -ErrorAction SilentlyContinue }
}
$dopoAcc = @(Blocchi @()) + @("`$env:LOG = 'C:\Manutenzione\log_' + `$env:COMPUTERNAME + '.txt'", "ControllaFileInAttesa")
Write-Host '--- notte 8: impostazioni.xml e APERTO da un programma (come TS Retail) -> non lo chiude, prepara la sostituzione all accensione'
$n0 = @(Get-Content $logf).Count
$blocco = [IO.File]::Open('C:\FintoTS\Config\impostazioni.xml', 'Open', 'Read', 'None')
ComeSystem 'file8' $fu 5
NuoveRighe $n0; StatoDest
Write-Host ('   impostazioni.xml.nuovo pronto: ' + (Test-Path 'C:\FintoTS\Config\impostazioni.xml.nuovo'))
Write-Host '--- il PC si spegne alle 4 e si riaccende: Windows scambia i file prima dei programmi'
$blocco.Close()
Accensione $true
$n0 = @(Get-Content $logf).Count
ComeSystem 'acc1' $dopoAcc 3
NuoveRighe $n0; StatoDest
Write-Host ('   .nuovo rimasto: ' + (Test-Path 'C:\FintoTS\Config\impostazioni.xml.nuovo') + ', in attesa: ' + (Test-Path "$M\file_ufficio\in_attesa.txt"))
Write-Host '--- notte 9: niente da rifare per impostazioni.xml; System32 e cartella inesistente sempre rifiutati'
$n0 = @(Get-Content $logf).Count
ComeSystem 'file9' $fu 5
NuoveRighe $n0; StatoDest
Write-Host ('   elenco sostituiti: ' + ((Get-Content "$M\file_ufficio\sostituiti\elenco.txt" -ErrorAction SilentlyContinue) -join ' / '))
Write-Host '--- accensione andata MALE: bloccato.cfg aperto, nuova versione preparata, ma all accensione Windows non la mette'
Set-Content 'C:\FintoTS\Config\bloccato.cfg' -Value 'cfg vecchio'
Set-Content "$M\finto_drive\bloccato.cfg" -Value 'cfg nuovo'
Set-Content "$M\finto_drive\bloccato.cfg.dest" -Value 'C:\FintoTS\Config'
$blocco = [IO.File]::Open('C:\FintoTS\Config\bloccato.cfg', 'Open', 'Read', 'None')
$n0 = @(Get-Content $logf).Count
ComeSystem 'file9b' $fu 5
$blocco.Close()
Accensione $false
ComeSystem 'acc2' $dopoAcc 3
NuoveRighe $n0
Write-Host ('   bloccato.cfg = ' + (Get-Content 'C:\FintoTS\Config\bloccato.cfg' -Raw).Trim() + ' (deve essere ancora il vecchio), .nuovo rimasto: ' + (Test-Path 'C:\FintoTS\Config\bloccato.cfg.nuovo'))
Write-Host '--- notte dopo: il file e libero -> sostituito subito'
$n0 = @(Get-Content $logf).Count
ComeSystem 'file9c' $fu 5
NuoveRighe $n0
Write-Host ('   bloccato.cfg = ' + (Get-Content 'C:\FintoTS\Config\bloccato.cfg' -Raw).Trim() + ' (deve essere il nuovo)')
Remove-Item "$M\finto_drive\bloccato.cfg", "$M\finto_drive\bloccato.cfg.dest" -Force
Write-Host ('   spostamenti di Windows rimasti per FintoTS: ' + @(@((Get-ItemProperty $smk).PendingFileRenameOperations) -match 'FintoTS').Count)
Write-Host '--- notte 10: niente di nuovo -> non risostituisce'
$n0 = @(Get-Content $logf).Count
ComeSystem 'file10' $fu 5
Write-Host ('   pezzi chiesti (solo rifiutati, 0): ' + (Pezzi)); NuoveRighe $n0
Get-Content "$M\web_richieste.txt" | Where-Object { $_ -match 'statofile' -and $_ -match 'impostazioni|pericoloso|sbagliato|nuovonome' } | Select-Object -Last 6 | ForEach-Object { '   ' + [uri]::UnescapeDataString($_) -replace '&(pc|anydesk|ver)=[^&]*', '' } | Write-Host
Write-Host '--- notte 11: file di destinazione in SOLA LETTURA (non aperto da nessuno) -> sostituito subito, NON all accensione'
Set-Content 'C:\FintoTS\Config\solalettura.ini' -Value 'sola lettura vecchio'
Set-ItemProperty 'C:\FintoTS\Config\solalettura.ini' -Name IsReadOnly -Value $true
Set-Content "$M\finto_drive\solalettura.ini" -Value 'sola lettura nuovo'
Set-Content "$M\finto_drive\solalettura.ini.dest" -Value 'C:\FintoTS\Config'
$n0 = @(Get-Content $logf).Count
ComeSystem 'file11' $fu 5
NuoveRighe $n0
Write-Host ('   solalettura.ini = ' + (Get-Content 'C:\FintoTS\Config\solalettura.ini' -Raw).Trim() + ' (deve essere il nuovo), .nuovo rimasto: ' + (Test-Path 'C:\FintoTS\Config\solalettura.ini.nuovo') + ', spostamenti in attesa: ' + @(@((Get-ItemProperty $smk).PendingFileRenameOperations) -match 'solalettura').Count + ' (0)')
Remove-Item "$M\finto_drive\solalettura.ini", "$M\finto_drive\solalettura.ini.dest" -Force
Write-Host '--- notte 12: DISCO PIENO dove va messo il file (disco P: da 20 MB quasi pieno) -> il vecchio resta intatto, la notte dopo (con spazio) arriva'
Set-Content "$env:TEMP\vhd.txt" -Encoding ASCII -Value @('create vdisk file="C:\pieno.vhd" maximum=20 type=fixed', 'attach vdisk', 'create partition primary', 'format fs=ntfs quick label=PIENO', 'assign letter=P')
& diskpart /s "$env:TEMP\vhd.txt" | Out-Null
New-Item -ItemType Directory -Force 'P:\Cassa' | Out-Null
$vecchioByte = New-Object byte[] (1MB); (New-Object Random 1).NextBytes($vecchioByte); [IO.File]::WriteAllBytes('P:\Cassa\pieno.bin', $vecchioByte)
$hVecchio = (Get-FileHash 'P:\Cassa\pieno.bin').Hash
$lib = (Get-PSDrive P).Free; & fsutil file createnew 'P:\riempi.bin' ([int64]($lib - 512KB)) | Out-Null
Write-Host ('   libero su P: ' + [math]::Round((Get-PSDrive P).Free / 1KB) + ' KB')
$nuovoByte = New-Object byte[] (6MB); (New-Object Random 2).NextBytes($nuovoByte); [IO.File]::WriteAllBytes("$M\finto_drive\pieno.bin", $nuovoByte)
Set-Content "$M\finto_drive\pieno.bin.dest" -Value 'P:\Cassa'
$n0 = @(Get-Content $logf).Count
ComeSystem 'file12' $fu 5
NuoveRighe $n0
Write-Host ('   vecchio intatto: ' + ((Get-FileHash 'P:\Cassa\pieno.bin').Hash -eq $hVecchio) + ' (True), .nuovo rimasto: ' + (Test-Path 'P:\Cassa\pieno.bin.nuovo') + ' (False)')
Remove-Item 'P:\riempi.bin' -Force
$n0 = @(Get-Content $logf).Count
ComeSystem 'file12b' $fu 5
NuoveRighe $n0
Write-Host ('   con spazio: arrivato il nuovo: ' + ((Get-FileHash 'P:\Cassa\pieno.bin').Hash -eq (Get-FileHash "$M\finto_drive\pieno.bin").Hash) + ' (True)')
Remove-Item "$M\finto_drive\pieno.bin", "$M\finto_drive\pieno.bin.dest" -Force
Set-Content "$env:TEMP\vhd2.txt" -Encoding ASCII -Value @('select vdisk file="C:\pieno.vhd"', 'detach vdisk')
& diskpart /s "$env:TEMP\vhd2.txt" | Out-Null

Write-Host '--- notte 13: nome con lettere accentate (listino piu citta.txt con accenti veri) -> arriva sul desktop col nome giusto'
$nomeAcc = 'listino pi' + [char]0xF9 + ' citt' + [char]0xE0 + '.txt'
Set-Content -LiteralPath "$M\finto_drive\$nomeAcc" -Value 'accenti'
$n0 = @(Get-Content $logf).Count
ComeSystem 'file13' $fu 5
NuoveRighe $n0
Write-Host ('   arrivato col nome giusto: ' + (Test-Path -LiteralPath (Join-Path $desk $nomeAcc)) + ' (True) | sul desktop: ' + (@(Get-ChildItem $desk -File | ForEach-Object { $_.Name }) -join ', '))
Remove-Item -LiteralPath "$M\finto_drive\$nomeAcc" -Force

foreach ($n in 'impostazioni.xml', 'pericoloso.dll', 'sbagliato.txt', 'nuovonome.txt') { Remove-Item "$M\finto_drive\$n", "$M\finto_drive\$n.dest" -Force }

Titolo 'FILE SUBITO (cartella SUBITO, ogni 15 minuti, max 50 MB)'
Attivita 'File dall ufficio subito' | Write-Host
$tsu = Get-ScheduledTask -TaskName 'File dall ufficio subito' -ErrorAction SilentlyContinue
Write-Host ('   ripetizione: ' + $tsu.Triggers[0].Repetition.Interval + ', argomenti: ' + $tsu.Actions[0].Arguments)
New-Item -ItemType Directory -Force "$M\finto_drive_subito" | Out-Null
Set-Content "$M\finto_drive_subito\urgente.ini" -Value 'urgente versione 1'
Set-Content "$M\finto_drive_subito\urgente.ini.dest" -Value 'C:\FintoTS\Config'
$big = New-Object byte[] (60MB); [IO.File]::WriteAllBytes("$M\finto_drive_subito\troppogrande.bin", $big)
Set-Content "$M\finto_drive_subito\vietato.dll" -Value 'x'
Set-Content "$M\finto_drive_subito\vietato.dll.dest" -Value 'C:\Windows'
$fs = @("`$env:FILE_SUBITO = '1'", "`$env:FILE_ATTESA = '1'", "& 'C:\Manutenzione\file_ufficio.ps1' subito")
Write-Host '--- giro 1: urgente.ini messo subito, troppogrande e vietato rifiutati'
$n0 = @(Get-Content $logf).Count; $null = Pezzi
ComeSystem 'subito1' $fs 5
Write-Host ('   pezzi chiesti (1): ' + (Pezzi)); NuoveRighe $n0
Write-Host ('   urgente.ini = ' + (Get-Content 'C:\FintoTS\Config\urgente.ini' -Raw).Trim())
Write-Host '--- giro 2 (15 minuti dopo): niente di nuovo, NESSUNA riga nel log (i rifiutati non si ripetono)'
$n0 = @(Get-Content $logf).Count
ComeSystem 'subito2' $fs 5
Write-Host ('   pezzi chiesti (0): ' + (Pezzi) + ', righe nuove nel log (0): ' + (@(Get-Content $logf).Count - $n0))
Write-Host '--- giro 3: urgente.ini cambiato su Drive -> sostituito, vecchio salvato'
Set-Content "$M\finto_drive_subito\urgente.ini" -Value 'urgente versione 2'
$n0 = @(Get-Content $logf).Count
ComeSystem 'subito3' $fs 5
NuoveRighe $n0
Write-Host ('   urgente.ini = ' + (Get-Content 'C:\FintoTS\Config\urgente.ini' -Raw).Trim())
Write-Host '--- notte: la cartella SUBITO NON viene riletta dall attivita della notte'
$n0 = @(Get-Content $logf).Count
ComeSystem 'subito_notte' $fu 5
Write-Host ('   pezzi chiesti (0): ' + (Pezzi)); NuoveRighe $n0
Write-Host '--- Google spento durante il giorno: nessuna riga nel log'
Copy-Item "$M\google.txt" "$M\google_salvato.txt" -Force
Set-Content "$M\google.txt" -Value 'http://127.0.0.1:9/exec'
$n0 = @(Get-Content $logf).Count
ComeSystem 'subito_google_spento' $fs 3
Write-Host ('   righe nuove nel log (0): ' + (@(Get-Content $logf).Count - $n0))
Copy-Item "$M\google_salvato.txt" "$M\google.txt" -Force
Remove-Item "$M\finto_drive_subito" -Recurse -Force
Write-Host '--- stati mandati a Google:'
Get-Content "$M\web_richieste.txt" | Where-Object { $_ -match 'statofile' } | ForEach-Object { '   ' + [uri]::UnescapeDataString($_) -replace '&(pc|anydesk|ver)=[^&]*', '' } | Write-Host

Titolo 'SEGNALE DI ACCENSIONE come SYSTEM (attivita vera Avvio PC, dispositivi messi da parte): Google finto deve ricevere pc, negozio, versione e AnyDesk'
Move-Item "$M\dispositivi.txt" "$M\dispositivi_via.txt" -Force
schtasks /Run /TN 'Avvio PC' | Out-Null; Aspetta 'Avvio PC' 5
Get-Content "$M\web_richieste.txt" | ForEach-Object { '   RICHIESTA | ' + [uri]::UnescapeDataString($_) } | Write-Host
Titolo 'SEGNALE quando Google non risponde (attesa 1 minuto): deve scriverlo nel log, senza bloccarsi'
Set-Content "$M\google_vero.txt" -Value (Get-Content "$M\google.txt")
Set-Content "$M\google.txt" -Value 'http://localhost:8799/exec'
$n0 = @(Get-Content $logf).Count
Set-Content "$M\prova_segnale.ps1" -Encoding UTF8 -Value (@(Blocchi @()) + @("`$env:AVVIO_ATTESA = '1'") + @(Blocchi 'AVVIOJOB' | Select-Object -Skip ((Blocchi @()).Count)))
$t0 = Get-Date
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_segnale.ps1"
Write-Host ('   finito in ' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min')
NuoveRighe $n0
Move-Item "$M\google_vero.txt" "$M\google.txt" -Force
Move-Item "$M\dispositivi_via.txt" "$M\dispositivi.txt" -Force

Esegui 22 '22_verifica'
Titolo 'VERIFICA con guasti finti: attivita disattivata + file avvio.ps1 mancante + Google spento -> devono uscire NO'
Disable-ScheduledTask -TaskName 'Controllo giornaliero' | Out-Null
Rename-Item "$M\avvio.ps1" 'avvio.ps1.via'
Set-Content "$M\google_vero.txt" -Value (Get-Content "$M\google.txt")
Set-Content "$M\google.txt" -Value 'http://localhost:8799/exec'
Esegui 22 '22_verifica_guasti'
Enable-ScheduledTask -TaskName 'Controllo giornaliero' | Out-Null
Rename-Item "$M\avvio.ps1.via" 'avvio.ps1'
Move-Item "$M\google_vero.txt" "$M\google.txt" -Force

Titolo 'DIAGNOSI: prima diagnosi programmata da FAI TUTTO (domani alle 10)'
Write-Host ('diagnosi_automatica.txt: ' + (Get-Content "$M\diagnosi_automatica.txt" -ErrorAction SilentlyContinue))
Attivita 'Diagnosi PC' | Write-Host
Titolo 'DIAGNOSI breve (3 minuti) come SYSTEM: alla fine scrive il risultato nel log e prova a mandarlo per email'
$n0 = @(Get-Content $logf).Count
ComeSystem 'diag' @("`$env:DIAGNOSI_MINUTI = '3'", "& 'C:\Manutenzione\diagnosi.ps1'") 8
NuoveRighe $n0
function Interrompi($nome, $minuti, $dopo) {
    $f = "$M\test_$nome.ps1"
    Set-Content -LiteralPath $f -Value @("`$env:DIAGNOSI_MINUTI = '$minuti'", "& 'C:\Manutenzione\diagnosi.ps1'") -Encoding UTF8
    schtasks /Create /TN "Test $nome" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $f" /SC ONCE /ST 23:59 /RU SYSTEM /RL HIGHEST /F | Out-Null
    schtasks /Run /TN "Test $nome" | Out-Null
    Start-Sleep $dopo
    schtasks /End /TN "Test $nome" | Out-Null; schtasks /Delete /TN "Test $nome" /F | Out-Null
    Write-Host ('   PC "spento" dopo ' + $dopo + ' s. diagnosi_in_corso.txt: ' + ((Get-Content "$M\diagnosi_in_corso.txt" -ErrorAction SilentlyContinue) -join ' | '))
}
Titolo 'DIAGNOSI INTERROTTA e RIPRESA prima della fine (PC riavviato a meta)'
$n0 = @(Get-Content $logf).Count
Interrompi 'diagA' 3 70
ComeSystem 'riprA' @("& 'C:\Manutenzione\diagnosi.ps1' riprendi") 8
NuoveRighe $n0
Write-Host ('   diagnosi_in_corso.txt ancora presente (deve essere False): ' + (Test-Path "$M\diagnosi_in_corso.txt"))
Titolo 'DIAGNOSI INTERROTTA e PC riacceso DOPO la fine prevista (manda quello che ha)'
$n0 = @(Get-Content $logf).Count
Interrompi 'diagB' 2 40
Start-Sleep 90
ComeSystem 'riprB' @("& 'C:\Manutenzione\diagnosi.ps1' riprendi") 6
NuoveRighe $n0
Titolo 'RIPRESA senza diagnosi in corso (accensione normale): non deve fare niente'
$n0 = @(Get-Content $logf).Count
ComeSystem 'riprC' @("& 'C:\Manutenzione\diagnosi.ps1' riprendi") 3
NuoveRighe $n0
Esegui 13 '13_risultati'
Esegui 12 '12_avvia'
Attivita 'Diagnosi PC riprendi' | Write-Host
Attivita 'Diagnosi PC' | Write-Host
schtasks /End /TN 'Diagnosi PC' | Out-Null

Titolo 'ATTIVITA NOTTURNE come SYSTEM (email con password finta: devono dire NON inviata + motivo)'
Remove-Item "$M\ultima_pulizia_componenti.txt" -Force -ErrorAction SilentlyContinue
$n0 = @(Get-Content $logf).Count
schtasks /Run /TN 'Controllo giornaliero' | Out-Null; Aspetta 'Controllo giornaliero' 10
schtasks /Run /TN 'Manutenzione SQL' | Out-Null; Aspetta 'Manutenzione SQL' 30
schtasks /Run /TN 'Pulizia settimanale' | Out-Null; Aspetta 'Pulizia settimanale' 60
NuoveRighe $n0
Write-Host ('ultima_pulizia_componenti.txt: ' + (Get-Content "$M\ultima_pulizia_componenti.txt" -ErrorAction SilentlyContinue))
Write-Host '--- sql log ---'
Get-Content "$M\sql_$env:COMPUTERNAME.txt" -Tail 8 | Write-Host

Titolo 'LOG SQL A PEZZETTI: manutenzione SQL come SYSTEM con soglia 50 VLF -> NegozioVlf (SIMPLE) sistemato, NegozioVlfFull (FULL) solo segnalato'
StatoSql 'PRIMA della sistemazione del log'
ComeSystem 'vlf' @("`$env:VLF_SOGLIA = '50'", "& 'C:\Manutenzione\manutenzione_sql.ps1'") 30
Get-Content "$M\sql_$env:COMPUTERNAME.txt" -Tail 14 | Write-Host
StatoSql 'DOPO la sistemazione del log (NegozioVlf: meno VLF, stessi dati; NegozioVlfFull: uguale)'
Titolo 'DETTAGLI SQL (diagnosi): priority boost, statistiche automatiche, VLF'
Set-Content "$M\prova_dettagli.ps1" -Encoding UTF8 -Value (@(Blocchi @()) + @("DettagliSql | ForEach-Object { Write-Host ('   ' + `$_) }", "Write-Host ('   .NET ngen secondi: ' + (OttimizzaNet))"))
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_dettagli.ps1"

Titolo 'RIPARAZIONE WINDOWS: stanotte c era la pulizia componenti -> deve essere rimandata'
Write-Host ('   ' + ((Get-Content $logf | Select-String 'Riparazione Windows') -join ' / '))
Titolo 'RIPARAZIONE WINDOWS come SYSTEM (pulizia componenti di 7 giorni fa): deve fare DISM + SFC'
(Get-Item "$M\ultima_pulizia_componenti.txt").LastWriteTime = (Get-Date).AddDays(-7)
Remove-Item "$M\ultima_riparazione.txt" -Force -ErrorAction SilentlyContinue
$w0 = Get-Date
while (@(Get-Process -Name TiWorker, TrustedInstaller, wusa -ErrorAction SilentlyContinue).Count -gt 0 -and ((Get-Date) - $w0).TotalMinutes -lt 12) { Start-Sleep 15 }
Write-Host ('   attesa fine TrustedInstaller: ' + [math]::Round(((Get-Date) - $w0).TotalMinutes, 1) + ' min, riavvio in attesa: ' + (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'))
$n0 = @(Get-Content $logf).Count
$t0 = Get-Date
schtasks /Run /TN 'Pulizia settimanale' | Out-Null; Aspetta 'Pulizia settimanale' 90
NuoveRighe $n0
Write-Host ('   ultima_riparazione.txt: ' + (Get-Content "$M\ultima_riparazione.txt" -ErrorAction SilentlyContinue))
$cbs = "$env:windir\Logs\CBS\CBS.log"
Write-Host ('   righe [SR] in CBS.log da questa prova: ' + @(Get-Content $cbs | Where-Object { $_ -match '\[SR\]' -and $_.Length -ge 19 -and ([datetime]$_.Substring(0, 19)) -ge $t0 }).Count)
Get-Content $cbs | Where-Object { $_ -match '\[SR\]' } | Select-Object -Last 5 | ForEach-Object { '   CBS | ' + $_ } | Write-Host
Titolo 'RIPARAZIONE WINDOWS: di nuovo la stessa settimana -> gia fatta, non deve ripartire'
$n0 = @(Get-Content $logf).Count
$prova = @(Blocchi @()) + @(Blocchi 'RIPARAJOB' | Select-Object -Skip ((Blocchi @()).Count))
Set-Content "$M\prova_riparajob.ps1" -Value $prova -Encoding UTF8
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_riparajob.ps1"
NuoveRighe $n0
Titolo 'RIPARAZIONE WINDOWS: CBS.log finto con file NON riparabili -> PROBLEMA + avviso + report'
$ora = Get-Date
$fin = "$M\cbs_finto.log"
Set-Content $fin -Encoding ASCII -Value @(
    ($ora.AddMinutes(-90).ToString('yyyy-MM-dd HH:mm:ss') + ', Info  CSI  00000001 [SR] Cannot repair member file [l:10]"vecchio.dll" (prima della prova, non deve contare)'),
    ($ora.AddSeconds(5).ToString('yyyy-MM-dd HH:mm:ss') + ', Info  CSI  00000002 [SR] Verifying 100 components'),
    ($ora.AddSeconds(6).ToString('yyyy-MM-dd HH:mm:ss') + ', Info  CSI  00000003 [SR] Repairing corrupted file \??\C:\Windows\System32\a.dll'),
    ($ora.AddSeconds(7).ToString('yyyy-MM-dd HH:mm:ss') + ', Info  CSI  00000004 [SR] Cannot repair member file [l:10]"b.dll" of Microsoft-Windows-Prova'),
    ($ora.AddSeconds(8).ToString('yyyy-MM-dd HH:mm:ss') + ', Info  CSI  00000005 [SR] Cannot repair member file [l:10]"c.dll" of Microsoft-Windows-Prova'),
    ($ora.AddSeconds(9).ToString('yyyy-MM-dd HH:mm:ss') + ', Info  CSI  00000006 [SR] Verify complete'))
Copy-Item "$M\ultima_riparazione.txt" "$M\ultima_riparazione_vera.txt" -Force -ErrorAction SilentlyContinue
Remove-Item "$M\email_finte.txt", "$M\avvisi_inviati.txt" -Force -ErrorAction SilentlyContinue
$prova = @(Blocchi @()) + $finto + @("`$env:CBS_LOG = '$fin'", "`$env:LOG = '$logf'",
    "`$e = EsitoRiparazione ([datetime]'$($ora.ToString('yyyy-MM-dd HH:mm:ss'))') 0; Write-Host ('   finto: Ok=' + `$e.Ok + ' | ' + `$e.Testo + '   (atteso Ok=False, 2 non riparati)')",
    "if (-not `$e.Ok) { Avviso 'File di Windows danneggiati' `$e.Testo }",
    "`$e = EsitoRiparazione ([datetime]'$($ora.AddMinutes(5).ToString('yyyy-MM-dd HH:mm:ss'))') 0; Write-Host ('   finto senza righe recenti: Ok=' + `$e.Ok + ' | ' + `$e.Testo)",
    "`$e = EsitoRiparazione ([datetime]'$($ora.ToString('yyyy-MM-dd HH:mm:ss'))') 0; Write-Host ('   di nuovo con errori, per il report')") + @(Blocchi 'REPORT' | Select-Object -Skip ((Blocchi @()).Count))
Set-Content "$M\prova_cbs.ps1" -Value $prova -Encoding UTF8
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_cbs.ps1"
Get-Content "$M\email_finte.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -match '^(======|OGGETTO)|File di Windows|danneggiat|Dispositivi in rete|Ora del PC|^  - ' } | Write-Host
Remove-Item "$M\email_finte.txt", "$M\avvisi_inviati.txt", $fin -Force -ErrorAction SilentlyContinue
if (Test-Path "$M\ultima_riparazione_vera.txt") { Move-Item "$M\ultima_riparazione_vera.txt" "$M\ultima_riparazione.txt" -Force }
Esegui 19 '19_ripara'
Write-Host ('   ultima_riparazione.txt: ' + (Get-Content "$M\ultima_riparazione.txt" -ErrorAction SilentlyContinue))

Titolo 'COPIA DELLO SCHERMO in una finestra vera'
$fs = "$M\prova_schermo.txt"
Remove-Item $fs -Force -ErrorAction SilentlyContinue
$cmdf = "$M\prova_schermo.cmd"
Set-Content $cmdf -Encoding ASCII -Value @('@echo off', 'echo RIGA DI PROVA 111', 'echo RIGA DI PROVA 222', "set `"LOG=$fs`"", "set `"SELF=$bat`"", ("powershell -NoProfile -ExecutionPolicy Bypass -Command `"`$f=Get-Content -LiteralPath '%SELF%'; function B(`$n) { `$s=[array]::IndexOf(`$f,'#INIZIO_'+`$n); `$e=[array]::IndexOf(`$f,'#FINE_'+`$n); `$f[(`$s+1)..(`$e-1)] }; Invoke-Expression ((@(B 'COMUNE') + @(B 'SCHERMO')) -join [Environment]::NewLine)`""))
Start-Process cmd.exe -ArgumentList '/c', "`"$cmdf`"" -Wait
if (Test-Path $fs) { Get-Content $fs | Where-Object { $_ -ne '' } | Write-Host } else { Write-Host 'ERRORE: copia dello schermo non scritta' }

Esegui 10 '10_stato'

Titolo 'CONTATORI PRESTAZIONI: finti rotti -> la riparazione (winmgmt /resyncperf) deve partire e dire riparati'
$n0 = @(Get-Content $logf).Count
Set-Content "$M\prova_contatori.ps1" -Encoding UTF8 -Value (@(Blocchi @()) + @("`$env:LOG = '$logf'", "Write-Host ('   prima, contatori veri: ' + (ContatoriOk))", "`$env:CONTATORI_FINTI_ROTTI = '1'", "`$r = RiparaContatori; Write-Host ('   riparazione: Ok=' + `$r.Ok + ' Riparati=' + `$r.Riparati + ' | ' + `$r.Testo)", "`$env:CONTATORI_FINTI_ROTTI = ''", "Write-Host ('   dopo: ' + (ContatoriOk) + ' | ' + (RiparaContatori).Testo)"))
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_contatori.ps1"
NuoveRighe $n0
Titolo 'DIAGNOSI con contatori rotti (csv finto con CPU sempre 0 e nessun programma): deve dire NON MISURATA, non Risorse OK'
$fcsv = "$M\diagnosi_" + $env:COMPUTERNAME + '_2099-01-01_1000.csv'
$csvFinto = @('Ora;CPU;RAMliberaMB;RAMliberaPerc;DiscoOccupato;DiscoMs;Critico;TopProcesso;TopCPU;TopRAM')
foreach ($k in 0..30) { $csvFinto += ('01/01/2099 10:' + $k.ToString('00') + ';0;11000;69;0;0;;;;') }
Set-Content $fcsv -Value $csvFinto
Set-Content "$M\prova_diag0.ps1" -Encoding UTF8 -Value (@(Blocchi @()) + @("RapportoDiagnosi `$true"))
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_diag0.ps1" | Where-Object { $_ -match 'CPU:|DISCO:|RAM:|NON MISURAT|Risorse del PC' } | Write-Host
Remove-Item $fcsv -Force

Titolo 'MENU NUOVO: navigazione (risposte da file): 3, 4, 6, 8, 9 e indietro, poi esci'
$inp = "$M\menu_input.txt"
Set-Content $inp -Encoding ASCII -Value @('3', '0', '4', '0', '6', '0', '8', '0', '9', '0', '77', '0')
$env:NEGOZIO_FINESTRA = '1'
$out = @(cmd /c "`"$bat`" < `"$inp`"" 2>&1)
$env:NEGOZIO_FINESTRA = ''
$out | ForEach-Object { [string]$_ } | Where-Object { $_ -match '^\s+\d+ - |^\s{3}[A-Z][A-Z ()]{8,}' } | ForEach-Object { '   MENU | ' + $_.Trim() } | Write-Host
Write-Host ('   menu principale mostrato ' + @($out | Where-Object { [string]$_ -match 'MANUTENZIONE PC NEGOZI' }).Count + ' volte (atteso 7: inizio, 5 ritorni, scelta 77 non valida)')
Esegui 23 '23_verifica_e_stato'

Titolo 'LOG GRANDE: sopra 5 MB deve diventare _vecchio'
$big = 'x' * 1000
$sb = New-Object System.Text.StringBuilder; 1..5200 | ForEach-Object { [void]$sb.AppendLine($big) }; Add-Content $logf $sb.ToString()
Write-Host ('Prima: ' + [math]::Round((Get-Item $logf).Length / 1MB, 1) + ' MB')
& cmd.exe /c "`"$bat`" 99" *> $null
Write-Host ('Dopo: log ' + [math]::Round((Get-Item $logf).Length / 1KB) + ' KB, vecchio esiste=' + (Test-Path "$M\log_${env:COMPUTERNAME}_vecchio.txt"))

Esegui 22 '22_verifica_dopo_le_notti'
Titolo 'AGGIORNAMENTO AUTOMATICO 1: Google manda una pagina sbagliata -> ignorata, niente aggiornamento'
$n0 = @(Get-Content $logf).Count
$verPrima = (Get-Content "$M\versione.txt" -Raw).Trim()
Set-Content "$M\web_modo.txt" -Value 'SPAZZATURA'
Set-Content "$M\prova_agg.ps1" -Encoding UTF8 -Value (@(Blocchi @()) + @("`$env:LOG = '$logf'; ControllaAggiornamento; Write-Host ('   attivita Aggiornamento manutenzione: ' + [bool](Get-ScheduledTask -TaskName 'Aggiornamento manutenzione'))"))
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_agg.ps1"
Write-Host '   -- Google dice NESSUNO --'
Set-Content "$M\web_modo.txt" -Value 'NESSUNO'
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_agg.ps1"
Write-Host '   -- Google manda la STESSA versione --'
Copy-Item $bat "$M\stessa.bat" -Force
Set-Content "$M\web_modo.txt" -Value "$M\stessa.bat"
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_agg.ps1"
NuoveRighe $n0
Titolo 'AGGIORNAMENTO AUTOMATICO 2: versione nuova 31/12/2026-9 -> il controllo giornaliero (SYSTEM) la scarica e programma l installazione'
$nuovo = ([regex]'(?m)^set "VERSIONE=[^"]+"').Replace([IO.File]::ReadAllText($bat), 'set "VERSIONE=31/12/2026-9"', 1)
[IO.File]::WriteAllText("$M\nuova.bat", ($nuovo -replace "`r`n", "`n"), [Text.Encoding]::ASCII)
Set-Content "$M\web_modo.txt" -Value "$M\nuova.bat"
$n0 = @(Get-Content $logf).Count
schtasks /Run /TN 'Controllo giornaliero' | Out-Null; Aspetta 'Controllo giornaliero' 10
NuoveRighe $n0
Attivita 'Aggiornamento manutenzione' | Write-Host
$fa = "$M\aggiornamento\manutenzione_negozi.bat"
if (Test-Path $fa) { $by = [IO.File]::ReadAllBytes($fa); Write-Host ('   file scaricato: ' + $by.Length + ' byte, righe CRLF: ' + ([regex]::Matches([Text.Encoding]::ASCII.GetString($by), "`r`n").Count) + ', LF da sole: ' + ([regex]::Matches([Text.Encoding]::ASCII.GetString($by), "(?<!`r)`n").Count) + ', uguale al nuovo (a parte CRLF): ' + (([Text.Encoding]::ASCII.GetString($by) -replace "`r`n", "`n") -eq ($nuovo -replace "`r`n", "`n"))) } else { Write-Host '   ERRORE: file non scaricato' }
Titolo 'AGGIORNAMENTO AUTOMATICO 3: l installazione (opzione 11 automatica come SYSTEM) parte adesso invece che alle 02:30'
$n0 = @(Get-Content $logf).Count
Set-ScheduledTask -TaskName 'Aggiornamento manutenzione' -Trigger (New-ScheduledTaskTrigger -Once -At (Get-Date).AddDays(1)) | Out-Null
schtasks /Run /TN 'Aggiornamento manutenzione' | Out-Null; Aspetta 'Aggiornamento manutenzione' 40
Write-Host ('   versione installata (attesa 31/12/2026-9): ' + (Get-Content "$M\versione.txt" -Raw).Trim())
Write-Host ('   file in C:\Manutenzione: ' + ((Select-String -Path "$M\manutenzione_negozi.bat" -Pattern 'set "VERSIONE=' | Select-Object -First 1).Line))
@(Get-Content $logf)[$n0..(@(Get-Content $logf).Count - 1)] | Where-Object { $_ -match 'Avviato file versione|FAI TUTTO completato|ERRORE|Verifica:' } | ForEach-Object { '   LOG | ' + $_ } | Write-Host
Write-Host '   -- il giorno dopo: stessa versione, niente da fare --'
& powershell -NoProfile -ExecutionPolicy Bypass -File "$M\prova_agg.ps1"
foreach ($n in 'Controllo giornaliero', 'Pulizia settimanale', 'Manutenzione SQL', 'Avvio PC') { Attivita $n | Write-Host }
Titolo 'AGGIORNAMENTO AUTOMATICO: rimetto la versione del test in C:\Manutenzione'
Copy-Item $bat "$M\manutenzione_negozi.bat" -Force
Set-Content "$M\versione.txt" -Value $verPrima
New-Item -ItemType File -Force "$M\web_stop.txt" | Out-Null
Start-Sleep 2
Stop-Job $web -ErrorAction SilentlyContinue; Remove-Job $web -Force -ErrorAction SilentlyContinue
Write-Host ('   versione: ' + (Get-Content "$M\versione.txt" -Raw).Trim())

Esegui 16 '16_ripristina'
$rimaste = @('Manutenzione SQL', 'Pulizia settimanale', 'Controllo giornaliero', 'Diagnosi PC', 'Diagnosi PC riprendi', 'Avvio PC', 'File dall ufficio', 'File dall ufficio subito', 'Aggiornamento manutenzione', 'Registratore blocchi cassa', 'Problemi SQL cassa' | Where-Object { Get-ScheduledTask -TaskName $_ -ErrorAction SilentlyContinue })
Controlla ('dopo il ripristino nessuna attivita del file' + $(if ($rimaste) { ': ' + ($rimaste -join ', ') } else { '' })) ($rimaste.Count -eq 0)
foreach ($n in 'shutdown', 'Manutenzione SQL', 'Pulizia settimanale', 'Controllo giornaliero', 'Diagnosi PC', 'Diagnosi PC riprendi', 'Controllo dispositivi', 'Segnale accensione', 'Avvio PC', 'Aggiornamento manutenzione') { Attivita $n | Write-Host }
Write-Host ('   File dall ufficio dopo ripristino (deve essere ASSENTE): ' + $(if (Get-ScheduledTask -TaskName 'File dall ufficio' -ErrorAction SilentlyContinue) { 'PRESENTE' } else { 'ASSENTE' }) + ', file sul desktop rimasti: ' + @(Get-ChildItem 'C:\Users\Public\Desktop\File ufficio' -File -ErrorAction SilentlyContinue).Count)
Write-Host ('   Avvio PC dopo ripristino (deve essere ASSENTE): ' + $(if (Get-ScheduledTask -TaskName 'Avvio PC' -ErrorAction SilentlyContinue) { 'PRESENTE' } else { 'ASSENTE' }))

Veloci 'DOPO RIPRISTINO (deve essere come PRIMA)'
RiavviaSql 'per vedere IFI tornato come prima'
StatoSql 'DOPO RIPRISTINO (deve essere come PRIMA, IFI N)'
Titolo 'BACKUP VECCHIO (senza i valori Atlas): opzione 7 li deve aggiungere prima di cambiarli, poi 16 li rimette'
$fr = "$M\backup_originale\registro.xml"
$nomiA = @('Enabled','DisablePCA','AITEnable','DisableInventory','DisableUAR','Disabled','StartupDelayInMSec','AutoDownload','AllowCloudSearch','ConnectedSearchUseWeb','DisableWebSearch','DisableSearchBoxSuggestions','BingSearchEnabled','workCompleted','Win32PrioritySeparation','SystemResponsiveness','NtfsDisableLastAccessUpdate')
$nomiA += @('TargetReleaseVersion', 'ProductVersion', 'TargetReleaseVersionInfo', 'ExcludeWUDriversInQualityUpdate')
$r = @(Import-Clixml $fr | Where-Object { $nomiA -notcontains $_.Name }); $r | Export-Clixml $fr
Remove-Item "$M\backup_originale\attivita_extra.xml" -Force
$fsv = "$M\backup_originale\servizi.xml"; @(Import-Clixml $fsv | Where-Object { $_.Name -ne 'WSAIFabricSvc' }) | Export-Clixml $fsv
Write-Host ('WSAIFabricSvc nel backup servizi dopo averlo tolto: ' + [bool](Import-Clixml $fsv | Where-Object { $_.Name -eq 'WSAIFabricSvc' }))
Write-Host ('Voci nel backup dopo averle tolte: ' + $r.Count)
Esegui 7 '7_velocizza_backup_vecchio'
Esegui 4 '4_windows_update_backup_vecchio'
Write-Host ('Voci Windows Update nel backup dopo opzione 4: ' + @(Import-Clixml $fr | Where-Object { @('TargetReleaseVersion', 'ProductVersion', 'TargetReleaseVersionInfo', 'ExcludeWUDriversInQualityUpdate') -contains $_.Name }).Count)
Write-Host ('WSAIFabricSvc nel backup servizi dopo opzione 7: ' + (@(Import-Clixml $fsv | Where-Object { $_.Name -eq 'WSAIFabricSvc' } | ForEach-Object { $_.StartMode }) -join ','))
Write-Host ('Voci nel backup dopo opzione 7: ' + @(Import-Clixml $fr).Count + '   attivita_extra.xml esiste: ' + (Test-Path "$M\backup_originale\attivita_extra.xml"))
Esegui 16 '16_ripristina_bis' 'non riesco a collegarmi'
Veloci 'DOPO SECONDO RIPRISTINO (deve essere come PRIMA)'

Titolo 'LOG (ultime 120 righe)'
Get-Content $logf -Tail 120 | Write-Host

Titolo ('RISULTATO: ' + $script:no + ' controlli NO')
if ($script:no -gt 0) { exit 1 }
exit 0
