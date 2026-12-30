# Esperimento: quando un programma va in errore, Windows scrive il modulo colpevole (evento 1000) anche con la segnalazione errori spenta?
$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force risultati | Out-Null; New-Item -ItemType Directory -Force C:\prova | Out-Null
$src = @'
using System; using System.Runtime.InteropServices;
class P { [DllImport("kernel32.dll")] static extern void RaiseException(uint c, uint f, uint n, IntPtr a); [DllImport("kernel32.dll")] static extern IntPtr SetUnhandledExceptionFilter(IntPtr p);
 [DllImport("msvcrt.dll", EntryPoint = "memset")] static extern IntPtr Riempi(IntPtr d, int v, UIntPtr n);
 static void Main(string[] a) { if (a[0] == "net") throw new InvalidOperationException("prova .NET"); if (a[0] == "nativo") { var t = new System.Threading.Thread(() => Riempi(new IntPtr(16), 1, new UIntPtr(64))); t.Start(); t.Join(); } } }
'@
Set-Content C:\prova\p.cs $src
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe' /nologo /out:C:\prova\Rotto.exe C:\prova\p.cs
# programma davvero nativo: legge un indirizzo sbagliato
Set-Content C:\prova\n.c '#include <windows.h>
int main() { Sleep(300); volatile int *p = (int*)16; *p = 5; return 0; }'
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
cmd /c "`"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul && cl /nologo /Fe:C:\prova\RottoNativo.exe /Fo:C:\prova\n.obj C:\prova\n.c user32.lib" | Write-Host
$pol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'
function Prova($nome) {
    Write-Host ''; Write-Host "=== $nome === servizio: $((Get-Service WerSvc).StartType) $((Get-Service WerSvc).Status), criterio Disabled: $((Get-ItemProperty $pol -ErrorAction SilentlyContinue).Disabled)"
    foreach ($x in @('C:\prova\Rotto.exe', 'net'), @('C:\prova\Rotto.exe', 'nativo'), @('C:\prova\RottoNativo.exe', 'x')) {
        $t = Get-Date; $p = Start-Process $x[0] -ArgumentList $x[1] -PassThru -WindowStyle Hidden; $null = $p.Handle; $fin = $p.WaitForExit(60000); $ms = [int]((Get-Date) - $t).TotalMilliseconds
        Start-Sleep 4
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $t.AddSeconds(-1) } -ErrorAction SilentlyContinue | Where-Object { $_.Id -in 1000, 1001, 1002, 1026 })
        Write-Host ('  ' + (Split-Path $x[0] -Leaf) + ' ' + $x[1] + ': uscito ' + $fin + ' in ' + $ms + ' ms, codice ' + ('0x{0:X8}' -f $p.ExitCode) + ', eventi: ' + (@($ev | ForEach-Object { $_.ProviderName + ' ' + $_.Id }) -join ', '))
        foreach ($e in $ev | Where-Object { $_.Id -eq 1000 }) { Write-Host ('      ' + (([string]$e.Message -replace '\s+', ' '))) }
    }
}
Prova 'come Windows appena installato'
Stop-Service WerSvc -Force; Set-Service WerSvc -StartupType Disabled
Prova 'servizio disattivato'
New-Item $pol -Force | Out-Null; Set-ItemProperty $pol -Name Disabled -Value 1 -Type DWord
Prova 'servizio disattivato e criterio (come FAI TUTTO)'
Set-Service WerSvc -StartupType Manual
Prova 'servizio manuale, criterio Disabled'
Remove-ItemProperty $pol -Name Disabled; Set-ItemProperty $pol -Name DontSendAdditionalData -Value 1 -Type DWord; Set-ItemProperty $pol -Name LoggingDisabled -Value 0 -Type DWord; New-Item 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' -Force -ErrorAction SilentlyContinue | Out-Null; Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' -Name DontShowUI -Value 1 -Type DWord
Prova 'servizio manuale, niente finestre'
'fatto' | Set-Content risultati\fatto.txt
exit 0
