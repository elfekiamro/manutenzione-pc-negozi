# Aggiornamenti SQL veri: opzione automatica 17 (aggiornamento cumulativo da Microsoft Update) e 2 (passaggio a SQL Server 2025 + SSMS)
# I database devono restare tutti, accesi, con gli stessi dati
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$bat = Join-Path $root 'manutenzione_negozi.bat'
$script:falliti = 0
function Titolo($t) { Write-Host ''; Write-Host ('#################### ' + $t + ' ####################') }
function Controlla($cosa, $ok) { if ($ok) { Write-Host ('   [OK] ' + $cosa) } else { Write-Host ('   [NO] ' + $cosa); $script:falliti++ } }
function Sql($q) {
    try {
        $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=.\SQLEXPRESS;Database=master;Integrated Security=True;Connect Timeout=60'
        $cn.Open(); $c = $cn.CreateCommand(); $c.CommandTimeout = 300; $c.CommandText = $q
        $rd = $c.ExecuteReader(); $o = @(); while ($rd.Read()) { $v = @(); for ($i = 0; $i -lt $rd.FieldCount; $i++) { $v += [string]$rd.GetValue($i) }; $o += ($v -join ' | ') }; $rd.Close(); $cn.Close(); $o
    } catch { 'ERRORE SQL: ' + $_.Exception.Message }
}
function Foto {
    $db = @(Sql "SELECT name + ' ' + state_desc COLLATE DATABASE_DEFAULT FROM sys.databases WHERE database_id > 4 ORDER BY name")
    $righe = @()
    foreach ($d in @(Sql "SELECT name FROM sys.databases WHERE database_id > 4 AND state = 0 ORDER BY name")) { $righe += ($d + '=' + (Sql ("SELECT ISNULL(SUM(p.rows), 0) FROM [" + $d + "].sys.partitions p JOIN [" + $d + "].sys.tables t ON t.object_id = p.object_id WHERE p.index_id IN (0,1)"))) }
    [pscustomobject]@{ Versione = [string](Sql "SELECT CAST(SERVERPROPERTY('ProductVersion') AS varchar(30)) + ' ' + CAST(SERVERPROPERTY('ProductLevel') AS varchar(10)) + ' ' + ISNULL(CAST(SERVERPROPERTY('ProductUpdateLevel') AS varchar(10)), '')"); Db = ($db -join ', '); Righe = ($righe -join ', ') }
}
function Lancia($arg, $min) {
    $out = Join-Path $env:TEMP ('sqlagg_' + $arg + '.txt'); $inp = Join-Path $env:TEMP 'vuoto.txt'; Set-Content $inp ''
    $t0 = Get-Date
    $p = Start-Process cmd.exe -ArgumentList '/c', ('""' + $bat + '" ' + $arg + '"') -RedirectStandardInput $inp -RedirectStandardOutput $out -NoNewWindow -PassThru
    $fin = $false
    for ($m = 1; $m -le $min; $m++) {
        if ($p.WaitForExit(60000)) { $fin = $true; break }
        if ($m % 5 -eq 0) {
            Write-Host ('   ... ' + $m + ' minuti, ancora in corso')
            Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'setup|sql|vs_|msiexec|powershell|cmd|ssms|installer|wusa|trustedinstaller' } | ForEach-Object { '      proc ' + $_.ProcessId + ' padre ' + $_.ParentProcessId + ' ' + $_.Name + ' ' + ([string]$_.CommandLine).Substring(0, [math]::Min(160, ([string]$_.CommandLine).Length)) } | Write-Host
            Get-ChildItem 'C:\Manutenzione\download' -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object { '      file ' + $_.FullName + ' ' + [math]::Round($_.Length / 1MB, 1) + ' MB ' + $_.LastWriteTime.ToString('HH:mm:ss') } | Write-Host
            $lg = Get-ChildItem 'C:\Program Files\Microsoft SQL Server\*\Setup Bootstrap\Log' -Recurse -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
            if ($lg) { Write-Host ('      log ' + $lg.FullName + ' ' + $lg.LastWriteTime.ToString('HH:mm:ss')); Get-Content $lg.FullName -Tail 4 -ErrorAction SilentlyContinue | ForEach-Object { '        ' + $_ } | Write-Host }
            Get-Content $out -Tail 3 -ErrorAction SilentlyContinue | ForEach-Object { '      out ' + $_ } | Write-Host
        }
    }
    if (-not $fin) { Write-Host ('   !!! BLOCCATO dopo ' + $min + ' minuti'); Stop-Process -Id $p.Id -Force }
    Get-Content $out | Where-Object { $_ -ne '' } | ForEach-Object { '   | ' + ($_ -replace [char]12, '') } | Write-Host
    Write-Host ('   (' + [math]::Round(((Get-Date) - $t0).TotalMinutes, 1) + ' min)')
    [pscustomobject]@{ Finito = $fin; Testo = ((Get-Content $out) -join "`n") }
}
$prima = Foto
$muPrima = [bool](@((New-Object -ComObject Microsoft.Update.ServiceManager).Services) | Where-Object { $_.ServiceID -eq '7971f918-a847-4430-9279-4a52d1efe18d' })
Write-Host ('   Microsoft Update acceso prima: ' + $muPrima)
Titolo ('PRIMA: SQL ' + $prima.Versione)
Write-Host ('   database: ' + $prima.Db); Write-Host ('   righe: ' + $prima.Righe)

