# --- Problemi del programma dentro SQL: casse che si bloccano a vicenda, tempo scaduto, errori, richieste lente ---
# Li registra SQL stesso (sessione eventi "Negozio problemi cassa", file piccoli nella cartella Log di SQL, max 15 MB): niente programmi in piu accesi
$SESSIONE_SQL = 'Negozio problemi cassa'
function AccendiProblemiSql($cn) {
    if ([int](SqlValore $cn "SELECT CAST(SERVERPROPERTY('ProductMajorVersion') AS int)") -lt 12) { return 'SQL troppo vecchio' }
    $c = 0; try { $c = [int](SqlValore $cn "SELECT CAST(value AS int) FROM sys.configurations WHERE name = 'blocked process threshold (s)'") } catch { }
    if ($c -ne 5) {
        $av = [int](SqlValore $cn "SELECT CAST(value AS int) FROM sys.configurations WHERE name = 'show advanced options'")
        SqlEsegui $cn "EXEC sp_configure 'show advanced options', 1; RECONFIGURE; EXEC sp_configure 'blocked process threshold (s)', 5; RECONFIGURE;" 60
        if ($av -eq 0) { SqlEsegui $cn "EXEC sp_configure 'show advanced options', 0; RECONFIGURE;" 60 }
    }
    if ([int](SqlValore $cn ("SELECT COUNT(*) FROM sys.server_event_sessions WHERE name = N'" + $SESSIONE_SQL + "'")) -eq 0) {
        $az = 'ACTION(sqlserver.client_hostname, sqlserver.client_app_name, sqlserver.database_name, sqlserver.sql_text)'
        $noi = "[sqlserver].[is_system] = 0 AND [sqlserver].[client_app_name] <> N'Manutenzione negozi'"
        SqlEsegui $cn ("CREATE EVENT SESSION [" + $SESSIONE_SQL + "] ON SERVER " +
            "ADD EVENT sqlserver.blocked_process_report, ADD EVENT sqlserver.xml_deadlock_report, " +
            "ADD EVENT sqlserver.attention(" + $az + " WHERE ([duration] >= 3000000 AND " + $noi + ")), " +
            "ADD EVENT sqlserver.error_reported(" + $az + " WHERE ([severity] >= 13 AND " + $noi + ")), " +
            "ADD EVENT sqlserver.rpc_completed(" + $az + " WHERE ([duration] >= 8000000 AND " + $noi + ")), " +
            "ADD EVENT sqlserver.sql_batch_completed(" + $az + " WHERE ([duration] >= 8000000 AND " + $noi + ")) " +
            "ADD TARGET package0.event_file(SET filename = N'negozio_problemi.xel', max_file_size = (5), max_rollover_files = (3)) " +
            "WITH (MAX_MEMORY = 2048 KB, EVENT_RETENTION_MODE = ALLOW_SINGLE_EVENT_LOSS, MAX_DISPATCH_LATENCY = 5 SECONDS, STARTUP_STATE = ON)") 60
    }
    if ([int](SqlValore $cn ("SELECT COUNT(*) FROM sys.dm_xe_sessions WHERE name = N'" + $SESSIONE_SQL + "'")) -eq 0) { SqlEsegui $cn ('ALTER EVENT SESSION [' + $SESSIONE_SQL + '] ON SERVER STATE = START') 60 }
    'OK'
}
function Accorcia($t, $n) { $t = ([string]$t -replace '\s+', ' ').Trim(); if ($t.Length -gt $n) { $t.Substring(0, $n) + '...' } else { $t } }
# problemi registrati da SQL tra $da e $a: Quando, Tipo, Sec, Testo
function LeggiProblemiSql($cn, $da, $a) {
    $dove = ''
    if ([int](SqlValore $cn "SELECT CAST(SERVERPROPERTY('ProductMajorVersion') AS int)") -ge 14) { $dove = " WHERE timestamp_utc >= '" + $da.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss') + "'" }
    $out = New-Object System.Collections.Generic.List[object]
    $visti = @{}
    foreach ($r in (SqlRighe $cn ("SELECT CAST(event_data AS nvarchar(max)) FROM sys.fn_xe_file_target_read_file(N'negozio_problemi*.xel', NULL, NULL, NULL)" + $dove))) {
        try { $x = ([xml][string]$r[0]).event } catch { continue }
        $t = ([datetime]::Parse([string]$x.timestamp, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal)).ToLocalTime()
        if ($t -lt $da -or $t -gt $a) { continue }
        $d = @{}; foreach ($n in @($x.data)) { $d[[string]$n.name] = $n }
        $az = @{}; foreach ($n in @($x.action)) { $az[[string]$n.name] = [string]$n.value }
        $chi = ([string]$az['client_hostname']) + ' (' + (Accorcia $az['client_app_name'] 40) + ')'
        $sql = Accorcia $az['sql_text'] 160
        switch ([string]$x.name) {
            'blocked_process_report' {
                $b = $d['blocked_process'].value.'blocked-process-report'
                $f = $b.'blocked-process'.process; $c = $b.'blocking-process'.process
                $sec = [math]::Round([double]$f.waittime / 1000)
                # SQL lo ripete ogni 5 secondi finche dura: tengo solo l ultimo (il piu lungo)
                $k = [string]$f.id + '|' + [string]$f.lasttranstarted + '|' + [string]$c.spid
                $txt = [string]$f.hostname + ' (' + (Accorcia $f.clientapp 40) + ') ferma ' + $sec + ' s ad aspettare ' + [string]$c.hostname + ' (' + (Accorcia $c.clientapp 40) + ')' + $(if ([string]$c.status -eq 'sleeping') { ', che ha lasciato aperta una transazione' } else { '' }) + '. Ferma: ' + (Accorcia $f.inputbuf 120) + ' | Blocca: ' + (Accorcia $c.inputbuf 120)
                if ($visti.ContainsKey($k)) { $o = $visti[$k]; if ($sec -gt $o.Sec) { $o.Sec = $sec; $o.Testo = $txt } } else { $o = [pscustomobject]@{ Quando = $t.AddSeconds(-$sec); Tipo = 'BLOCCO TRA CASSE'; Sec = $sec; Testo = $txt }; $visti[$k] = $o; $out.Add($o) }
            }
            'xml_deadlock_report' {
                $p = @($d['xml_report'].value.deadlock.'process-list'.process | ForEach-Object { [string]$_.hostname + ' (' + (Accorcia $_.clientapp 40) + ')' }) | Select-Object -Unique
                $out.Add([pscustomobject]@{ Quando = $t; Tipo = 'DEADLOCK'; Sec = 0; Testo = ('SQL ha annullato una operazione per sbloccare: ' + ($p -join ' contro ')) })
            }
            'attention' { $out.Add([pscustomobject]@{ Quando = $t; Tipo = 'TEMPO SCADUTO'; Sec = [math]::Round([double]$d['duration'].value / 1000000); Testo = ($chi + ' ha smesso di aspettare la risposta: ' + $sql) }) }
            'error_reported' { $out.Add([pscustomobject]@{ Quando = $t; Tipo = 'ERRORE SQL'; Sec = 0; Testo = ($chi + ': errore ' + [string]$d['error_number'].value + ' - ' + (Accorcia $d['message'].value 200) + $(if ($sql) { ' | ' + $sql } else { '' })) }) }
            default { $out.Add([pscustomobject]@{ Quando = $t; Tipo = 'RICHIESTA LENTA'; Sec = [math]::Round([double]$d['duration'].value / 1000000); Testo = ($chi + ': ' + $sql) }) }
        }
    }
    return , (@($out | Sort-Object Quando))
}
