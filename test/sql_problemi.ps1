# Problemi visti da SQL (casse che si bloccano a vicenda, tempo scaduto, errori), riepilogo della notte, ripristino
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path; $M = 'C:\Manutenzione'; $script:no = 0
$vuoto = Join-Path $env:TEMP 'vuoto.txt'; Set-Content $vuoto ''
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($nome, $ok, $extra) { if (-not $ok) { $script:no++ }; Write-Host ('   ' + $(if ($ok) { 'OK ' } else { '!!! NO ' }) + $nome + $(if ($extra) { ' - ' + $extra } else { '' })) }
function Bat($a) { $o = Join-Path $env:TEMP ('bat_' + $a + '.txt'); $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $root + '\manutenzione_negozi.bat" ' + $a + '"') -RedirectStandardOutput $o -RedirectStandardInput $vuoto -PassThru -NoNewWindow; if (-not $p.WaitForExit(900000)) { Write-Host '   !!! bat non finito'; $script:no++; Stop-Process -Id $p.Id -Force }; Get-Content $o | Where-Object { $_.Trim() } | ForEach-Object { $_ -replace [char]12, '' } }
if ((Get-Service 'MSSQL$SQLEXPRESS' -ErrorAction SilentlyContinue).Status -ne 'Running') { $env:SALTA_SSMS = '1'; & "$root\test\prepara.ps1" }
function Apri($app, $pc) { $cn = New-Object System.Data.SqlClient.SqlConnection ('Server=.\SQLEXPRESS;Database=NegozioTest;Integrated Security=True;Connect Timeout=30;Application Name=' + $app + ';Workstation ID=' + $pc); $cn.Open(); $cn }
function Uno($cn, $q, $t = 60) { $c = $cn.CreateCommand(); $c.CommandTimeout = $t; $c.CommandText = $q; $c.ExecuteScalar() }
function Fai($cn, $q, $t = 60) { $c = $cn.CreateCommand(); $c.CommandTimeout = $t; $c.CommandText = $q; [void]$c.ExecuteNonQuery() }
$adm = Apri 'test' 'TEST'

Titolo 'Impostazioni SQL (6): si accende la registrazione dei problemi'
Bat 6 | Write-Host
Controlla 'sessione accesa' ([int](Uno $adm "SELECT COUNT(*) FROM sys.dm_xe_sessions WHERE name = 'Negozio problemi cassa'") -eq 1)
Controlla 'parte da sola con SQL' ([int](Uno $adm "SELECT CAST(startup_state AS int) FROM sys.server_event_sessions WHERE name = 'Negozio problemi cassa'") -eq 1)
Controlla 'soglia dei blocchi 5 secondi' ([int](Uno $adm "SELECT CAST(value_in_use AS int) FROM sys.configurations WHERE name = 'blocked process threshold (s)'") -eq 5)
$x = @(Import-Clixml "$M\backup_originale\sql_config.xml"); Controlla 'valore originale salvato' ($x.Count -eq 1 -and $x[0].PSObject.Properties['Blocchi'] -and [int]$x[0].Blocchi -eq 0) ('Blocchi=' + $x[0].Blocchi)
Controlla 'SQL lo registra senza rallentare: opzioni avanzate rimesse come prima' ([int](Uno $adm "SELECT CAST(value AS int) FROM sys.configurations WHERE name = 'show advanced options'") -eq [int]$x[0].Avanzate)

Titolo 'Installa il registratore (27) sul PC con il database'
Bat 27 | Write-Host
Controlla 'attivita per leggere SQL' ([bool](Get-ScheduledTask -TaskName 'Problemi SQL cassa' -ErrorAction SilentlyContinue))

