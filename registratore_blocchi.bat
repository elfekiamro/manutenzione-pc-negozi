@echo off
setlocal EnableExtensions
:: REGISTRATORE BLOCCHI CASSA - 29/12/2026-2
:: Quando TS Retail (o un altro programma) "Non risponde", registra per l assistenza cosa e successo:
:: clic e tasti di prima, collegamenti (POS, SQL, stampante), foto dello schermo, dump del programma.
:: Non chiude e non cambia niente (accende solo il registro dei pacchetti bloccati dal firewall).
title Registratore blocchi cassa
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
set "SELF=%~f0"
set "REGDIR=C:\Manutenzione\blocchi"
set "REGPS=%REGDIR%\registratore.ps1"
if not exist "%REGDIR%" mkdir "%REGDIR%"
powershell -NoProfile -Command "$f=Get-Content -LiteralPath $env:SELF; $s=[array]::IndexOf($f,'#INIZIO_PS'); Set-Content -LiteralPath $env:REGPS -Value $f[($s+1)..($f.Count-1)] -Encoding UTF8"
set "ARG=%~1"
if defined ARG goto scelta_%~1

:menu
cls
echo ==================================================
echo    REGISTRATORE BLOCCHI CASSA  -  %COMPUTERNAME%
echo ==================================================
echo    1 - Installa e avvia  (poi parte da solo a ogni accensione)
echo    2 - Scrivi cosa e successo  (nota per l assistenza)
echo    3 - Prepara il file per l assistenza  (zip sul desktop)
echo    4 - Togli il registratore
echo    0 - Esci
echo.
set "SCELTA="
set /p "SCELTA=   Scegli un numero e premi INVIO: "
if "%SCELTA%"=="1" goto scelta_installa
if "%SCELTA%"=="2" goto scelta_nota
if "%SCELTA%"=="3" goto scelta_assistenza
if "%SCELTA%"=="4" goto scelta_togli
if "%SCELTA%"=="0" exit /b
goto menu

:scelta_installa
powershell -NoProfile -ExecutionPolicy Bypass -Command "$u = $env:USERDOMAIN + '\' + $env:USERNAME; $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"' + $env:REGPS + '\"'); $t = New-ScheduledTaskTrigger -AtLogOn -User $u; $p = New-ScheduledTaskPrincipal -UserId $u -LogonType Interactive -RunLevel Highest; $s = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -StartWhenAvailable; Register-ScheduledTask -TaskName 'Registratore blocchi cassa' -Action $a -Trigger $t -Principal $p -Settings $s -Force | Out-Null; Start-ScheduledTask -TaskName 'Registratore blocchi cassa'; $w = New-Object -ComObject WScript.Shell; $d = [Environment]::GetFolderPath('Desktop'); foreach ($x in @(@('Cassa bloccata - scrivi cosa e successo', 'nota', 'C:\Windows\System32\imageres.dll,98'), @('Blocchi cassa - file per assistenza', 'assistenza', 'C:\Windows\System32\imageres.dll,165'))) { $l = $w.CreateShortcut((Join-Path $d ($x[0] + '.lnk'))); $l.TargetPath = 'powershell.exe'; $l.Arguments = ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"' + $env:REGPS + '\" ' + $x[1]); $l.IconLocation = $x[2]; $l.Save() }; Start-Sleep 5; $ok = @(Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' -and $_.CommandLine -notlike '*nota*' -and $_.CommandLine -notlike '*assistenza*' }).Count -gt 0; if ($ok) { Write-Host '   OK - registratore acceso: parte da solo a ogni accensione' } else { Write-Host '   ERRORE - il registratore non e partito' }; Write-Host '   Sul desktop: \"Cassa bloccata - scrivi cosa e successo\" e \"Blocchi cassa - file per assistenza\"'; Write-Host '   I blocchi vanno in C:\Manutenzione\blocchi'"
if defined ARG exit /b
pause
goto menu

:scelta_nota
powershell -NoProfile -ExecutionPolicy Bypass -File "%REGPS%" nota
if defined ARG exit /b
goto menu

:scelta_assistenza
powershell -NoProfile -ExecutionPolicy Bypass -File "%REGPS%" assistenza
if defined ARG exit /b
pause
goto menu

:scelta_togli
schtasks /End /TN "Registratore blocchi cassa" >nul 2>&1
schtasks /Delete /TN "Registratore blocchi cassa" /F >nul 2>&1
powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*registratore.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; $d = [Environment]::GetFolderPath('Desktop'); Remove-Item (Join-Path $d 'Cassa bloccata - scrivi cosa e successo.lnk'), (Join-Path $d 'Blocchi cassa - file per assistenza.lnk') -Force -ErrorAction SilentlyContinue"
powershell -NoProfile -Command "Set-NetFirewallProfile -All -LogBlocked False"
echo    Registratore tolto (e registro del firewall spento). I rapporti restano in C:\Manutenzione\blocchi
if defined ARG exit /b
pause
goto menu

