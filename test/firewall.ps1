# Firewall ACCESO e cassa che si collega a SQL da un ALTRO computer (un container Windows con rete sua, come una seconda cassa)
# Domanda vera: con le regole messe dal file, si puo tenere il firewall acceso senza che la cassa perda il database?
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$bat = Join-Path $root 'manutenzione_negozi.bat'
$script:falliti = 0
$pwc = 'Cassa2026Prova!x'
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:falliti++ } }
function Lancia($arg, $amb) {
    if ($amb) { foreach ($k in $amb.Keys) { [Environment]::SetEnvironmentVariable($k, [string]$amb[$k], 'Process') } }
    $out = Join-Path $env:TEMP ('fw_' + $arg + '.txt')
    & cmd.exe /c "`"$bat`" $arg" *> $out
    Get-Content $out | Where-Object { $_ -ne '' } | ForEach-Object { '   | ' + ($_ -replace [char]12, '') } | Write-Host
    if ($amb) { foreach ($k in $amb.Keys) { [Environment]::SetEnvironmentVariable($k, $null, 'Process') } }
}
function SqlLocale($q) {
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=.\SQLEXPRESS;Database=master;Integrated Security=True;Connect Timeout=60'
    $cn.Open(); $c = $cn.CreateCommand(); $c.CommandText = $q; $c.CommandTimeout = 120; $r = $c.ExecuteScalar(); $cn.Close(); $r
}
function RiavviaSql { Restart-Service 'MSSQL$SQLEXPRESS' -Force; Start-Sleep 5; Restart-Service SQLBrowser -Force -ErrorAction SilentlyContinue; Start-Sleep 3 }
function Chiave { 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\' + (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL').SQLEXPRESS + '\MSSQLServer' }
# dal container: collegamento SQL come fa la cassa (utente SQL) e porta 445 (cartella condivisa)
function DalCliente($server) {
    $cs = 'Server=' + $server + ';Database=master;User ID=cassa;Password=' + $pwc + ';Connect Timeout=10;Encrypt=False'
    $code = "try { `$c = New-Object System.Data.SqlClient.SqlConnection '" + $cs + "'; `$c.Open(); 'OK SQL ' + `$c.ServerVersion; `$c.Close() } catch { 'ERRORE ' + (`$_.Exception.Message -split [char]10)[0] }"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code))
    ((& docker exec cliente powershell -NoProfile -EncodedCommand $enc) -join ' ').Trim()
}
function Porta445 {
    $code = "`$t = New-Object Net.Sockets.TcpClient; try { `$a = `$t.BeginConnect('" + $hostIp + "', 445, `$null, `$null); if (`$a.AsyncWaitHandle.WaitOne(4000) -and `$t.Connected) { 'APERTA' } else { 'CHIUSA' } } catch { 'CHIUSA' }"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code))
    ((& docker exec cliente powershell -NoProfile -EncodedCommand $enc) -join ' ').Trim()
}
function Prove($titolo) {
    Write-Host ('   --- ' + $titolo + ' --- firewall: ' + ((Get-NetFirewallProfile | ForEach-Object { $_.Name + '=' + $_.Enabled }) -join ' '))
    $porta = [string](Get-ItemProperty ((Chiave) + '\SuperSocketNetLib\Tcp\IPAll')).TcpPort
    $din = [string](Get-ItemProperty ((Chiave) + '\SuperSocketNetLib\Tcp\IPAll')).TcpDynamicPorts
    $vera = [string](SqlLocale "SELECT TOP 1 local_tcp_port FROM sys.dm_exec_connections WHERE local_tcp_port IS NOT NULL")
    Write-Host ('   porta fissa: "' + $porta + '"  dinamica: "' + $din + '"')
    $r = [pscustomobject]@{
        Nome = DalCliente ($hostIp + '\SQLEXPRESS')
        Porta = $(if ($porta) { DalCliente ($hostIp + ',' + $porta) } elseif ($din) { DalCliente ($hostIp + ',' + $din) } else { 'nessuna porta' })
        Smb = Porta445
    }
    Write-Host ('   cassa -> ' + $hostIp + '\SQLEXPRESS : ' + $r.Nome)
    Write-Host ('   cassa -> porta SQL           : ' + $r.Porta)
    Write-Host ('   cassa -> 445 (cartella C)    : ' + $r.Smb)
    $r
}

