# Copertura: prepara una copia del .bat che scrive in C:\cov ogni istruzione PowerShell e ogni etichetta batch che viene eseguita.
# Non cambia il numero di righe dei blocchi PowerShell e non cambia quello che fa il file.
param([string]$bat = 'manutenzione_negozi.bat', [string]$mappa = 'C:\cov\mappa.csv')
$ErrorActionPreference = 'Stop'
$L = [System.Management.Automation.Language.Ast]
$righe = [IO.File]::ReadAllLines((Resolve-Path $bat))
$out = New-Object System.Collections.Generic.List[string]
$voci = New-Object System.Collections.Generic.List[object]
$init = "if(-not `$global:__cvS){`$global:__cvS=New-Object 'System.Collections.Generic.HashSet[int]';[void][IO.Directory]::CreateDirectory('C:\cov');`$global:__cvF='C:\cov\h_'+`$PID+'_'+[guid]::NewGuid().ToString('N')+'.txt'};"
$id = 0
$i = 0
while ($i -lt $righe.Count) {
    $r = $righe[$i]
    if ($r -match '^#INIZIO_(\w+)$') {
        $nome = $Matches[1]
        $out.Add($r)
        $s = $i + 1; $e = [array]::IndexOf($righe, '#FINE_' + $nome, $s)
        $testo = ($righe[$s..($e - 1)]) -join "`n"
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseInput($testo, [ref]$tok, [ref]$err)
        if (@($err).Count) { throw ('blocco ' + $nome + ' non valido: ' + $err[0].Message) }
        $st = @($ast.FindAll({ param($a)
                    $a -is [System.Management.Automation.Language.StatementAst] -and
                    -not ($a -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and
                    ($a.Parent -is [System.Management.Automation.Language.StatementBlockAst] -or $a.Parent -is [System.Management.Automation.Language.NamedBlockAst]) }, $true))
        $ins = @()
        foreach ($x in $st) {
            $id++
            $f = $x.Parent; $fn = ''
            while ($f) { if ($f -is [System.Management.Automation.Language.FunctionDefinitionAst]) { $fn = $f.Name; break }; $f = $f.Parent }
            $txt = ($x.Extent.Text -split "`n")[0].Trim(); if ($txt.Length -gt 110) { $txt = $txt.Substring(0, 110) }
            $voci.Add([pscustomobject]@{ Id = $id; Blocco = $nome; Riga = $s + $x.Extent.StartLineNumber; Funzione = $fn; Testo = $txt })
            $ins += [pscustomobject]@{ Pos = $x.Extent.StartOffset; Testo = "if(`$global:__cvS -and `$global:__cvS.Add($id)){try{[IO.File]::AppendAllText(`$global:__cvF,'$id ')}catch{}};" }
        }
        $sb = New-Object System.Text.StringBuilder; [void]$sb.Append($testo)
        foreach ($p in @($ins | Sort-Object Pos -Descending)) { [void]$sb.Insert([int]$p.Pos, [string]$p.Testo) }
        $nuovo = $init + $sb.ToString()
        $nr = $nuovo -split "`n"
        if ($nr.Count -ne ($e - $s)) { throw ('righe cambiate nel blocco ' + $nome) }
        $tok = $null; $err = $null
        [void][System.Management.Automation.Language.Parser]::ParseInput($nuovo, [ref]$tok, [ref]$err)
        if (@($err).Count) { throw ('blocco ' + $nome + ' rotto dalla copertura: ' + $err[0].Message + ' riga ' + $err[0].Extent.StartLineNumber) }
        foreach ($x in $nr) { $out.Add($x) }
        $out.Add($righe[$e])
        $i = $e + 1
        continue
    }
    $out.Add($r)
    if ($r -match '^:([A-Za-z_0-9]+)\s*$') {
        $id++
        $voci.Add([pscustomobject]@{ Id = $id; Blocco = 'BATCH'; Riga = $i + 1; Funzione = $Matches[1]; Testo = $r })
        $out.Add('(echo ' + $id + ' )>>C:\cov\bat.txt 2>nul')
    }
    $i++
}
[IO.File]::WriteAllLines((Join-Path (Get-Location) $bat), $out, (New-Object System.Text.ASCIIEncoding))
New-Item -ItemType Directory -Force 'C:\cov' | Out-Null
$voci | Export-Csv -Path $mappa -NoTypeInformation -Encoding UTF8
& icacls 'C:\cov' /grant '*S-1-1-0:(OI)(CI)F' | Out-Null
Write-Host ('Copertura: ' + $id + ' punti controllati (' + @($voci | Where-Object Blocco -eq 'BATCH').Count + ' etichette batch), file ' + [math]::Round((Get-Item $bat).Length / 1MB, 1) + ' MB')