exit /b
#INIZIO_PS
# Registratore blocchi cassa: guarda i programmi del PC, quando uno "Non risponde" fotografa il momento per l assistenza
param([string]$modo = 'guarda')
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$dir = 'C:\Manutenzione\blocchi'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$log = Join-Path $dir ('registro_' + $env:COMPUTERNAME + '.txt')
# programma di cassa: TS Retail (cartella TeamSystem). Per i test si puo cambiare
$cassaRx = 'TeamSystem|TSRetail|TS Retail|TS_Retail|Gamma'
if ($env:REG_CASSA) { $cassaRx = $env:REG_CASSA }
$sogliaSec = 5
if ($env:REG_SOGLIA) { $sogliaSec = [int]$env:REG_SOGLIA }
function Ora { Get-Date -Format 'dd/MM/yyyy HH:mm:ss' }
function Scrivi($t) { Add-Content -LiteralPath $log -Value ('[' + (Ora) + '] ' + $t) }

function Nota {
    Add-Type -AssemblyName Microsoft.VisualBasic
    $t = [Microsoft.VisualBasic.Interaction]::InputBox("Cosa e successo e cosa hai fatto?`r`n(es. pagamento con bancomat, POS ok, scontrino non stampato, chiuso da Task Manager)", 'Cassa bloccata: nota per l assistenza', '')
    if (-not $t) { return }
    Scrivi ('NOTA di chi era alla cassa: ' + $t)
    # la nota va anche nell ultimo blocco (se e di oggi)
    $u = Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -like 'blocco_*' } | Sort-Object LastWriteTime | Select-Object -Last 1
    if ($u -and ((Get-Date) - $u.LastWriteTime).TotalHours -lt 12) { Add-Content -LiteralPath (Join-Path $u.FullName 'RAPPORTO.txt') -Value @('', ('NOTA (' + (Ora) + '): ' + $t)) }
}

function PerAssistenza {
    $blocchi = @(Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -like 'blocco_*' } | Sort-Object Name)
    if ($blocchi.Count -eq 0) { Write-Host '   Nessun blocco registrato finora.'; if (-not $env:REG_TEST) { Add-Type -AssemblyName PresentationFramework; [void][System.Windows.MessageBox]::Show('Nessun blocco registrato finora.', 'Blocchi cassa') }; return }
    $z = Join-Path ([Environment]::GetFolderPath('Desktop')) ('Blocchi_cassa_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HHmm') + '.zip')
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $tmp = Join-Path $env:TEMP ('blocchi_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    foreach ($b in $blocchi) { Copy-Item -LiteralPath $b.FullName -Destination $tmp -Recurse -Force }
    Copy-Item -LiteralPath $log -Destination $tmp -Force
    [IO.Compression.ZipFile]::CreateFromDirectory($tmp, $z, [IO.Compression.CompressionLevel]::Optimal, $false)
    Remove-Item -LiteralPath $tmp -Recurse -Force
    Scrivi ('Preparato il file per l assistenza: ' + $z + ' (' + $blocchi.Count + ' blocchi)')
    if (-not $env:REG_TEST) { & explorer.exe ('/select,"' + $z + '"') }
    Write-Host ('   File per l assistenza sul desktop: ' + (Split-Path $z -Leaf))
}

function ProcDump {
    $p = Join-Path $dir 'procdump64.exe'
    if (Test-Path -LiteralPath $p) { return $p }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $zf = Join-Path $dir 'Procdump.zip'
        Invoke-WebRequest -Uri 'https://download.sysinternals.com/files/Procdump.zip' -OutFile $zf -UseBasicParsing -ErrorAction Stop
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $za = [IO.Compression.ZipFile]::OpenRead($zf)
        $e = $za.Entries | Where-Object { $_.Name -eq 'procdump64.exe' } | Select-Object -First 1
        if ($e) { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $p, $true) }
        $za.Dispose(); Remove-Item -LiteralPath $zf -Force
        $s = Get-AuthenticodeSignature -FilePath $p
        if ($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch 'Microsoft') { Remove-Item -LiteralPath $p -Force; Scrivi 'ProcDump scaricato ma non firmato da Microsoft: eliminato'; return $null }
        return $p
    } catch { Scrivi ('ProcDump non scaricato (Internet?): ' + $_.Exception.Message); return $null }
}