Titolo 'Registratore messo da solo (singoli passaggi > 8) su un PC fatto con una versione vecchia: lo accende lui, salvando prima il valore originale'
function Accesa { [int](Uno $adm "SELECT COUNT(*) FROM sys.dm_xe_sessions WHERE name = 'Negozio problemi cassa'") }
function ComePrima { Fai $adm 'IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = ''Negozio problemi cassa'') DROP EVENT SESSION [Negozio problemi cassa] ON SERVER'; Fai $adm "EXEC sp_configure 'show advanced options', 1; RECONFIGURE; EXEC sp_configure 'blocked process threshold (s)', 0; RECONFIGURE; EXEC sp_configure 'show advanced options', 0; RECONFIGURE;" }
$fc = "$M\backup_originale\sql_config.xml"
ComePrima; Move-Item $fc "$fc.via"; Start-ScheduledTask 'Problemi SQL cassa'; Start-Sleep 12
Controlla 'FAI TUTTO mai fatto (nessuna copia delle impostazioni): non tocca SQL' ((Accesa) -eq 0)
Move-Item "$fc.via" $fc -Force; $x = @(Import-Clixml $fc | Select-Object * -ExcludeProperty Blocchi); $x | Export-Clixml $fc
Controlla 'copia vecchia senza la soglia dei blocchi' (-not @(Import-Clixml $fc)[0].PSObject.Properties['Blocchi'])
Bat 27 | Write-Host
for ($i = 0; $i -lt 30 -and (Accesa) -eq 0; $i++) { Start-Sleep 1 }
Controlla 'sessione accesa dal registratore' ((Accesa) -eq 1) ('dopo ' + $i + ' s')
Start-Sleep 1; Controlla 'soglia dei blocchi 5 secondi' ([int](Uno $adm "SELECT CAST(value_in_use AS int) FROM sys.configurations WHERE name = 'blocked process threshold (s)'") -eq 5)
$x = @(Import-Clixml $fc); Controlla 'valore originale salvato prima di cambiarlo' ($x[0].PSObject.Properties['Blocchi'] -and [int]$x[0].Blocchi -eq 0) ('Blocchi=' + $x[0].Blocchi)

Titolo 'CASSA-1 lascia una transazione aperta, CASSA-2 aspetta'
$c1 = Apri 'TS Retail' 'CASSA-1'; $c2 = Apri 'TS Retail' 'CASSA-2'
Fai $c1 'BEGIN TRAN; UPDATE TOP (5000) dbo.Scontrini SET Importo = 1'
$cmd = $c2.CreateCommand(); $cmd.CommandText = 'SELECT SUM(Importo) FROM dbo.Scontrini'; $cmd.CommandTimeout = 120; $as = $cmd.BeginExecuteReader()
Start-Sleep 9
$t0 = Get-Date; Start-ScheduledTask -TaskName 'Problemi SQL cassa'
for ($i = 0; $i -lt 40 -and -not ((Test-Path "$M\blocchi\sql_adesso.txt") -and (Get-Item "$M\blocchi\sql_adesso.txt").LastWriteTime -gt $t0); $i++) { Start-Sleep -Milliseconds 500 }
$l = @(Get-Content "$M\blocchi\sql_adesso.txt" -Encoding UTF8 -ErrorAction SilentlyContinue); $l | ForEach-Object { Write-Host ('   | ' + $_) }; Write-Host ('   letto in ' + [math]::Round(((Get-Date) - $t0).TotalSeconds, 1) + ' s')
Controlla 'si vede chi aspetta chi' ([bool]($l -match 'CASSA-2 \(TS Retail\) aspetta da \d+ s CASSA-1 \(TS Retail\), che ha lasciato aperta una transazione'))
Controlla 'si vede la transazione aperta' ([bool]($l -match 'CASSA-1 \(TS Retail\): transazione lasciata aperta'))
Start-Sleep 5; Fai $c1 'COMMIT'; $rd = $cmd.EndExecuteReader($as); $rd.Close()

Titolo 'Tempo scaduto, errore, richiesta lenta, deadlock'
Fai $c1 'BEGIN TRAN; UPDATE TOP (5000) dbo.Scontrini SET Importo = 2'
try { Fai $c2 'UPDATE TOP (5000) dbo.Scontrini SET Importo = 3' 4 } catch { Write-Host '   tempo scaduto (voluto)' }
Fai $c1 'ROLLBACK'
foreach ($n in 1..3) { try { Fai $c2 'SELECT * FROM tabella_che_non_esiste' } catch { } }
Fai $c2 "WAITFOR DELAY '00:00:09'"
Fai $adm 'CREATE TABLE dbo.Dl (id int PRIMARY KEY, v int); INSERT dbo.Dl VALUES (1, 1), (2, 2)'
Fai $c1 'BEGIN TRAN; UPDATE dbo.Dl SET v = 1 WHERE id = 1'; Fai $c2 'BEGIN TRAN; UPDATE dbo.Dl SET v = 2 WHERE id = 2'
$cmd = $c1.CreateCommand(); $cmd.CommandText = 'UPDATE dbo.Dl SET v = 3 WHERE id = 2'; $as = $cmd.BeginExecuteNonQuery()
try { Fai $c2 'UPDATE dbo.Dl SET v = 4 WHERE id = 1' 30 } catch { }; try { [void]$cmd.EndExecuteNonQuery($as) } catch { }
foreach ($c in $c1, $c2) { try { Fai $c 'IF @@TRANCOUNT > 0 ROLLBACK' } catch { } }
Start-Sleep 8

