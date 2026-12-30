# Test opzione 10 (PC nuovo) su un Windows pulito, senza SQL: prima PRINCIPALE, poi SECONDARIO verso se stesso
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$bat = Join-Path $root 'manutenzione_negozi.bat'
$ris = Join-Path $root 'risultati'
New-Item -ItemType Directory -Force $ris | Out-Null
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
$script:no = 0
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:no++ } }
function Uscita($nome) { [IO.File]::ReadAllText((Join-Path $ris ('out_' + $nome + '.txt'))) }
function Lancia($codice, $nome, $amb) {
    Titolo $nome
    foreach ($k in $amb.Keys) { [Environment]::SetEnvironmentVariable($k, [string]$amb[$k], 'Process') }
    $t0 = Get-Date
    $out = Join-Path $ris ('out_' + $nome + '.txt')
    & cmd.exe /c "`"$bat`" $codice" *> $out
    Get-Content $out | Where-Object { $_ -ne '' } | ForEach-Object { $_ -replace [char]12, '' } | Write-Host
    Write-Host ('---- fine in ' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min')
    foreach ($k in $amb.Keys) { [Environment]::SetEnvironmentVariable($k, $null, 'Process') }
    Controlla ($nome + ': nessun errore di PowerShell') (-not ((Uscita $nome) -cmatch 'CategoryInfo|FullyQualifiedErrorId|ParserError'))
}
$pw = 'Cassa#Rete2026x'
$sa = 'Sa.Prova.2026!x'
$comune = @{ NUOVO_NEGOZIO = 'Tartini'; NUOVO_NOMEPC = $env:COMPUTERNAME; NUOVO_UTENTE = 'negozio'; NUOVO_PASSWORD = $pw; NUOVO_IPFISSO = 'NO' }

Titolo 'PRIMA: SQL presente?'
Write-Host ('   istanze SQL: ' + ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue).PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { $_.Name }))

# Google finto: il modello SQL arriva da li (come se Sanctis avesse fatto 6 > 4). Senza pc= risponde ERRORE come quello vero
New-Item -ItemType Directory -Force 'C:\Manutenzione' | Out-Null
'{"Istanza":"RETAIL","Versione":"2025","Lingua":"en-US","Collation":"Latin1_General_CI_AS","Misto":true,"Porta":"1433","Negozio":"Sanctis","PC":"CHINAMI","Data":"09/12/2026 10:00"}' | Set-Content 'C:\Manutenzione\web_profilo.txt' -Encoding ASCII
$web = Start-Job -ScriptBlock {
    $l = New-Object System.Net.HttpListener; $l.Prefixes.Add('http://localhost:8766/'); $l.Start()
    while ($true) {
        $c = $l.GetContext(); $q = $c.Request.QueryString
        Add-Content 'C:\Manutenzione\web_richieste.txt' ((Get-Date -Format 'HH:mm:ss') + ' ' + $c.Request.Url.Query)
        if (-not $q['pc']) { $txt = 'ERRORE: manca il nome del PC' }
        elseif ($q['tipo'] -eq 'leggiprofilo') { $txt = 'NESSUNO'; if (Test-Path 'C:\Manutenzione\web_profilo.txt') { $txt = (Get-Content 'C:\Manutenzione\web_profilo.txt' -Raw).Trim() } }
        elseif ($q['tipo'] -eq 'profilo') { Set-Content 'C:\Manutenzione\web_profilo.txt' $q['dati']; $txt = 'OK' }
        else { $txt = 'OK' }
        $b = [Text.Encoding]::UTF8.GetBytes($txt); $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close()
    }
}
Start-Sleep 3

# ruolo sbagliato in modo automatico: deve fermarsi subito (non girare all infinito)
Lancia 24 'ruolo_sbagliato' @{ NUOVO_RUOLO = 'X' }

$nomeVero = $env:COMPUTERNAME
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_NOMEPC'] = 'CASSA-PROVA'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'; $p['NUOVO_GOOGLE'] = 'http://localhost:8766/exec'
Lancia 24 'nuovo_principale_prima_del_riavvio' $p
$u1 = Uscita 'nuovo_principale_prima_del_riavvio'
Controlla 'riepilogo: 1) riavvia, 2) rilancia la 10 per SQL' ($u1 -match '1\) RIAVVIA il PC' -and $u1 -match '2\) rilancia l opzione 10 e rispondi S: SQL non e ancora installato' -and $u1 -match 'SQL Server:\s+non ancora installato' -and $u1 -match '3\) installa TS Retail' -and $u1 -match '4\) poi FAI TUTTO')
Write-Host ('   link Google salvato dal PC nuovo: ' + (Get-Content 'C:\Manutenzione\google.txt' -ErrorAction SilentlyContinue))
Write-Host ('   SQL installato prima del riavvio (deve essere NO): ' + [bool](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue))
$fr = 'C:\Manutenzione\nuovo_pc_risposte.txt'
Write-Host ('   risposte salvate per dopo il riavvio (deve essere True): ' + (Test-Path $fr) + ', password in chiaro dentro (deve essere False): ' + [bool](Select-String -Path $fr -SimpleMatch $pw -ErrorAction SilentlyContinue) + ' / ' + [bool](Select-String -Path $fr -SimpleMatch $sa -ErrorAction SilentlyContinue))
Write-Host ('   nome del negozio per email e Google (negozio.txt): ' + (Get-Content 'C:\Manutenzione\negozio.txt' -ErrorAction SilentlyContinue))

# disco NVMe con settori da 16 KB (Windows 11): prima volta mette la correzione Microsoft e chiede il riavvio, NON installa SQL
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'; $p['SETTORE_FINTO'] = '16384'
Lancia 24 'disco_settori_16k' $p
$u1 = Uscita 'disco_settori_16k'
Controlla 'disco 16K, riepilogo: 1) riavvia, 2) rilancia la 10, SQL non ancora installato' ($u1 -match '1\) RIAVVIA il PC' -and $u1 -match '2\) rilancia l opzione 10 e rispondi S: SQL non e ancora installato' -and $u1 -match 'SQL Server:\s+non ancora installato')
$kSet = 'HKLM:\SYSTEM\CurrentControlSet\Services\stornvme\Parameters\Device'
Write-Host ('   correzione Microsoft nel registro (deve essere * 4095): ' + ((Get-ItemProperty -LiteralPath $kSet -Name ForcedPhysicalSectorSizeInBytes -ErrorAction SilentlyContinue).ForcedPhysicalSectorSizeInBytes -join ','))
Write-Host ('   SQL installato (deve essere NO): ' + [bool](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue))
# dopo il riavvio (correzione gia messa) deve installare normalmente anche se il disco dice ancora 16 KB: niente giro infinito
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'; $p['SETTORE_FINTO'] = '16384'
Lancia 24 'nuovo_principale' $p
$u1 = Uscita 'nuovo_principale'
Controlla 'riepilogo a posto: niente riavvio, 1) installa TS Retail, 2) FAI TUTTO' ($u1 -match '1\) installa TS Retail' -and $u1 -match '2\) poi FAI TUTTO' -and $u1 -notmatch 'RIAVVIA il PC' -and $u1 -match 'SQL Server:\s+\S+\\RETAIL')
Remove-ItemProperty -LiteralPath $kSet -Name ForcedPhysicalSectorSizeInBytes -ErrorAction SilentlyContinue
Write-Host ('   nome dopo il riavvio (deve essere quello di adesso, cambio annullato): ' + (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName').ComputerName)

Titolo 'CONTROLLI DOPO IL PRINCIPALE'
foreach ($x in @(@('Chrome', 'Google\Chrome\Application\chrome.exe'), @('TeamViewer', 'TeamViewer\TeamViewer.exe'), @('WinRAR', 'WinRAR\WinRAR.exe'), @('AnyDesk', 'AnyDesk\AnyDesk.exe'))) { $ok = (Test-Path (Join-Path $env:ProgramFiles $x[1])) -or (Test-Path (Join-Path ${env:ProgramFiles(x86)} $x[1])); Write-Host ('   PROGRAMMA ' + $x[0] + ' installato: ' + $ok) }
Write-Host ('   servizio TeamViewer: ' + (Get-Service TeamViewer -ErrorAction SilentlyContinue).Status)
$u = Get-LocalUser -Name 'negozio' -ErrorAction SilentlyContinue
Write-Host ('   utente negozio: ' + [bool]$u + ', password non scade: ' + ($u.PasswordExpires -eq $null) + ', negli Amministratori: ' + [bool](Get-LocalGroupMember -SID 'S-1-5-32-544' | Where-Object { $_.Name -like '*\negozio' }))
$sh = Get-SmbShare -Name 'C' -ErrorAction SilentlyContinue
Write-Host ('   condivisione C: ' + $sh.Path + ' | ' + ((Get-SmbShareAccess -Name 'C' -ErrorAction SilentlyContinue | ForEach-Object { $_.AccountName + '=' + $_.AccessRight }) -join ', '))
Write-Host ('   firewall: ' + ((Get-NetFirewallRule -DisplayName 'Negozio - *' | ForEach-Object { $_.DisplayName }) -join ', '))
Write-Host ('   rete: ' + ((Get-NetConnectionProfile | ForEach-Object { $_.InterfaceAlias + '=' + $_.NetworkCategory }) -join ', '))
$k = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue
Write-Host ('   istanze SQL: ' + (($k.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { $_.Name + '=' + $_.Value }) -join ', '))
try {
    $cn = New-Object System.Data.SqlClient.SqlConnection ("Server=127.0.0.1,1433;Database=master;User ID=sa;Password=$sa;Connect Timeout=15")
    $cn.Open(); $c = $cn.CreateCommand()
    $c.CommandText = "SELECT CONVERT(varchar(100), @@SERVERNAME) COLLATE DATABASE_DEFAULT + ' | ' + CONVERT(varchar(50), SERVERPROPERTY('Edition')) COLLATE DATABASE_DEFAULT + ' | ' + CONVERT(varchar(30), SERVERPROPERTY('ProductVersion')) COLLATE DATABASE_DEFAULT + ' | ' + CONVERT(varchar(60), SERVERPROPERTY('Collation')) COLLATE DATABASE_DEFAULT + ' | misto=' + CONVERT(varchar(5), 1 - CONVERT(int, SERVERPROPERTY('IsIntegratedSecurityOnly')))"
    Write-Host ('   SQL con sa sulla porta 1433: OK - ' + $c.ExecuteScalar())
    $c.CommandText = "SELECT CASE WHEN DB_ID(N'TARTINI') IS NULL THEN 'MANCA' ELSE 'TARTINI presente, ' + CONVERT(varchar(60), DATABASEPROPERTYEX(N'TARTINI', 'Collation')) + ', ' + CONVERT(varchar(20), DATABASEPROPERTYEX(N'TARTINI', 'Recovery')) END"; Write-Host ('   database del negozio: ' + $c.ExecuteScalar()); $cn.Close()
} catch { Write-Host ('   SQL con sa sulla porta 1433: ERRORE ' + $_.Exception.Message) }
Write-Host ('   SQLBrowser: ' + (Get-Service SQLBrowser -ErrorAction SilentlyContinue).Status + ' / ' + (Get-Service SQLBrowser -ErrorAction SilentlyContinue).StartType)
Write-Host ('   AnyDesk: ' + (Test-Path "${env:ProgramFiles(x86)}\AnyDesk\AnyDesk.exe"))
$fr = Get-ChildItem 'C:\Users\Public\Desktop' -Filter 'PC nuovo - *.txt' | Select-Object -First 1
if ($fr) { Write-Host ('   riepilogo sul desktop: ' + $fr.Name); Get-Content $fr.FullName | ForEach-Object { Write-Host ('     ' + $_) }; Write-Host ('   password nel riepilogo: ' + [bool](Select-String -Path $fr.FullName -SimpleMatch $pw) + ' / ' + [bool](Select-String -Path $fr.FullName -SimpleMatch $sa)) }
Write-Host ('   password nel log: ' + [bool](Select-String -Path "C:\Manutenzione\log_$env:COMPUTERNAME.txt" -SimpleMatch $pw -ErrorAction SilentlyContinue))

Titolo 'SQL ricorda un nome vecchio del PC (come dopo un cambio nome): lo deve sistemare'
try {
    $cn = New-Object System.Data.SqlClient.SqlConnection ("Server=127.0.0.1,1433;Database=master;User ID=sa;Password=$sa;Connect Timeout=15"); $cn.Open(); $c = $cn.CreateCommand()
    $c.CommandText = 'SELECT @@SERVERNAME'; $v = [string]$c.ExecuteScalar()
    $c.CommandText = "EXEC sp_dropserver N'$v'; EXEC sp_addserver N'VECCHIO-NOME\RETAIL', 'local'"; $null = $c.ExecuteNonQuery(); $cn.Close()
    Restart-Service 'MSSQL$RETAIL' -Force; Start-Sleep 5
    $cn.Open(); $c.CommandText = 'SELECT @@SERVERNAME'; Write-Host ('   @@SERVERNAME finto: ' + $c.ExecuteScalar()); $cn.Close()
} catch { Write-Host ('   preparazione: ' + $_.Exception.Message) }
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'
Lancia 24 'nuovo_principale_di_nuovo' $p
try { $cn.Open(); $c.CommandText = "SELECT CONVERT(varchar(100), @@SERVERNAME) COLLATE DATABASE_DEFAULT + ' / ' + CONVERT(varchar(100), SERVERPROPERTY('ServerName')) COLLATE DATABASE_DEFAULT"; Write-Host ('   @@SERVERNAME dopo (i due uguali): ' + $c.ExecuteScalar()); $cn.Close() } catch { Write-Host ('   ' + $_.Exception.Message) }

Lancia 16 'ripristino_dopo_pc_nuovo' @{}
Titolo 'DOPO IL RIPRISTINO: le porte e la condivisione per gli altri PC devono restare'
Write-Host ('   regole: ' + ((Get-NetFirewallRule -DisplayName 'Negozio - *' -ErrorAction SilentlyContinue | ForEach-Object { $_.DisplayName + '=' + $_.Enabled }) -join ', '))
Write-Host ('   condivisione C: ' + [bool](Get-SmbShare -Name 'C' -ErrorAction SilentlyContinue) + ', SQL 1433 risponde: ' + [bool](Test-NetConnection 127.0.0.1 -Port 1433 -InformationLevel Quiet -WarningAction SilentlyContinue) + ', condivisione file nel firewall: ' + @(Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object { $_.Enabled -eq 'True' }).Count + ' regole attive')
Remove-Item 'C:\Manutenzione\web_profilo.txt' -Force
Lancia 25 'modello_sql' @{}
Write-Host ('   modello arrivato a Google: ' + (Get-Content 'C:\Manutenzione\web_profilo.txt' -Raw -ErrorAction SilentlyContinue))
Write-Host ('   profilo_sql.txt: ' + (Get-Content 'C:\Manutenzione\profilo_sql.txt' -Raw -ErrorAction SilentlyContinue))
Write-Host '   richieste a Google:'; Get-Content 'C:\Manutenzione\web_richieste.txt' | ForEach-Object { '     ' + [uri]::UnescapeDataString($_) } | Write-Host

$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'S'; $p['NUOVO_PRINCIPALE'] = $env:COMPUTERNAME
Lancia 24 'nuovo_secondario' $p
Write-Host ('   credenziali ricordate: ' + ((& cmdkey /list | Select-String $env:COMPUTERNAME) -join ' '))
Write-Host '   prova esplicita della condivisione con utente e password del negozio (come fa un secondo PC):'
& net use \\$env:COMPUTERNAME\C /delete /y 2>&1 | Out-Null
& net use \\$env:COMPUTERNAME\C /user:"$env:COMPUTERNAME\negozio" $pw 2>&1 | ForEach-Object { Write-Host ('     ' + $_) }
Write-Host ('     cartelle viste: ' + ((Get-ChildItem "\\$env:COMPUTERNAME\C\" -ErrorAction SilentlyContinue | Select-Object -First 5 | ForEach-Object { $_.Name }) -join ', '))
& net use \\$env:COMPUTERNAME\C /delete /y 2>&1 | Out-Null
& net use \\127.0.0.1\C /user:"$env:COMPUTERNAME\negozio" $pw 2>&1 | ForEach-Object { Write-Host ('     (con IP) ' + $_) }
Write-Host ('     cartelle viste con IP: ' + ((Get-ChildItem "\\127.0.0.1\C\" -ErrorAction SilentlyContinue | Select-Object -First 5 | ForEach-Object { $_.Name }) -join ', '))
& net use \\127.0.0.1\C /user:"$env:COMPUTERNAME\negozio" 'PasswordSbagliata1!' 2>&1 | Out-Null
& net use \\127.0.0.1\C /delete /y 2>&1 | Out-Null
& net use \\127.0.0.1\C /user:"$env:COMPUTERNAME\negozio" 'PasswordSbagliata1!' 2>&1 | ForEach-Object { Write-Host ('     (password sbagliata, deve fallire) ' + $_) }
& net use \\127.0.0.1\C /delete /y 2>&1 | Out-Null

$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'S'; $p['NUOVO_PRINCIPALE'] = 'PC-CHE-NON-ESISTE'
Lancia 24 'nuovo_secondario_sbagliato' $p
Controlla 'secondario che non vede il principale: 1) sistema le righe con NO' ((Uscita 'nuovo_secondario_sbagliato') -match '1\) sistema le righe con NO e rilancia l opzione 10')
& cmdkey /delete:PC-CHE-NON-ESISTE | Out-Null

$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_NOMEPC'] = 'CASSA-PROVA'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'
Lancia 24 'nuovo_principale_cambio_nome' $p
Controlla 'nome cambiato con SQL gia installato: 2) rilancia la 10 per il nome dentro SQL' ((Uscita 'nuovo_principale_cambio_nome') -match '1\) RIAVVIA il PC' -and (Uscita 'nuovo_principale_cambio_nome') -match '2\) rilancia l opzione 10 e rispondi S: mette il nome nuovo')
Write-Host ('   nome dopo il riavvio: ' + (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName').ComputerName)
Titolo 'DOPO IL RIAVVIO: risposte salvate, si dice solo S (nessuna altra domanda)'
Write-Host ('   risposte salvate: ' + (Test-Path 'C:\Manutenzione\nuovo_pc_risposte.txt'))
Lancia 24 'risposte_salvate' @{ NUOVO_RIUSA = 'S'; NUOVO_SALTA_SSMS = '1' }
& net use \\127.0.0.1\C /delete /y 2>&1 | Out-Null
& net use \\127.0.0.1\C /user:"$env:COMPUTERNAME\negozio" $pw 2>&1 | ForEach-Object { Write-Host ('     password ripresa dal file, la condivisione la accetta: ' + $_) }
& net use \\127.0.0.1\C /delete /y 2>&1 | Out-Null
Titolo 'IP FISSO sul principale'
# (Get-NetIPConfiguration a volte si rompe sui runner: scheda virtuale appena sparita)
$cfg = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Where-Object { (Get-NetAdapter -InterfaceIndex $_.InterfaceIndex -ErrorAction SilentlyContinue).Status -eq 'Up' } | Sort-Object RouteMetric)[0]
$ipOra = [string]@(Get-NetIPAddress -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4)[0].IPAddress
function StatoIp { $c = @(Get-NetIPAddress -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue)[0]; Write-Host ('   IP ' + $c.IPAddress + '/' + $c.PrefixLength + ', router ' + (@(Get-NetRoute -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue)[0].NextHop) + ', DNS ' + ((Get-DnsClientServerAddress -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4).ServerAddresses -join ' ') + ', DHCP ' + (Get-NetIPInterface -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4).Dhcp + ', Internet ' + [bool](Test-NetConnection www.google.com -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue)) }
StatoIp
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'; $p['NUOVO_IPFISSO'] = '10.255.255.10'
Lancia 24 'ip_sbagliato' $p
StatoIp
Titolo 'IP FISSO che non funziona dopo il cambio -> deve tornare da solo automatico, con Internet'
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'; $p['NUOVO_IPFISSO'] = $ipOra; $p['NUOVO_PROVA_ROLLBACK'] = '1'
Lancia 24 'ip_ritorno_automatico' $p
Start-Sleep 10
StatoIp
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'; $p['NUOVO_IPFISSO'] = $ipOra
Lancia 24 'ip_fisso' $p
StatoIp
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa; $p['NUOVO_SALTA_SSMS'] = '1'; $p['NUOVO_IPFISSO'] = $ipOra
Lancia 24 'ip_fisso_di_nuovo' $p
Write-Host ('   risposte cancellate (nessun riavvio serve, deve essere False): ' + (Test-Path 'C:\Manutenzione\nuovo_pc_risposte.txt'))
Titolo 'IP FISSO DA SOLO (impostazioni del negozio > 4): IP gia fisso, INVIO = lascia com e'
$env:NUOVO_IPFISSO = $ipOra; Lancia 26 'ip_da_solo_uguale' @{}; $env:NUOVO_IPFISSO = $null
StatoIp
Titolo 'IP FISSO DA SOLO: AUTO = rimette automatico'
Lancia 26 'ip_da_solo_auto' @{ NUOVO_IPFISSO = 'AUTO' }
Start-Sleep 5
StatoIp
Titolo 'rimetto IP automatico (fine test)'
Get-NetIPAddress -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4 | Remove-NetIPAddress -Confirm:$false
Get-NetRoute -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Remove-NetRoute -Confirm:$false
Set-NetIPInterface -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4 -Dhcp Enabled
Set-DnsClientServerAddress -InterfaceIndex $cfg.InterfaceIndex -ResetServerAddresses
& ipconfig /renew | Out-Null; Start-Sleep 10
StatoIp
Titolo 'SSMS 22 VERO: opzione 10 sul principale senza saltare SSMS (scarica e installa, 10-20 minuti)'
$p = $comune.Clone(); $p['NUOVO_RUOLO'] = 'P'; $p['NUOVO_SAPW'] = $sa
Lancia 24 'ssms_vero' $p
$ssms = @(Get-ChildItem 'C:\Program Files\Microsoft SQL Server Management Studio 22' -Recurse -Filter 'Ssms.exe' -ErrorAction SilentlyContinue)
Write-Host ('   Ssms.exe trovato: ' + $ssms.Count + ' ' + (($ssms | Select-Object -First 1).FullName))
Write-Host ('   cartella download tolta: ' + (-not (Test-Path 'C:\Manutenzione\download')))
Stop-Job $web; Remove-Job $web -Force
Titolo ('RISULTATO PC NUOVO: ' + $script:no + ' controlli NO')
if ($script:no -gt 0) { exit 1 }
exit 0