# registro del firewall: pacchetti in entrata bloccati (lo accende il registratore, lo spegne "Togli")
function FileFirewall {
    if ($env:REG_FWLOG) { return $env:REG_FWLOG }
    $f = [string](Get-NetFirewallProfile -Name Private).LogFileName
    if (-not $f) { $f = '%systemroot%\system32\LogFiles\Firewall\pfirewall.log' }
    [Environment]::ExpandEnvironmentVariables($f)
}
function AccendiRegistroFirewall {
    if ($env:REG_FWLOG) { return }
    $off = @(Get-NetFirewallProfile | Where-Object { $_.LogBlocked -ne 'True' })
    if ($off.Count) {
        Set-NetFirewallProfile -All -LogBlocked True -LogMaxSizeKilobytes 8192
        Scrivi 'Registro del firewall acceso (solo pacchetti bloccati), per vedere se blocca il POS'
    }
}
function Bloccati($fl, $da, $a) {
    $conta = @{}
    # il file e in uso dal firewall: lo leggo condiviso, solo la fine
    try {
        $fs = New-Object IO.FileStream($fl, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        if ($fs.Length -gt 2MB) { [void]$fs.Seek(-2MB, [IO.SeekOrigin]::End) }
        $sr = New-Object IO.StreamReader($fs)
        while (($riga = $sr.ReadLine()) -ne $null) {
            # date time action protocol src-ip dst-ip src-port dst-port size ... path
            $c = $riga -split ' '
            if ($c.Count -lt 8 -or $c[2] -ne 'DROP' -or ($c.Count -ge 17 -and $c[16] -ne 'RECEIVE')) { continue }
            $t = [datetime]::MinValue
            if (-not [datetime]::TryParse($c[0] + ' ' + $c[1], [ref]$t)) { continue }
            if ($t -lt $da -or $t -gt $a.AddSeconds(5)) { continue }
            if ($c[4] -like '127.*' -or $c[4] -like 'fe80*' -or $c[4] -eq '::1') { continue }
            $k = $c[4] + ' -> porta ' + $c[7] + ' (' + $c[3] + ')'
            $conta[$k] = 1 + [int]$conta[$k]
        }
        $sr.Close(); $fs.Close()
    } catch { return @('registro non leggibile: ' + $_.Exception.Message) }
    foreach ($k in $conta.Keys) { $k + '  x' + $conta[$k] }
}

function Risponde($ip, $porta) {
    if ($porta) {
        $c = New-Object System.Net.Sockets.TcpClient; $ok = $false
        try { $a = $c.BeginConnect($ip, [int]$porta, $null, $null); if ($a.AsyncWaitHandle.WaitOne(1500)) { $ok = $c.Connected } } catch { }
        $c.Close(); if ($ok) { return $true }
    }
    try { return ((New-Object System.Net.NetworkInformation.Ping).Send($ip, 1000).Status -eq 'Success') } catch { return $false }
}

function Schermo($file) {
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        $r = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $bmp = New-Object System.Drawing.Bitmap $r.Width, $r.Height
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($r.Left, $r.Top, 0, 0, $bmp.Size)
        $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Jpeg)
        $g.Dispose(); $bmp.Dispose(); return $true
    } catch { return $false }
}