Titolo 'PREPARO: SQL come in negozio (TCP acceso, porta dinamica, SQL Browser, utente SQL per la cassa)'
SqlLocale "EXEC xp_instance_regwrite N'HKEY_LOCAL_MACHINE', N'Software\Microsoft\MSSQLServer\MSSQLServer', N'LoginMode', REG_DWORD, 2" | Out-Null
SqlLocale "IF SUSER_ID('cassa') IS NULL CREATE LOGIN cassa WITH PASSWORD = '$pwc', CHECK_POLICY = OFF; ALTER SERVER ROLE sysadmin ADD MEMBER cassa" | Out-Null
$kt = (Chiave) + '\SuperSocketNetLib\Tcp'
Set-ItemProperty $kt -Name Enabled -Value 1
Set-ItemProperty ($kt + '\IPAll') -Name TcpPort -Value ''
Set-ItemProperty ($kt + '\IPAll') -Name TcpDynamicPorts -Value '0'
Set-Service SQLBrowser -StartupType Automatic
RiavviaSql
Get-NetFirewallRule -DisplayName 'Negozio - *' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
# regole che SQL/Windows potrebbero aver messo da soli per SQL: le mostro, cosi si vede che la prova e pulita
Get-NetFirewallRule -Direction Inbound -Enabled True -Action Allow | Where-Object { $_.DisplayName -match 'SQL|1433|1434' } | ForEach-Object { Write-Host ('   regola gia presente: ' + $_.DisplayName) }

Titolo 'CONTAINER (seconda cassa)'
# su qualche macchina di GitHub Docker non e partito: lo avvio io e aspetto che risponda
for ($i = 0; $i -lt 18; $i++) {
    docker version --format '{{.Server.Os}} {{.Server.Version}}' 2>$null
    $docker = ($LASTEXITCODE -eq 0)
    if ($docker) { break }
    if ($i -eq 0) { Get-Service docker -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ('   Docker non risponde: servizio ' + $_.Status + ' (' + $_.StartType + '), lo avvio') } }
    Start-Service docker -ErrorAction SilentlyContinue
    Start-Sleep 10
}
if (-not $docker) { Write-Host '   Docker non parte su questa macchina di GitHub: senza la seconda cassa il test non dice niente, mi fermo'; exit 1 }
$img = 'mcr.microsoft.com/windows/servercore:ltsc2022'
$t0 = Get-Date
docker pull $img | Select-Object -Last 2
Write-Host ('   scaricato in ' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min')
docker run -d --name cliente $img ping -t localhost | Out-Null
Start-Sleep 5
$hostIp = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -like 'vEthernet*' } | Select-Object -First 1).IPAddress
Write-Host ('   IP del PC principale visto dalla cassa: ' + $hostIp)

Titolo '1) Firewall SPENTO (come adesso nei negozi): deve funzionare'
netsh advfirewall set allprofiles state off | Out-Null
$a = Prove 'firewall spento'
Controlla 'firewall spento: la cassa entra in SQL col nome' ($a.Nome -like 'OK*')
Controlla 'firewall spento: la cassa entra in SQL con la porta' ($a.Porta -like 'OK*')

Titolo '2) Firewall ACCESO senza regole: deve essere BLOCCATO (prova che il test e vero)'
netsh advfirewall set allprofiles state on | Out-Null
$b = Prove 'firewall acceso, senza regole'
Controlla 'senza regole la cassa NON entra (il firewall blocca davvero il container)' ($b.Nome -notlike 'OK*' -and $b.Porta -notlike 'OK*')

Titolo '3) Opzione 5 (antivirus + firewall) del file, poi firewall acceso'
Lancia 5
$c = Prove 'dopo opzione 5'
Controlla 'firewall acceso dopo opzione 5' (@(Get-NetFirewallProfile | Where-Object { -not $_.Enabled }).Count -eq 0)
Controlla 'dopo opzione 5 la cassa entra col nome (SQL Browser + porta dinamica)' ($c.Nome -like 'OK*')
Controlla 'dopo opzione 5 la cassa entra con la porta' ($c.Porta -like 'OK*')
Controlla 'dopo opzione 5 la cartella condivisa (445) e raggiungibile' ($c.Smb -eq 'APERTA')