Titolo 'OPZIONE 2: passaggio a SQL Server 2025 Express e SSMS 22 (con backup prima)'
$r = Lancia 2 150
$dopo2 = Foto
Write-Host ('   SQL dopo: ' + $dopo2.Versione)
Write-Host ('   database: ' + $dopo2.Db); Write-Host ('   righe: ' + $dopo2.Righe)
Controlla 'opzione 2 finisce' $r.Finito
Controlla 'SQL adesso e 2025 (versione 17)' ($dopo2.Versione -match '^17\.')
Controlla 'database tutti accesi e uguali dopo il passaggio' ($dopo2.Db -eq $prima.Db -and $dopo2.Righe -eq $prima.Righe)
Controlla 'backup fatto prima' (@(Get-ChildItem 'C:\Program Files\Microsoft SQL Server', 'S:\SQL' -Recurse -Filter '*prima_di_SQL2025*' -ErrorAction SilentlyContinue).Count -gt 0)
Controlla 'parte SSMS senza errori' (-not ($r.Testo -match 'ERRORE SSMS'))
Controlla 'cartella dei download tolta' (-not (Test-Path 'C:\Manutenzione\download'))

Titolo 'OPZIONE 17 (dopo il passaggio a 2025): aggiornamento cumulativo di SQL da Microsoft Update (con backup prima)'
$r = Lancia 17 90
$dopo17 = Foto
Write-Host ('   SQL dopo: ' + $dopo17.Versione)
Controlla 'opzione 17 finisce' $r.Finito
Controlla 'nessun ERRORE scritto' (-not ($r.Testo -match 'ERRORE:'))
Controlla 'database tutti accesi e uguali dopo la 17' ($dopo17.Db -eq $dopo2.Db -and $dopo17.Righe -eq $dopo2.Righe)
Controlla 'Microsoft Update rimesso com era' ([bool](@((New-Object -ComObject Microsoft.Update.ServiceManager).Services) | Where-Object { $_.ServiceID -eq '7971f918-a847-4430-9279-4a52d1efe18d' }) -eq $muPrima)

Titolo 'DOPO IL PASSAGGIO: manutenzione SQL e verifica'
$r = Lancia 22 20
Controlla 'verifica: SQL 2025 acceso e raggiungibile (i permessi di SYSTEM li ha tolti il ripristino fatto prima)' (($r.Testo -match 'SQL SQLEXPRESS') -and -not ($r.Testo -match 'servizio SQL fermo|non riesco a collegarmi'))

Titolo ('RISULTATO SQL: ' + $script:falliti + ' controlli NO')
if ($script:falliti -gt 0) { exit 1 }
exit 0