Titolo 'Lettura diretta degli eventi (con le funzioni del file)'
$fb = Get-Content "$root\manutenzione_negozi.bat"; $i1 = [array]::IndexOf($fb, '#INIZIO_COMUNE'); $i2 = [array]::IndexOf($fb, '#FINE_COMUNE')
Set-Content "$env:TEMP\comune.ps1" $fb[($i1 + 1)..($i2 - 1)] -Encoding UTF8; $env:LOGDIR = $M; . "$env:TEMP\comune.ps1"; $ErrorActionPreference = 'Continue'
$dq = (Get-Date).AddHours(-2).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss')
foreach ($q in @("", " WHERE timestamp_utc >= '$dq'", " WHERE CAST(timestamp_utc AS datetimeoffset) >= '$dq+00:00'")) { try { Write-Host ('   righe' + $q + ': ' + (Uno $adm ("SELECT COUNT(*) FROM sys.fn_xe_file_target_read_file(N'negozio_problemi*.xel', NULL, NULL, NULL)" + $q))) } catch { Write-Host ('   ' + $q + ': ' + $_.Exception.Message) } }
$sw = [Diagnostics.Stopwatch]::StartNew(); $lp = LeggiProblemiSql $adm (Get-Date).AddHours(-2) (Get-Date); Write-Host ('   letti ' + $lp.Count + ' in ' + $sw.ElapsedMilliseconds + ' ms'); foreach ($p in $lp) { Write-Host ('   ' + (Get-Date $p.Quando -Format 'HH:mm:ss') + ' ' + $p.Tipo + ' ' + $p.Sec + ' ' + $p.Testo) }
Controlla 'eventi letti' ($lp.Count -ge 5)
Set-Service SQLBrowser -StartupType Automatic; Start-Service SQLBrowser; Start-Sleep 2
$cs = @(CercaSql '127.0.0.1'); $cs | ForEach-Object { Write-Host ('   SQL Browser: ' + $_.Pc + ' ' + $_.Istanza + ' porta ' + $_.Porta) }
Controlla 'il PC principale si riconosce da SQL Browser' (@($cs | Where-Object { $_.Istanza -eq 'SQLEXPRESS' }).Count -eq 1)
$ErrorActionPreference = 'Continue'

