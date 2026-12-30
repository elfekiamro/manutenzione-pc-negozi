$ErrorActionPreference = 'Continue'
function Sql($q, $db = 'master') {
    $cn = New-Object System.Data.SqlClient.SqlConnection ("Server=.\SQLEXPRESS;Database=$db;Integrated Security=True;Connect Timeout=30")
    $cn.Open(); $c = $cn.CreateCommand(); $c.CommandTimeout = 600; $c.CommandText = $q
    $r = $c.ExecuteScalar(); $cn.Close(); return $r
}
Write-Host '=== Sistema ==='
Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber | Format-List
Write-Host '=== Installo SQL Server Express ==='
$t0 = Get-Date
# certe macchine di prova hanno il disco con settori da 8 KB e SQL non parte: i suoi database li metto su un disco virtuale da 4 KB
$settore = 512; foreach ($x in @(& fsutil.exe fsinfo sectorinfo C:)) { if ([string]$x -match 'PhysicalBytesPerSectorFor\w+\s*:\s*(\d+)') { $settore = [math]::Max($settore, [int]$Matches[1]) } }
if ($env:SETTORE_PROVA) { $settore = [int]$env:SETTORE_PROVA }; Write-Host ('Settori del disco C: ' + $settore); $altro = @()
if ($settore -gt 4096) {
    $dp = Join-Path $env:TEMP 'disco_sql.txt'
    Set-Content $dp @('create vdisk file="C:\disco_sql.vhdx" maximum=40000 type=expandable', 'select vdisk file="C:\disco_sql.vhdx"', 'attach vdisk', 'create partition primary', 'format fs=ntfs quick label=SQL', 'assign letter=S') -Encoding ASCII
    & diskpart.exe /s $dp | Where-Object { $_.Trim() } | Write-Host; & fsutil.exe fsinfo sectorinfo S: | Select-Object -First 5 | Write-Host
    if (Test-Path 'S:\') { $altro = @('--install-arguments', '/INSTALLSQLDATADIR=S:\SQL /INSTANCEDIR=S:\SQL') }   # INSTANCEDIR: un database di sistema sta insieme ai programmi
}
foreach ($prova in 1..3) {
    choco install sql-server-express -y --no-progress --force @altro | Select-Object -Last 15
    Start-Service 'MSSQL$SQLEXPRESS' -ErrorAction SilentlyContinue
    if ($LASTEXITCODE) { Start-Sleep 20; foreach ($f in @(Get-ChildItem 'S:\SQL', 'C:\Program Files\Microsoft SQL Server' -Recurse -Filter ERRORLOG -ErrorAction SilentlyContinue)) { Write-Host ('--- ' + $f.FullName); Get-Content $f.FullName -ErrorAction SilentlyContinue | Where-Object { $_ -match 'rror|sector|cannot|unable' } | Select-Object -Last 15 | Write-Host } }
    if ((Get-Service 'MSSQL$SQLEXPRESS' -ErrorAction SilentlyContinue).Status -eq 'Running') { break }
    if ($prova -lt 3) { choco uninstall sql-server-express -y --no-progress | Select-Object -Last 3; Get-ChildItem 'C:\Program Files\Microsoft SQL Server\*\Setup Bootstrap\Log' -Recurse -Filter 'Summary*.txt' -ErrorAction SilentlyContinue | Select-Object -Last 1 | ForEach-Object { Get-Content $_.FullName -TotalCount 40 } }
    Write-Host ('Installazione SQL fallita (tentativo ' + $prova + '), riprovo tra 30 secondi')
    Start-Sleep 30
}
if ((Get-Service 'MSSQL$SQLEXPRESS' -ErrorAction SilentlyContinue).Status -ne 'Running') { Write-Host 'SQL Server Express non installato: test inutile, mi fermo'; exit 1 }
Write-Host ('Installazione SQL: ' + [int]((Get-Date) - $t0).TotalMinutes + ' min')
Get-Service *SQL* | Format-Table Name, Status, StartType -AutoSize
Write-Host ('Versione: ' + (Sql 'SELECT @@VERSION'))
Write-Host ('Utente attuale sysadmin: ' + (Sql "SELECT IS_SRVROLEMEMBER('sysadmin')"))

Write-Host '=== Database di prova (AUTO_CLOSE/AUTO_SHRINK ON, indici frammentati) ==='
Sql "CREATE DATABASE NegozioTest" | Out-Null
Sql "ALTER DATABASE NegozioTest SET AUTO_CLOSE ON; ALTER DATABASE NegozioTest SET AUTO_SHRINK ON;" | Out-Null
Sql "CREATE TABLE dbo.Scontrini (Id uniqueidentifier NOT NULL DEFAULT NEWID() PRIMARY KEY CLUSTERED, Data datetime2 DEFAULT SYSDATETIME(), Importo decimal(10,2), Note nvarchar(200)); CREATE INDEX IX_Importo ON dbo.Scontrini(Importo);" 'NegozioTest' | Out-Null
Sql "DECLARE @i int = 0; WHILE @i < 400 BEGIN INSERT INTO dbo.Scontrini (Importo, Note) SELECT TOP (100) ABS(CHECKSUM(NEWID())) % 10000 / 100.0, REPLICATE('x', 120) FROM sys.all_objects; SET @i += 1; END" 'NegozioTest' | Out-Null
Sql "CREATE DATABASE NegozioNormale" | Out-Null
Sql "ALTER DATABASE NegozioTest MODIFY FILE (NAME = N'NegozioTest', FILEGROWTH = 1MB); ALTER DATABASE NegozioTest MODIFY FILE (NAME = N'NegozioTest_log', FILEGROWTH = 10%); ALTER DATABASE NegozioTest SET PAGE_VERIFY TORN_PAGE_DETECTION;" | Out-Null
Write-Host ('Frammentazione PK: ' + (Sql "SELECT MAX(avg_fragmentation_in_percent) FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') WHERE page_count > 100" 'NegozioTest'))
Write-Host ('AUTO_CLOSE NegozioTest: ' + (Sql "SELECT is_auto_close_on FROM sys.databases WHERE name='NegozioTest'"))
Write-Host ('Lingua installazione SQL: ' + (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL16.SQLEXPRESS\Setup').Language)

Write-Host '=== Database con il log a pezzetti (tanti VLF): NegozioVlf in SIMPLE, NegozioVlfFull in FULL ==='
foreach ($x in @(@('NegozioVlf', 'SIMPLE'), @('NegozioVlfFull', 'FULL'))) {
    $d = $x[0]
    Sql ("CREATE DATABASE $d") | Out-Null
    Sql ("ALTER DATABASE $d SET RECOVERY " + $x[1] + "; ALTER DATABASE $d MODIFY FILE (NAME = N'" + $d + "_log', FILEGROWTH = 1MB)") | Out-Null
    Sql "CREATE TABLE dbo.Righe (Id int IDENTITY PRIMARY KEY, Testo char(900) NOT NULL); INSERT INTO dbo.Righe (Testo) SELECT TOP (110000) CAST(NEWID() AS char(36)) FROM sys.all_objects a CROSS JOIN sys.all_objects b" $d | Out-Null
    Write-Host ($d + ': VLF ' + (Sql 'SELECT COUNT(*) FROM sys.dm_db_log_info(DB_ID())' $d) + ', log MB ' + (Sql 'SELECT SUM(size) * 8 / 1024 FROM sys.database_files WHERE type = 1' $d) + ', ' + (Sql "SELECT recovery_model_desc FROM sys.databases WHERE name = DB_NAME()" $d))
}

Write-Host '=== Finto servizio AI di Windows 11 (WSAIFabricSvc, avvio automatico) ==='
& sc.exe create WSAIFabricSvc binPath= "$env:SystemRoot\System32\notepad.exe" start= auto DisplayName= "Finto WSAIFabricSvc"
Write-Host ('WSAIFabricSvc: ' + (Get-CimInstance Win32_Service -Filter "Name='WSAIFabricSvc'").StartMode)

Write-Host '=== Installo SSMS 22 (stesso link e comando del file) ==='
$t0 = Get-Date
$bs = Join-Path $env:TEMP 'vs_SSMS.exe'
try { Invoke-WebRequest -Uri 'https://aka.ms/ssms/22/release/vs_SSMS.exe' -OutFile $bs -UseBasicParsing -ErrorAction Stop; Write-Host ('Scaricato: ' + (Get-Item $bs).Length + ' byte, firma: ' + (Get-AuthenticodeSignature $bs).Status) } catch { Write-Host ('ERRORE download SSMS: ' + $_.Exception.Message) }
if ($env:SALTA_SSMS -eq '1') { Write-Host 'SSMS saltato (test breve)'; Remove-Item $bs -Force -ErrorAction SilentlyContinue }
if (Test-Path $bs) {
    $p = Start-Process -FilePath $bs -ArgumentList @('--quiet', '--wait', '--norestart') -WorkingDirectory $env:TEMP -Wait -PassThru
    Write-Host ('SSMS installazione: codice ' + $p.ExitCode + ' in ' + [int]((Get-Date) - $t0).TotalMinutes + ' min')
}
$vsw = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (Test-Path $vsw) { & $vsw -all -prerelease -products Microsoft.VisualStudio.Product.SSMS -format json | Out-String | Write-Host }

Write-Host '=== Finto TeamSystem / TS Retail ==='
New-Item -ItemType Directory -Force 'C:\TeamSystem\TSRetail\bin' | Out-Null
Copy-Item "$env:SystemRoot\System32\notepad.exe" 'C:\TeamSystem\TSRetail\bin\TSRetail.exe'
Copy-Item "$env:SystemRoot\System32\notepad.exe" 'C:\TeamSystem\TSRetail\TSRetailService.exe'
New-Item -ItemType Directory -Force "${env:ProgramFiles(x86)}\TeamSystem\Comunicazioni" | Out-Null
Copy-Item "$env:SystemRoot\System32\notepad.exe" "${env:ProgramFiles(x86)}\TeamSystem\Comunicazioni\TSComm.exe"

Write-Host '=== Finti OneDrive e Teams all avvio ==='
$np = "$env:SystemRoot\System32\notepad.exe"
New-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'OneDrive' -Value ('"' + $np + '" /background') -PropertyType String -Force | Out-Null
New-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'com.squirrel.Teams.Teams' -Value ('"' + $np + '" --processStart') -PropertyType String -Force | Out-Null
New-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'ProgrammaCassa' -Value $np -PropertyType String -Force | Out-Null
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' | Format-List | Out-String | Write-Host

# nei negozi era alle 01:00. Qui a 10 ore da adesso: dopo il ripristino torna attiva, e alle 01:00 aveva spento davvero il PC di prova a meta dei test (30/12/2026)
$oraSp = (Get-Date).AddHours(10).ToString('HH:00')
Write-Host ('=== Attivita shutdown come nei negozi (utente connesso, qui alle ' + $oraSp + ') ===')
schtasks /Create /TN shutdown /TR "shutdown /s /f /t 0" /SC DAILY /ST $oraSp /F
Get-ScheduledTask -TaskName shutdown | Select-Object TaskName, @{n='Utente';e={$_.Principal.UserId}}, @{n='Logon';e={$_.Principal.LogonType}} | Format-List

Write-Host '=== Firewall spento e Defender in tempo reale spento (come nei negozi) ==='
netsh advfirewall set allprofiles state off
Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction SilentlyContinue
Get-NetFirewallProfile | Format-Table Name, Enabled -AutoSize
$s = Get-MpComputerStatus -ErrorAction SilentlyContinue
if ($s) { Write-Host ('Defender attivo: ' + $s.AntivirusEnabled + '  tempo reale: ' + $s.RealTimeProtectionEnabled) } else { Write-Host 'Defender non disponibile' }
Write-Host ('Fuso orario: ' + (Get-TimeZone).Id)
powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e
Write-Host ('Piano energia (come nei negozi): ' + (powercfg /getactivescheme))