# --- cosa fa chi e alla cassa: clic (con il nome del pulsante), tasti speciali, finestre che si aprono ---
# I tasti normali NON vengono registrati uno per uno: solo quanti caratteri (niente testi o codici scritti)
$attivita = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
function AvviaOcchio {
    # clic e tasti presi da Windows prima che arrivino al programma: funziona anche quando il programma e bloccato
    Add-Type -TypeDefinition @"
using System; using System.Text; using System.Threading; using System.Collections.Concurrent; using System.Runtime.InteropServices;
public static class RegW {
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int X; public int Y; }
  [StructLayout(LayoutKind.Sequential)] public struct MSLL { public PT pt; public uint data; public uint flags; public uint time; public IntPtr extra; }
  [StructLayout(LayoutKind.Sequential)] public struct KBLL { public uint vk; public uint scan; public uint flags; public uint time; public IntPtr extra; }
  [StructLayout(LayoutKind.Sequential)] public struct MSG { public IntPtr h; public uint m; public IntPtr w; public IntPtr l; public uint t; public PT p; }
  public delegate IntPtr HookProc(int n, IntPtr w, IntPtr l);
  public delegate void WinEvProc(IntPtr hook, uint ev, IntPtr hwnd, int obj, int child, uint thread, uint time);
  [DllImport("user32.dll")] static extern IntPtr SetWindowsHookEx(int id, HookProc p, IntPtr mod, uint tid);
  [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int n, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint a, uint b, IntPtr mod, WinEvProc p, uint pid, uint tid, uint f);
  [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
  [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG m);
  [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG m);
  [DllImport("kernel32.dll")] static extern IntPtr GetModuleHandle(string n);
  [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
  [DllImport("user32.dll")] static extern UIntPtr SetTimer(IntPtr h, UIntPtr id, uint ms, IntPtr f);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(PT p);
  [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint f);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  public static string Titolo(IntPtr h) { var b = new StringBuilder(256); GetWindowText(h, b, 256); return b.ToString(); }
  public static uint Pid(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
  public static ConcurrentQueue<long[]> Coda = new ConcurrentQueue<long[]>();
  public static bool Pronto = false;
  static HookProc mp, kp; static WinEvProc wp;
  static IntPtr hm, hk;
  public static void Avvia() { var t = new Thread(Giro); t.IsBackground = true; t.Start(); }
  static void Giro() {
    mp = Mouse; kp = Tasti; wp = Finestra;
    Aggancia();
    SetWinEventHook(3, 3, IntPtr.Zero, wp, 0, 0, 0);
    Pronto = hm != IntPtr.Zero;
    // Windows toglie un aggancio se una volta risponde tardi: lo rimetto ogni 30 secondi
    SetTimer(IntPtr.Zero, UIntPtr.Zero, 30000, IntPtr.Zero);
    MSG m; while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) { if (m.m == 0x113 && m.h == IntPtr.Zero) { Aggancia(); continue; } TranslateMessage(ref m); DispatchMessage(ref m); }
  }
  static void Aggancia() {
    if (hm != IntPtr.Zero) UnhookWindowsHookEx(hm);
    if (hk != IntPtr.Zero) UnhookWindowsHookEx(hk);
    IntPtr mod = GetModuleHandle("user32.dll");
    hm = SetWindowsHookEx(14, mp, mod, 0);
    hk = SetWindowsHookEx(13, kp, mod, 0);
  }
  // 1 = clic sinistro, 2 = clic destro, 3 = tasto, 4 = finestra in primo piano
  static IntPtr Mouse(int n, IntPtr w, IntPtr l) {
    if (n >= 0) { int k = w.ToInt32(); if (k == 0x201 || k == 0x204) { var d = (MSLL)Marshal.PtrToStructure(l, typeof(MSLL)); Coda.Enqueue(new long[] { DateTime.Now.Ticks, k == 0x201 ? 1 : 2, d.pt.X, d.pt.Y }); } }
    return CallNextHookEx(hm, n, w, l);
  }
  static IntPtr Tasti(int n, IntPtr w, IntPtr l) {
    if (n >= 0) { int k = w.ToInt32(); if (k == 0x100 || k == 0x104) { var d = (KBLL)Marshal.PtrToStructure(l, typeof(KBLL)); Coda.Enqueue(new long[] { DateTime.Now.Ticks, 3, d.vk, 0 }); } }
    return CallNextHookEx(hk, n, w, l);
  }
  static void Finestra(IntPtr hook, uint ev, IntPtr hwnd, int obj, int child, uint thread, uint time) { Coda.Enqueue(new long[] { DateTime.Now.Ticks, 4, hwnd.ToInt64(), 0 }); }
}
"@
    [void][RegW]::SetProcessDPIAware()
    [RegW]::Avvia()
    $nomi = @{ 13 = 'INVIO'; 27 = 'ESC'; 9 = 'TAB'; 8 = 'CANCELLA'; 46 = 'CANC'; 32 = 'SPAZIO'; 37 = 'SINISTRA'; 38 = 'SU'; 39 = 'DESTRA'; 40 = 'GIU'; 33 = 'PAG SU'; 34 = 'PAG GIU'; 107 = '+ (tastierino)'; 109 = '- (tastierino)'; 106 = '* (tastierino)'; 111 = '/ (tastierino)'; 18 = 'ALT'; 164 = 'ALT'; 165 = 'ALT GR'; 91 = 'WINDOWS' }
    for ($f = 1; $f -le 12; $f++) { $nomi[111 + $f] = 'F' + $f }
    $occhio = {
        param($att, $nomi)
        function Nome($procId) { try { (Get-Process -Id $procId).ProcessName } catch { '?' } }
        function Metti($quando, $testo) { $e = [pscustomobject]@{ T = $quando; Testo = $testo; Elem = '' }; [void]$att.Add($e); while ($att.Count -gt 400) { $att.RemoveAt(0) }; $e }
        $car = 0; $carInizio = $null; $carUltimo = $null; $titolo = ''
        $uia = $null
        try { Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, WindowsBase; $uia = $true } catch { }
        function Caratteri($quando, $conInvio) {
            if ($script:car -le 0) { return }
            $sec = ($script:carUltimo - $script:carInizio).TotalSeconds
            $null = Metti $script:carInizio ('scritti ' + $script:car + ' caratteri' + $(if ($conInvio -and $script:car -ge 6 -and $sec -lt 0.6) { ' + INVIO in ' + [math]::Round($sec, 2) + ' s (probabile lettore codice a barre)' } else { '' }))
            $script:car = 0
        }
        while ($true) {
            $x = $null
            while ([RegW]::Coda.TryDequeue([ref]$x)) {
                $quando = New-Object DateTime ([long]$x[0])
                $tipo = [int]$x[1]
                if ($tipo -eq 3) {
                    $k = [int]$x[2]
                    $normale = ($k -ge 48 -and $k -le 57) -or ($k -ge 65 -and $k -le 90) -or ($k -ge 96 -and $k -le 105) -or $k -eq 110 -or $k -eq 188 -or $k -eq 190
                    if ($normale) { if ($script:car -eq 0) { $script:carInizio = $quando }; $script:car++; $script:carUltimo = $quando; continue }
                    if ($nomi.ContainsKey($k)) { Caratteri $quando ($k -eq 13); $null = Metti $quando ('tasto ' + $nomi[$k]) }
                } elseif ($tipo -le 2) {
                    Caratteri $quando $false
                    $pt = New-Object RegW+PT; $pt.X = [int]$x[2]; $pt.Y = [int]$x[3]
                    $w = [RegW]::GetAncestor([RegW]::WindowFromPoint($pt), 2)
                    $e = Metti $quando ('clic ' + $(if ($tipo -eq 1) { 'sinistro' } else { 'destro' }) + ' su ' + (Nome ([RegW]::Pid($w))) + ' "' + [RegW]::Titolo($w) + '" (' + $pt.X + ',' + $pt.Y + ')')
                    # nome del pulsante: lo chiedo a Windows in un altro thread (se il programma e bloccato non deve fermare questo)
                    if ($uia) {
                        $ps = [powershell]::Create().AddScript({ param($e, $x, $y) try { $el = [System.Windows.Automation.AutomationElement]::FromPoint((New-Object System.Windows.Point($x, $y))); $n = $el.Current.Name; $ty = $el.Current.LocalizedControlType; if ($n -or $ty) { $e.Elem = ($ty + ' "' + $n + '"').Trim() } } catch { } }).AddArgument($e).AddArgument($pt.X).AddArgument($pt.Y)
                        [void]$ps.BeginInvoke()
                    }
                } elseif ($tipo -eq 4) {
                    $h = [IntPtr][long]$x[2]
                    $t = [RegW]::Titolo($h)
                    if ($t -and $t -ne $titolo) { $titolo = $t; $null = Metti $quando ('finestra in primo piano: "' + $t + '" (' + (Nome ([RegW]::Pid($h))) + ')') }
                }
            }
            if ($script:car -gt 0 -and ((Get-Date) - $script:carUltimo).TotalSeconds -gt 2) { Caratteri (Get-Date) $false }
            Start-Sleep -Milliseconds 100
        }
    }
    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'STA'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($occhio).AddArgument($attivita).AddArgument($nomi)
    [void]$ps.BeginInvoke()
    Start-Sleep -Seconds 1
    if (-not [RegW]::Pronto) { Scrivi 'ATTENZIONE: Windows non permette di registrare clic e tasti (antivirus?): registro solo i blocchi' }
}
function Attivita($da, $a) {
    @($attivita.ToArray() | Where-Object { $_.T -ge $da -and $_.T -le $a } | ForEach-Object { '  ' + $_.T.ToString('HH:mm:ss.f') + '  ' + $_.Testo + $(if ($_.Elem) { '  -> ' + $_.Elem } else { '' }) })
}

function Fotografa($p, $sec) {
    $quando = Get-Date
    $cart = Join-Path $dir ('blocco_' + $quando.ToString('yyyy-MM-dd_HH-mm-ss') + '_' + $p.ProcessName)
    New-Item -ItemType Directory -Force -Path $cart | Out-Null
    $r = New-Object System.Collections.Generic.List[string]
    $r.Add('RAPPORTO BLOCCO PROGRAMMA - per l assistenza')
    $r.Add('==============================================')
    $r.Add('PC:           ' + $env:COMPUTERNAME + '   (utente ' + $env:USERNAME + ')')
    $r.Add('Programma:    ' + $p.ProcessName + '  (PID ' + $p.Id + ')  ' + $p.Path)
    try { $r.Add('Versione:     ' + $p.MainModule.FileVersionInfo.FileVersion) } catch { }
    $r.Add('Finestra:     ' + $p.MainWindowTitle)
    $r.Add('Non risponde: dalle ' + $quando.AddSeconds(-$sec).ToString('HH:mm:ss') + ' (Windows lo segna "Non risponde"), rilevato alle ' + $quando.ToString('HH:mm:ss') + ' del ' + $quando.ToString('dd/MM/yyyy'))
    try { $r.Add('Avviato alle: ' + $p.StartTime.ToString('dd/MM/yyyy HH:mm:ss')) } catch { }
    # CPU del programma in 2 secondi: alta = lavora (calcolo/ciclo), zero = aspetta qualcosa (rete, POS, database, stampante)
    $t1 = $p.TotalProcessorTime.TotalMilliseconds; Start-Sleep -Seconds 2; $p.Refresh(); $t2 = $p.TotalProcessorTime.TotalMilliseconds
    $cpuP = [math]::Round(($t2 - $t1) / 20 / [Environment]::ProcessorCount, 1)
    $r.Add('')
    $r.Add('--- Cosa e successo alla cassa prima del blocco (ultimi 3 minuti) ---')
    $pr = Attivita $quando.AddMinutes(-3) $quando
    if ($pr.Count) { foreach ($x in $pr) { $r.Add($x) } } else { $r.Add('  (niente registrato)') }
    $r.Add('')
    $r.Add('--- Stato del programma bloccato ---')
    $r.Add('CPU del programma: ' + $cpuP + ' %   ' + $(if ($cpuP -lt 2) { '(quasi zero: il programma ASPETTA una risposta, vedi collegamenti sotto)' } else { '(il programma sta lavorando: ciclo o calcolo lungo)' }))
    $r.Add('Memoria: ' + [math]::Round($p.WorkingSet64 / 1MB) + ' MB, thread ' + $p.Threads.Count + ', handle ' + $p.HandleCount)
    $r.Add('')
    $r.Add('--- Collegamenti di rete del programma in quel momento ---')
    $con = @(Get-NetTCPConnection -OwningProcess $p.Id | Where-Object { $_.RemoteAddress -notin @('0.0.0.0', '::') })
    if ($con.Count -eq 0) { $r.Add('Nessun collegamento di rete aperto (se il POS e collegato con cavo USB/seriale non si vede qui)') }
    $visti = @{}
    foreach ($c in $con) {
        $k = [string]$c.RemoteAddress + ':' + $c.RemotePort
        if ($visti[$k]) { continue }; $visti[$k] = 1
        $chi = ''
        if ($c.RemotePort -eq 1433 -or $c.RemotePort -gt 40000 -and $c.RemotePort -lt 60000) { $chi = ' (probabile SQL Server)' }
        $ris = if ($c.RemoteAddress -like '127.*' -or $c.RemoteAddress -eq '::1') { 'questo PC' } elseif (Risponde ([string]$c.RemoteAddress) $c.RemotePort) { 'RISPONDE' } else { 'NON RISPONDE' }
        $r.Add('  ' + $k.PadRight(24) + ' ' + [string]$c.State + $chi + '  -> adesso ' + $ris)
    }
    # dispositivi del negozio (stampante fiscale, POS, Paypod) se impostati nel file di manutenzione
    $fd = 'C:\Manutenzione\dispositivi.txt'
    if (Test-Path -LiteralPath $fd) {
        $r.Add('')
        $r.Add('--- Dispositivi del negozio (stampante fiscale, POS, Paypod) ---')
        foreach ($riga in @(Get-Content -LiteralPath $fd)) {
            $x = @(([string]$riga) -split '\|'); if ($x.Count -lt 2) { continue }
            $porta = ''; if ($x.Count -ge 3) { $porta = $x[2].Trim() }
            $r.Add('  ' + $x[0].Trim().PadRight(22) + ' ' + $x[1].Trim().PadRight(16) + ' -> ' + $(if (Risponde $x[1].Trim() $porta) { 'RISPONDE' } else { 'NON RISPONDE' }))
        }
    }
    # pacchetti bloccati dal firewall di Windows (es. il POS che manda il risultato del pagamento)
    $r.Add('')
    $r.Add('--- Firewall di Windows: cosa ha bloccato negli ultimi 3 minuti ---')
    $prof = @(Get-NetFirewallProfile | Where-Object { $_.Enabled -eq 'True' } | ForEach-Object { $_.Name })
    $r.Add('Firewall acceso per: ' + $(if ($prof.Count) { $prof -join ', ' } else { 'nessun profilo (spento)' }))
    $fl = FileFirewall
    if (-not $fl -or -not (Test-Path -LiteralPath $fl)) { $r.Add('Registro del firewall non disponibile') }
    else {
        $bl = @(Bloccati $fl $quando.AddMinutes(-3) $quando)
        if ($bl.Count -eq 0) { $r.Add('Niente bloccato (in entrata)') }
        else { $r.Add('BLOCCATI in entrata (da chi -> porta di questo PC, quante volte):'); foreach ($x in $bl) { $r.Add('  ' + $x) } }
    }
    $r.Add('')
    $r.Add('--- PC in quel momento ---')
    $os = Get-CimInstance Win32_OperatingSystem
    $cpuTot = [math]::Round((Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average)
    $r.Add('CPU totale: ' + $cpuTot + ' %   RAM libera: ' + [math]::Round($os.FreePhysicalMemory / 1KB) + ' MB su ' + [math]::Round($os.TotalVisibleMemorySize / 1KB) + ' MB   Disco C libero: ' + [math]::Round((Get-PSDrive C).Free / 1GB, 1) + ' GB')
    try { $dq = (Get-Counter '\PhysicalDisk(_Total)\% Disk Time' -SampleInterval 1 -MaxSamples 1).CounterSamples[0].CookedValue; $r.Add('Disco occupato: ' + [math]::Round([math]::Min($dq, 100)) + ' %') } catch { }
    $r.Add('Programmi che usano piu CPU adesso:')
    $a = @{}; foreach ($q in Get-Process) { $a[$q.Id] = $q.TotalProcessorTime.TotalMilliseconds }
    Start-Sleep -Seconds 1
    $top = foreach ($q in Get-Process) { if ($a.ContainsKey($q.Id)) { [pscustomobject]@{ N = $q.ProcessName; C = [math]::Round(($q.TotalProcessorTime.TotalMilliseconds - $a[$q.Id]) / 10 / [Environment]::ProcessorCount, 1); M = [math]::Round($q.WorkingSet64 / 1MB) } } }
    foreach ($t in @($top | Sort-Object C -Descending | Select-Object -First 6)) { $r.Add('  ' + $t.N.PadRight(28) + ' CPU ' + ([string]$t.C).PadLeft(5) + ' %   ' + $t.M + ' MB') }
    $altri = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.Id -ne $p.Id -and -not $_.Responding } | ForEach-Object { $_.ProcessName })
    if ($altri.Count) { $r.Add('Altri programmi bloccati nello stesso momento: ' + ($altri -join ', ')) }
    # SQL di questo PC
    $sq = @(Get-Service | Where-Object { $_.Name -like 'MSSQL*' } | ForEach-Object { $_.Name + '=' + $_.Status })
    if ($sq.Count) { $r.Add('SQL su questo PC: ' + ($sq -join ', ')) }
    # errori di Windows degli ultimi 10 minuti
    $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application', 'System'; Level = 1, 2; StartTime = $quando.AddMinutes(-10) } -MaxEvents 8)
    if ($ev.Count) {
        $r.Add('')
        $r.Add('--- Errori di Windows negli ultimi 10 minuti ---')
        foreach ($e in $ev) { $r.Add('  ' + $e.TimeCreated.ToString('HH:mm:ss') + ' ' + $e.ProviderName + ' (' + $e.Id + '): ' + (([string]$e.Message) -replace '\s+', ' ').Substring(0, [math]::Min(220, ([string]$e.Message -replace '\s+', ' ').Length))) }
    }
    # schermo e dump
    $r.Add('')
    if (Schermo (Join-Path $cart 'schermo.jpg')) { $r.Add('Foto dello schermo: schermo.jpg') }
    $cassa = ([string]$p.Path -match $cassaRx) -or ($p.ProcessName -match $cassaRx)
    if ($cassa) {
        $oggi = @(Get-ChildItem -LiteralPath $dir -Recurse -Filter '*.dmp' | Where-Object { $_.LastWriteTime -gt (Get-Date).Date }).Count
        $libero = (Get-PSDrive C).Free / 1GB
        if ($oggi -ge 3) { $r.Add('Dump non fatto: gia 3 oggi') }
        elseif ($libero -lt 10) { $r.Add('Dump non fatto: poco spazio su C (' + [math]::Round($libero, 1) + ' GB)') }
        else {
            $pd = ProcDump
            if ($pd) {
                $df = Join-Path $cart ($p.ProcessName + '_' + $quando.ToString('HHmmss') + '.dmp')
                $null = & $pd -accepteula -ma $p.Id $df 2>&1
                if (Test-Path -LiteralPath $df) { $r.Add('Dump completo del programma mentre era bloccato: ' + (Split-Path $df -Leaf) + ' (' + [math]::Round((Get-Item $df).Length / 1MB) + ' MB) - da aprire con WinDbg / Visual Studio') }
                else { $r.Add('Dump non riuscito') }
            } else { $r.Add('Dump non fatto: ProcDump non disponibile') }
        }
    }
    $r | Set-Content -LiteralPath (Join-Path $cart 'RAPPORTO.txt') -Encoding UTF8
    Scrivi ('BLOCCO: ' + $p.ProcessName + ' non risponde. Rapporto in ' + $cart)
    # tengo gli ultimi 30 blocchi, e i dump solo degli ultimi 5
    $tutti = @(Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -like 'blocco_*' } | Sort-Object Name -Descending)
    $tutti | Select-Object -Skip 30 | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force }
    $tutti | Select-Object -Skip 5 | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Filter '*.dmp' | Remove-Item -Force }
    return $cart
}