Titolo '4) Porta fissa diversa da 1433 (1500) con le regole dell opzione 5'
Set-ItemProperty ($kt + '\IPAll') -Name TcpPort -Value '1500'
Set-ItemProperty ($kt + '\IPAll') -Name TcpDynamicPorts -Value ''
RiavviaSql
$d = Prove 'porta 1500'
Controlla 'porta 1500: la cassa entra col nome' ($d.Nome -like 'OK*')
Controlla 'porta 1500: la cassa entra con la porta' ($d.Porta -like 'OK*')

Titolo '5) Passaggio a SQL 2025 (opzione 2): SQL cambia cartella, il file deve aggiornare il firewall da solo'
Set-ItemProperty ($kt + '\IPAll') -Name TcpPort -Value ''
Set-ItemProperty ($kt + '\IPAll') -Name TcpDynamicPorts -Value '0'
RiavviaSql
$prima = (Get-CimInstance Win32_Service -Filter "Name='MSSQL`$SQLEXPRESS'").PathName
Lancia 2
$dopo = (Get-CimInstance Win32_Service -Filter "Name='MSSQL`$SQLEXPRESS'").PathName
Write-Host ('   SQL prima: ' + $prima); Write-Host ('   SQL dopo:  ' + $dopo)
$kt = (Chiave) + '\SuperSocketNetLib\Tcp'
Write-Host ('   regole SQL: ' + ((Get-NetFirewallRule -DisplayName 'Negozio - SQL*' | ForEach-Object { $_.DisplayName + ' -> ' + ($_ | Get-NetFirewallApplicationFilter).Program }) -join ' | '))
$e = Prove 'dopo SQL 2025'
Controlla 'SQL e cambiato di cartella' ($prima -ne $dopo)
Controlla 'dopo SQL 2025 la cassa entra col nome' ($e.Nome -like 'OK*')
Controlla 'dopo SQL 2025 la cassa entra con la porta' ($e.Porta -like 'OK*')

Titolo '6) Opzione 10 (PC nuovo principale) con modello porta 1500, senza regole Negozio prima'
Get-NetFirewallRule -DisplayName 'Negozio - *' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
netsh advfirewall set allprofiles state on | Out-Null
New-Item -ItemType Directory -Force 'C:\Manutenzione' | Out-Null
Remove-Item 'C:\Manutenzione\google.txt' -Force -ErrorAction SilentlyContinue
'{"Istanza":"SQLEXPRESS","Versione":"2025","Lingua":"it-IT","Collation":"Latin1_General_CI_AS","Misto":true,"Porta":"1500","Negozio":"Sanctis","PC":"CHINAMI","Data":"10/12/2026 10:00"}' | Set-Content 'C:\Manutenzione\profilo_sql.txt'
Lancia 24 @{ NUOVO_RUOLO = 'P'; NUOVO_NEGOZIO = 'Tartini'; NUOVO_NOMEPC = $env:COMPUTERNAME; NUOVO_UTENTE = 'negozio'; NUOVO_PASSWORD = 'Cassa#Rete2026x'; NUOVO_IPFISSO = 'NO'; NUOVO_SAPW = 'Sa.Prova.2026!x'; NUOVO_SALTA_SSMS = '1'; NUOVO_SALTA_NET35 = '1' }
Write-Host ('   regole: ' + ((Get-NetFirewallRule -DisplayName 'Negozio - *' | ForEach-Object { $_.DisplayName }) -join ', '))
$f = Prove 'dopo opzione 10'
Controlla 'opzione 10: firewall acceso' (@(Get-NetFirewallProfile | Where-Object { -not $_.Enabled }).Count -eq 0)
Controlla 'opzione 10: la cassa entra col nome' ($f.Nome -like 'OK*')
Controlla 'opzione 10: la cassa entra con la porta 1500 del modello' ($f.Porta -like 'OK*')
Controlla 'opzione 10: la cartella condivisa (445) e raggiungibile' ($f.Smb -eq 'APERTA')

Titolo '7) Dopo l opzione 10, FAI TUTTO (opzione 5 di nuovo): le regole si rifanno e la cassa entra ancora'
Lancia 5
$g = Prove 'opzione 10 + opzione 5'
Controlla 'dopo opzione 10 + 5 la cassa entra col nome' ($g.Nome -like 'OK*')
Controlla 'dopo opzione 10 + 5 la cassa entra con la porta 1500' ($g.Porta -like 'OK*')

docker rm -f cliente | Out-Null
Titolo ('RISULTATO FIREWALL: ' + $script:falliti + ' controlli NO')
if ($script:falliti -gt 0) { exit 1 }
exit 0
