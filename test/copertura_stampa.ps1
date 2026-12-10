# Stampa nel log del job gli identificativi eseguiti (a intervalli) e, se richiesto, la mappa
param([switch]$mappa)
$ids = New-Object 'System.Collections.Generic.SortedSet[int]'
foreach ($f in Get-ChildItem 'C:\cov' -Filter '*.txt' -ErrorAction SilentlyContinue) {
    foreach ($t in ([IO.File]::ReadAllText($f.FullName) -split '\s+')) { $n = 0; if ([int]::TryParse($t, [ref]$n)) { [void]$ids.Add($n) } }
}
$r = New-Object System.Collections.Generic.List[string]; $a = $null; $b = $null
foreach ($n in $ids) { if ($null -ne $b -and $n -eq $b + 1) { $b = $n } else { if ($null -ne $a) { $r.Add($(if ($a -eq $b) { "$a" } else { "$a-$b" })) }; $a = $n; $b = $n } }
if ($null -ne $a) { $r.Add($(if ($a -eq $b) { "$a" } else { "$a-$b" })) }
$s = $r -join ','
for ($i = 0; $i -lt $s.Length; $i += 3000) { Write-Host ('COPERTURA_IDS:' + $s.Substring($i, [math]::Min(3000, $s.Length - $i))) }
Write-Host ('COPERTURA_TOTALE: ' + $ids.Count)
if ($mappa) { Import-Csv 'C:\cov\mappa.csv' | ForEach-Object { Write-Host ('MAPPA|' + $_.Id + '|' + $_.Blocco + '|' + $_.Riga + '|' + $_.Funzione + '|' + $_.Testo) } }