function Fine($cart, $testo, $inizio) {
    if (-not $cart -or -not (Test-Path -LiteralPath $cart)) { return }
    $righe = @('', '--- Cosa e successo alla cassa mentre il programma era bloccato ---')
    $du = Attivita $inizio (Get-Date)
    if ($du.Count) { $righe += $du } else { $righe += '  (niente registrato)' }
    $righe += @('', ('FINE: ' + $testo))
    Add-Content -LiteralPath (Join-Path $cart 'RAPPORTO.txt') -Value $righe
}

function Guarda {
    $m = New-Object System.Threading.Mutex($false, 'Global\RegistratoreBlocchiCassa')
    if (-not $m.WaitOne(0)) { return }
    Scrivi ('Registratore avviato (soglia ' + $sogliaSec + ' s)')
    AccendiRegistroFirewall
    AvviaOcchio
    $null = ProcDump
    $stato = @{}
    while ($true) {
        $finestre = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 })
        if ($env:REG_DEBUG) { Scrivi ('debug: ' + (($finestre | ForEach-Object { $_.ProcessName + '/' + $_.Id + '=' + $_.Responding }) -join ' ')) }
        foreach ($p in $finestre) {
            # Responding: Windows aspetta fino a 5 secondi la finestra
            if (-not $p.Responding) {
                if (-not $stato.ContainsKey($p.Id)) { $stato[$p.Id] = @{ Inizio = (Get-Date).AddSeconds(-5); Nome = $p.ProcessName; Cart = $null } }
                $s = $stato[$p.Id]
                $sec = ((Get-Date) - $s.Inizio).TotalSeconds
                if (-not $s.Cart -and $sec -ge $sogliaSec) { $s.Cart = Fotografa $p ([int]$sec) }
            } elseif ($stato.ContainsKey($p.Id)) {
                $s = $stato[$p.Id]
                $d = [int]((Get-Date) - $s.Inizio).TotalSeconds
                if ($s.Cart) { Scrivi ('RIPARTITO: ' + $s.Nome + ' risponde di nuovo dopo circa ' + $d + ' secondi'); Fine $s.Cart ('il programma e ripartito da solo dopo circa ' + $d + ' secondi (' + (Ora) + ')') $s.Inizio }
                $stato.Remove($p.Id)
            }
        }
        foreach ($id in @($stato.Keys)) {
            if (-not (Get-Process -Id $id)) {
                $s = $stato[$id]
                $d = [int]((Get-Date) - $s.Inizio).TotalSeconds
                if ($s.Cart) {
                    Scrivi ('CHIUSO: ' + $s.Nome + ' chiuso mentre era bloccato, dopo circa ' + $d + ' secondi (Task Manager o crash)')
                    $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1002; StartTime = $s.Inizio } -MaxEvents 3 | ForEach-Object { ($_.Message -replace '\s+', ' ').Substring(0, [math]::Min(300, ($_.Message -replace '\s+', ' ').Length)) })
                    Fine $s.Cart ('il programma e stato CHIUSO mentre era bloccato, dopo circa ' + $d + ' secondi (' + (Ora) + '). ' + ($ev -join ' | ')) $s.Inizio
                }
                $stato.Remove($id)
            }
        }
        # registro sotto i 5 MB
        if ((Get-Item -LiteralPath $log).Length -gt 5MB) { Move-Item -LiteralPath $log -Destination ($log + '.vecchio') -Force }
        Start-Sleep -Seconds 2
    }
}

switch ($modo) {
    'nota' { Nota }
    'assistenza' { PerAssistenza }
    default { Guarda }
}