Titolo 'Riepilogo della notte: prima con un Google finto (script nuovo), poi con lo script vecchio'
$porta = 8099
$srv = [powershell]::Create().AddScript({ param($porta, $f) $h = New-Object System.Net.HttpListener; $h.Prefixes.Add("http://localhost:$porta/"); $h.Start(); while ($true) { $c = $h.GetContext(); $u = [uri]::UnescapeDataString($c.Request.Url.Query); Add-Content $f $u -Encoding UTF8; $r = $(if ($u -match 'tipo=problemi' -and (Test-Path "$f.vecchio")) { 'ERRORE: tipo sconosciuto' } elseif ($u -match 'tipo=aggiornamento') { 'NESSUNO' } else { 'OK' }); $b = [Text.Encoding]::UTF8.GetBytes($r); $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close() } }).AddArgument($porta).AddArgument("$env:TEMP\google_finto.txt")
[void]$srv.BeginInvoke(); Start-Sleep 2
Set-Content "$M\google.txt" "http://localhost:$porta/exec" -Encoding ASCII
Set-Content "$M\blocchi\senza_attesa.txt" "test"   # niente attesa a caso prima di mandare i problemi a Google
Bat 18 | Out-Null   # scrive controllo_giornaliero.ps1
$az = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File $M\controllo_giornaliero.ps1"
function Notte { Register-ScheduledTask -TaskName 'prova_notte' -Action $az -Principal (New-ScheduledTaskPrincipal -UserId SYSTEM -RunLevel Highest) -Force | Out-Null; Start-ScheduledTask 'prova_notte'; Start-Sleep 3; for ($i = 0; $i -lt 150 -and (Get-ScheduledTask 'prova_notte').State -eq 'Running'; $i++) { Start-Sleep 2 } }
Notte
$pr = @(Import-Csv "$M\blocchi\problemi.csv" -Delimiter ';' -Encoding UTF8); $pr | ForEach-Object { Write-Host ('   > ' + $_.Quando + ' | ' + $_.Tipo + ' | ' + $_.Sec + ' | ' + $_.Colpa + ' | ' + $_.Testo) }
Controlla 'blocco tra casse' (@($pr | Where-Object { $_.Tipo -eq 'BLOCCO TRA CASSE' -and $_.Testo -match 'CASSA-2.*ferma.*CASSA-1' }).Count -ge 1)
Controlla 'tempo scaduto' (@($pr | Where-Object { $_.Tipo -eq 'TEMPO SCADUTO' -and [int]$_.Sec -ge 3 }).Count -ge 1)
Controlla 'errori uguali in una riga sola' (@($pr | Where-Object { $_.Tipo -eq 'ERRORE SQL' -and $_.Testo -match 'errore 208.*3 volte' }).Count -eq 1)
Controlla 'richiesta lenta' (@($pr | Where-Object { $_.Tipo -eq 'RICHIESTA LENTA' -and $_.Testo -match 'WAITFOR' }).Count -eq 1)
Controlla 'deadlock' (@($pr | Where-Object { $_.Tipo -eq 'DEADLOCK' }).Count -eq 1)
Controlla 'le nostre letture non finiscono nell elenco' (@($pr | Where-Object { $_.Testo -match 'Manutenzione negozi' }).Count -eq 0)
$q = @(Get-Content "$env:TEMP\google_finto.txt" -Encoding UTF8 | Where-Object { $_ -match 'tipo=problemi' }); Write-Host ('   richieste a Google: ' + $q.Count + ', la piu lunga ' + ($q | Measure-Object Length -Maximum).Maximum + ' caratteri')
Controlla 'mandati a Google' ($q.Count -ge 1 -and $q[0] -match 'dati=\[\[')
$json = [regex]::Match($q[0], 'dati=(\[\[.*\]\])').Groups[1].Value; $ok = $false; try { $o = $json | ConvertFrom-Json; $ok = ($o[0].Count -eq 6 -or $o.Count -ge 6) } catch { }; Controlla 'dati leggibili' $ok
$log = Get-Content ("$M\log_" + $env:COMPUTERNAME + '.txt'); $log | Select-Object -Last 14 | ForEach-Object { Write-Host ('   log ' + $_) }
Controlla 'nel log: mandati a Google' ([bool]($log -match 'mandati a Google'))
# la notte dopo senza niente di nuovo
$n1 = $q.Count; Notte; $q = @(Get-Content "$env:TEMP\google_finto.txt" -Encoding UTF8 | Where-Object { $_ -match 'tipo=problemi' }); Controlla 'niente di nuovo: niente da mandare' ($q.Count -eq $n1)
$log = Get-Content ("$M\log_" + $env:COMPUTERNAME + '.txt'); Controlla 'nel log: nessun problema' ([bool]($log -match 'Problemi della cassa: nessuno'))
# script Google vecchio: non capisce, il PC prova con l email (qui non impostata) e non si rompe
Set-Content "$env:TEMP\google_finto.txt.vecchio" 'si'; try { Fai $c2 'SELECT * FROM altra_tabella' } catch { }; Start-Sleep 7; Notte
$log = Get-Content ("$M\log_" + $env:COMPUTERNAME + '.txt') | Select-Object -Last 8; $log | ForEach-Object { Write-Host ('   log ' + $_) }

Titolo 'Verifica (22) e ripristino (16): SQL torna come prima'
Bat 22 | Where-Object { $_ -match 'Problemi|Firewall|SQL|principale' } | Write-Host
Bat 16 | Select-Object -Last 30 | Write-Host
$adm.Close(); $adm = Apri 'test' 'TEST'
Controlla 'sessione tolta' ([int](Uno $adm "SELECT COUNT(*) FROM sys.server_event_sessions WHERE name = 'Negozio problemi cassa'") -eq 0)
Controlla 'soglia rimessa a 0' ([int](Uno $adm "SELECT CAST(value_in_use AS int) FROM sys.configurations WHERE name = 'blocked process threshold (s)'") -eq 0)
Controlla 'attivita tolta' (-not (Get-ScheduledTask -TaskName 'Problemi SQL cassa' -ErrorAction SilentlyContinue))
Controlla 'file degli eventi cancellati' (@(Get-ChildItem 'C:\Program Files\Microsoft SQL Server\*\MSSQL\Log\negozio_problemi*.xel' -ErrorAction SilentlyContinue).Count -eq 0)
Unregister-ScheduledTask 'prova_notte' -Confirm:$false
New-Item -ItemType Directory -Force risultati | Out-Null; Copy-Item "$M\blocchi" -Destination risultati -Recurse -Force
Write-Host ''; Write-Host ('RISULTATO: ' + $(if ($script:no) { [string]$script:no + ' controlli NON riusciti' } else { 'tutto OK' }))
[Environment]::Exit([math]::Min(1, $script:no))
