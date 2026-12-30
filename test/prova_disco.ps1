$env:SALTA_SSMS = '1'; $env:SETTORE_PROVA = '8192'; .\test\prepara.ps1
$cn = New-Object System.Data.SqlClient.SqlConnection 'Server=.\SQLEXPRESS;Database=master;Integrated Security=True'; $cn.Open(); $c = $cn.CreateCommand(); $c.CommandText = 'SELECT physical_name FROM sys.master_files'; $r = $c.ExecuteReader(); while ($r.Read()) { Write-Host ('   ' + $r[0]) }
