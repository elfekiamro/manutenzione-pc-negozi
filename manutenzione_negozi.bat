@echo off
setlocal EnableExtensions
:: Versione del file: cambia a ogni modifica, cosi sai cosa c'e su ogni PC
set "VERSIONE=30/12/2026-11"
title Manutenzione PC negozi
set "CARTELLA_BAT=%~dp0"

:: ==================================================
::   USO:  doppio clic = menu
::         manutenzione_negozi.bat 11  = FAI TUTTO senza domande (lo usa l'aggiornamento automatico)
::         (modalita automatica: nessuna conferma, nessun riavvio; i numeri sono quelli di :scelta_auto)
:: ==================================================
::   IMPOSTAZIONI (cambia solo qui se serve)
:: ==================================================
:: Ora spegnimento: deve essere DOPO l'ora degli aggiornamenti
set "ORA_SPEGNIMENTO=04:00"
set "NOME_ATTIVITA=shutdown"
:: Ora aggiornamenti Windows: solo numero intero tra 18 e 23
set "ORA_AGGIORNAMENTI=23"
:: ORARI DELLA NOTTE (uno dopo l'altro, ognuno con il suo tempo):
::   23:00-00:00  Windows Update + riavvio se serve (ogni notte)
::   00:15-00:45  Antivirus: controllo veloce (ogni notte)
::   00:50        controllo giornaliero (pochi secondi): se trova un problema manda un avviso
::   01:00-02:00  notte tra domenica e lunedi: manutenzione database SQL
::   01:00-02:00  notte tra lunedi e martedi:  pulizia disco automatica + report settimanale per email
::   02:00-03:00  manutenzione automatica di Windows
::   04:00        spegnimento
:: Manutenzione database SQL: giorno (MON TUE WED THU FRI SAT SUN) e ora
set "GIORNO_SQL=MON"
set "ORA_SQL=01:00"
:: Pulizia automatica del disco: giorno e ora
set "GIORNO_PULIZIA=TUE"
set "ORA_PULIZIA=01:00"
set "ORA_CONTROLLO=00:50"
:: Email: account Gmail che manda le email (uno per tutti i negozi) e indirizzo che riceve gli avvisi
:: Se EMAIL_ACCOUNT e' vuoto, il programma lo chiede la prima volta
set "EMAIL_ACCOUNT=topsupernegozi@gmail.com"
set "EMAIL_AVVISI=avvisi@example.com"
set "LOGDIR=C:\Manutenzione"
:: Cartelle in piu' da proteggere/escludere (separate da ;)  es: C:\Cassa;D:\Programma
set "CARTELLE_EXTRA="
:: ==================================================

:: Se il file e' dentro uno ZIP o una cartella temporanea si fermerebbe a meta'
set "CHK=%~f0"
if /i not "%CHK:\Temp\=%"=="%CHK%" (
    echo.
    echo    Il file e' dentro uno ZIP o in una cartella temporanea.
    echo    Copialo sul Desktop e avvialo da li'.
    echo.
    pause
    exit /b
)

:: Se non e' avviato come amministratore, si riavvia da solo come admin
:: (il percorso del file passa da una variabile: funziona anche con apostrofi, spazi e parentesi nel nome)
net session >nul 2>&1
if %errorlevel% equ 0 goto gia_admin
if "%~1"=="" powershell -NoProfile -Command "Start-Process -FilePath $env:CHK -Verb RunAs"
if not "%~1"=="" powershell -NoProfile -Command "Start-Process -FilePath $env:CHK -ArgumentList '%~1' -Verb RunAs"
exit /b
:gia_admin

:: Apre il programma in una finestra sua, dove un clic del mouse non lo mette in pausa
:: (la "Modifica rapida" di Windows e' tolta solo per le finestre con questo titolo)
:: (fuori dalle parentesi e con "call": un nome tipo "manutenzione_negozi (1).bat" o con & non rompe niente)
if not "%~1"=="" goto finestra_ok
if defined NEGOZIO_FINESTRA goto finestra_ok
reg add "HKCU\Console\Manutenzione PC negozi" /v QuickEdit /t REG_DWORD /d 0 /f >nul 2>&1
set "NEGOZIO_FINESTRA=1"
start "Manutenzione PC negozi" cmd /c call "%~f0"
exit /b
:finestra_ok

if not exist "%LOGDIR%" md "%LOGDIR%" >nul 2>&1
set "LOG=%LOGDIR%\log_%COMPUTERNAME%.txt"
set "WU=HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
set "RIPRISTINO_FATTO=0"
set "SELF=%~f0"
set "CASSA_OK=0"
set "PULIZIA_FATTA=0"
set "AUTO=0"
if not "%~1"=="" set "AUTO=1"
set "BACKUP=%LOGDIR%\backup_originale"
:: Il log tiene tutto: quando supera 5 MB il vecchio diventa log_..._vecchio.txt
if exist "%LOG%" for %%F in ("%LOG%") do if %%~zF GTR 5000000 move /y "%LOG%" "%LOGDIR%\log_%COMPUTERNAME%_vecchio.txt" >nul 2>&1
>>"%LOG%" echo.
>>"%LOG%" echo [%date% %time%] ===== Avviato file versione %VERSIONE% =====
>"%LOGDIR%\versione.txt" echo %VERSIONE%

:: Tiene sempre una copia dell'ultima versione del file in %LOGDIR%
call :esegui_ps COPIA
if errorlevel 2 (
    if not "%AUTO%"=="1" (
        choice /C SN /M "   Continuare lo stesso con questa versione vecchia"
        if errorlevel 2 exit /b
    )
)

:: Prima di toccare qualsiasi cosa: salva la configurazione originale (solo la prima volta)
if not exist "%BACKUP%\completato.txt" (
    echo.
    echo    Prima volta su questo PC: salvo la configurazione originale...
    call :esegui_ps BACKUP
    >>"%LOG%" echo [%date% %time%] Configurazione originale salvata
    if not "%AUTO%"=="1" timeout /t 3 >nul 2>&1
)

if "%AUTO%"=="1" (
    set "SCELTA=%~1"
    goto scelta_auto
)
:: schermo touch senza tastiera: numeri, S, N e OK in una finestrella (tasto X per chiuderla)
if exist "%TEMP%\negozio_touch.flag" call :tastierino

:menu
cls
echo ==================================================
echo    MANUTENZIONE PC NEGOZI  -  %COMPUTERNAME%
echo    Versione del file: %VERSIONE%
echo ==================================================
echo.
echo    1 - FAI TUTTO  (installa o aggiorna tutto, 20-60 minuti)
echo    2 - VERIFICA e stato del PC  (non cambia niente)
echo    3 - Impostazioni del negozio: email, dispositivi in rete, Google, IP fisso
echo    4 - Diagnosi rallentamenti e blocchi della cassa
echo    5 - Ripara i file di Windows  (DISM + SFC, 15-40 minuti)
echo    6 - SQL Server: impostazioni, nuova versione, aggiornamenti
echo    7 - Programmi che partono con Windows: scegli tu
echo    8 - Singoli passaggi di FAI TUTTO
echo    9 - Emergenza e RIPRISTINA TUTTO COME PRIMA
echo.
echo   10 - NUOVO PC per un negozio  (PC appena installato, PRIMA di TeamSystem)
echo.
echo    0 - Esci
echo.
set "SCELTA="
set /p "SCELTA=   Scegli un numero e premi INVIO: "
:: virgolette o spazi scritti per sbaglio non devono bloccare il programma
if defined SCELTA set "SCELTA=%SCELTA:"=%"
if defined SCELTA set "SCELTA=%SCELTA: =%"
if "%SCELTA%"=="1" goto op_tutto
if "%SCELTA%"=="2" goto op_verifica_stato
if "%SCELTA%"=="3" goto menu_negozio
if "%SCELTA%"=="4" goto menu_diagnosi
if "%SCELTA%"=="5" goto op_ripara
if "%SCELTA%"=="6" goto menu_sql
if "%SCELTA%"=="7" goto op_avvio
if "%SCELTA%"=="8" goto menu_passaggi
if "%SCELTA%"=="9" goto menu_emergenza
if "%SCELTA%"=="10" goto op_nuovopc
if "%SCELTA%"=="0" goto esci
goto menu

:menu_negozio
call :titolo_sottomenu "IMPOSTAZIONI DEL NEGOZIO  (una volta per PC)"
echo    1 - Email: nome negozio, password e prova  (avvisi + report settimanale)
echo    2 - Dispositivi in rete: stampante fiscale, cassa automatica, POS  (controllo ogni mattina)
echo    3 - Collegamento con Google: aggiornamento automatico e segnale di accensione
echo    4 - IP fisso di questo PC: cambia SOLO l indirizzo IP  (es. PC portato dall ufficio al negozio)
call :scelta_sottomenu
if "%SCELTA%"=="1" goto op_email
if "%SCELTA%"=="2" goto op_dispositivi
if "%SCELTA%"=="3" goto op_google
if "%SCELTA%"=="4" goto op_ipfisso
goto menu

:menu_diagnosi
call :titolo_sottomenu "DIAGNOSI RALLENTAMENTI E BLOCCHI"
echo    1 - AVVIA  (registra fino alle 22, il risultato arriva per email)
echo    2 - RISULTATI
echo    3 - Cassa bloccata ADESSO: fotografa e scrivi cosa e successo  (alla cassa: pulsante rosso "!")
echo    4 - Blocchi della cassa: file per l assistenza  (zip sul desktop)
echo    5 - ELENCO dei problemi della cassa registrati  (ultimi 30 giorni, con la causa probabile)
call :scelta_sottomenu
if "%SCELTA%"=="1" goto op_diagavvia
if "%SCELTA%"=="2" goto op_diagrisultati
if "%SCELTA%"=="3" goto op_regnota
if "%SCELTA%"=="4" goto op_regassistenza
if "%SCELTA%"=="5" goto op_problemi
goto menu

:menu_sql
call :titolo_sottomenu "SQL SERVER"
echo    1 - Impostazioni veloci + manutenzione settimanale  (fa parte di FAI TUTTO)
echo    2 - Aggiorna SQL Server e SSMS all'ultima versione  (30-60 minuti)
echo    3 - Installa gli ultimi aggiornamenti di SQL Server  (ogni qualche mese: prima in un negozio di prova)
echo    4 - Usa le impostazioni SQL di questo negozio come modello per i PC nuovi  (non cambia niente)
call :scelta_sottomenu
if "%SCELTA%"=="1" goto op_sql
if "%SCELTA%"=="2" goto op_sqlupdate
if "%SCELTA%"=="3" goto op_sqlcu
if "%SCELTA%"=="4" goto op_profilosql
goto menu

:menu_passaggi
call :titolo_sottomenu "SINGOLI PASSAGGI  (FAI TUTTO li fa gia tutti)"
echo    1 - Pulizia disco C e cestino  (adesso + da sola una volta a settimana di notte)
echo    2 - Spegnimento automatico ogni notte alle %ORA_SPEGNIMENTO%
echo    3 - Windows Update solo dalle %ORA_AGGIORNAMENTI%:00 alle 24:00
echo    4 - Antivirus Defender + Firewall  (compatibili con TeamSystem e SQL)
echo    5 - Database SQL: impostazioni veloci + manutenzione settimanale
echo    6 - Velocizza il PC  (energia, servizi, app inutili, disco)
echo    7 - Disattiva IPv6  (IPv4 predefinito)
echo    8 - Registratore dei problemi della cassa  (1 minuto, la cassa puo restare aperta)
call :scelta_sottomenu
if "%SCELTA%"=="1" goto op_pulizia
if "%SCELTA%"=="2" goto op_spegnimento
if "%SCELTA%"=="3" goto op_aggiornamenti
if "%SCELTA%"=="4" goto op_difesa
if "%SCELTA%"=="5" goto op_sql
if "%SCELTA%"=="6" goto op_velocizza
if "%SCELTA%"=="7" goto op_ipv6off
if "%SCELTA%"=="8" goto op_reginstalla
goto menu

:menu_emergenza
call :titolo_sottomenu "EMERGENZA E RIPRISTINO"
echo    1 - Riattiva IPv6        (problemi di rete dopo FAI TUTTO)
echo    2 - Spegni il firewall   (la cassa non si collega al database)
echo    3 - Riattiva il firewall e l'antivirus come li imposta FAI TUTTO
echo.
echo    4 - RIPRISTINA TUTTO COME PRIMA  (toglie tutto quello che ha fatto questo file)
call :scelta_sottomenu
if "%SCELTA%"=="1" goto op_ipv6on
if "%SCELTA%"=="2" goto op_fwoff
if "%SCELTA%"=="3" goto op_difesa
if "%SCELTA%"=="4" goto op_ripristina
goto menu

:titolo_sottomenu
cls
echo ==================================================
echo    %~1
echo ==================================================
echo.
exit /b

:scelta_sottomenu
echo.
echo    0 - Torna al menu
echo.
set "SCELTA="
set /p "SCELTA=   Scegli un numero e premi INVIO: "
:: virgolette o spazi scritti per sbaglio non devono bloccare il programma
if defined SCELTA set "SCELTA=%SCELTA:"=%"
if defined SCELTA set "SCELTA=%SCELTA: =%"
exit /b

:: Codici per l'uso automatico (manutenzione_negozi.bat 11): numeri del vecchio menu,
:: li usano l'aggiornamento automatico (11 = FAI TUTTO) e i test. Non c'entrano con il menu sopra.
:scelta_auto
if "%SCELTA%"=="24" goto op_nuovopc
if "%SCELTA%"=="25" goto op_profilosql
if "%SCELTA%"=="26" goto op_ipfisso
if "%SCELTA%"=="27" goto op_reginstalla
if "%SCELTA%"=="28" goto op_regnota
if "%SCELTA%"=="29" goto op_regassistenza
if "%SCELTA%"=="30" goto op_regtogli
if "%SCELTA%"=="31" goto op_problemi
if "%SCELTA%"=="1" goto op_pulizia
if "%SCELTA%"=="2" goto op_sqlupdate
if "%SCELTA%"=="3" goto op_spegnimento
if "%SCELTA%"=="4" goto op_aggiornamenti
if "%SCELTA%"=="5" goto op_difesa
if "%SCELTA%"=="6" goto op_sql
if "%SCELTA%"=="7" goto op_velocizza
if "%SCELTA%"=="8" goto op_avvio
if "%SCELTA%"=="9" goto op_ipv6off
if "%SCELTA%"=="10" goto op_stato
if "%SCELTA%"=="11" goto op_tutto
if "%SCELTA%"=="12" goto op_diagavvia
if "%SCELTA%"=="13" goto op_diagrisultati
if "%SCELTA%"=="14" goto op_ipv6on
if "%SCELTA%"=="15" goto op_fwoff
if "%SCELTA%"=="16" goto op_ripristina
if "%SCELTA%"=="17" goto op_sqlcu
if "%SCELTA%"=="18" goto op_email
if "%SCELTA%"=="19" goto op_ripara
if "%SCELTA%"=="20" goto op_dispositivi
if "%SCELTA%"=="21" goto op_google
if "%SCELTA%"=="22" goto op_verifica
if "%SCELTA%"=="23" goto op_verifica_stato
echo    Opzione non valida: %SCELTA%
goto esci

:op_pulizia
call :conferma_cassa
if not "%CASSA_OK%"=="1" goto fine_op
echo.
echo --- Pulizia veloce: disco C e cestino ---
call :esegui_ps PULIZIA
call :pulizia_settimanale
goto fine_op

:op_ripara
echo.
echo --- Ripara i file di Windows (DISM + SFC) ---
echo       Dura 15-40 minuti. La cassa si puo usare ma il PC e piu lento: meglio a negozio chiuso.
echo       NON SPEGNERE IL COMPUTER.
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do set "RIPARA_INIZIO=%%A"
echo.
echo    [1/2] DISM: controlla e ripara la copia di riserva di Windows (serve internet)...
Dism.exe /Online /Cleanup-Image /RestoreHealth /NoRestart
set "RIPARA_DISM=%errorlevel%"
echo.
echo    [2/2] SFC: controlla e ripara i file di Windows...
sfc /scannow
call :esegui_ps RIPARA
goto fine_op

:op_verifica
echo.
echo --- Verifica: tutto al suo posto? (non cambia niente, dura meno di un minuto) ---
call :esegui_ps VERIFICA
goto fine_op

:op_verifica_stato
call :mostra_stato
echo.
echo --- Verifica: tutto al suo posto? (non cambia niente) ---
call :esegui_ps VERIFICA
goto fine_op

:op_google
call :scrivi_script AVVIOJOB "%LOGDIR%\avvio.ps1"
call :scrivi_script FILEJOB "%LOGDIR%\file_ufficio.ps1"
call :esegui_ps GOOGLE
goto fine_op

:op_dispositivi
call :scrivi_script AVVIOJOB "%LOGDIR%\avvio.ps1"
call :scrivi_script FILEJOB "%LOGDIR%\file_ufficio.ps1"
call :esegui_ps DISPOSITIVI
goto fine_op

:op_email
set "EMAIL_SOLO_SE_MANCA=0"
call :email
call :pulizia_settimanale
goto fine_op

:op_sqlupdate
call :conferma_cassa
if not "%CASSA_OK%"=="1" goto fine_op
call :sql_update
echo.
echo --- Ultimi aggiornamenti cumulativi di SQL Server ---
call :esegui_ps SQLCU
call :chiedi_riavvio
goto fine_op

:op_spegnimento
call :spegnimento
goto fine_op

:op_aggiornamenti
call :aggiornamenti
goto fine_op

:op_difesa
call :difesa
goto fine_op

:op_sql
set "CHIEDI_SQL=1"
call :sql
goto fine_op

:op_velocizza
call :conferma_cassa
if not "%CASSA_OK%"=="1" goto fine_op
call :punto_ripristino
call :ottimizza
call :chiedi_riavvio
goto fine_op

:op_avvio
echo.
echo ==================================================
echo    SCEGLI TU: programmi che partono con Windows
echo ==================================================
call :esegui_ps AVVIOGESTIONE
goto fine_op

:op_ipv6off
call :ipv6_off
call :chiedi_riavvio
goto fine_op

:op_stato
call :mostra_stato
goto fine_op

:op_tutto
cls
echo ==================================================
echo    FAI TUTTO - puo' durare 20-60 minuti
echo    NON SPEGNERE IL COMPUTER
echo ==================================================
call :conferma_cassa
if not "%CASSA_OK%"=="1" goto fine_op
:: l'ora italiana va messa PRIMA di creare le attivita della notte: Windows decide quando partono nel momento in cui le crea;
:: se il fuso cambia dopo (PC nuovo in inglese), fino al riavvio partono all'ora sbagliata: lo spegnimento anche di giorno
tzutil /s "W. Europe Standard Time" >nul 2>&1
set "EMAIL_SOLO_SE_MANCA=1"
call :email
if not "%AUTO%"=="1" if not exist "%LOGDIR%\google.txt" call :esegui_ps GOOGLE
:: POS, stampante fiscale e Paypod di questa cassa: servono al controllo del mattino e per sapere da dove viene il problema quando si blocca
if not "%AUTO%"=="1" if not exist "%LOGDIR%\dispositivi.txt" call :esegui_ps DISPOSITIVI
call :punto_ripristino
echo.
echo --- 1. Pulizia veloce: disco C e cestino ---
call :esegui_ps PULIZIA
set "PULIZIA_FATTA=1"
call :pulizia_settimanale
if "%AUTO%"=="1" goto tutto_salta_sql
:: cassa secondaria: il database sta sul PC principale, qui non c'e' SQL da aggiornare
reg query "HKLM\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL" >nul 2>&1
if errorlevel 1 (
    echo.
    echo --- 2. SQL Server non e' su questo PC ^(cassa secondaria^): niente da aggiornare ---
    goto tutto_dopo_sql
)
echo.
choice /C SN /M "   Aggiornare anche SQL Server e SSMS all'ultima versione? Consigliato, 30-60 minuti"
if errorlevel 2 goto tutto_salta_sql
call :sql_update
echo.
echo --- Ultimi aggiornamenti cumulativi di SQL Server ---
call :esegui_ps SQLCU
goto tutto_dopo_sql
:tutto_salta_sql
echo.
echo --- 2. Aggiornamento SQL e SSMS saltato: si puo fare dopo dal menu, opzione 6 ---
:tutto_dopo_sql
call :spegnimento
call :aggiornamenti
call :difesa
set "CHIEDI_SQL=0"
call :sql
call :ottimizza
echo.
echo ==================================================
echo    SCEGLI TU: programmi che partono con Windows
echo ==================================================
call :esegui_ps AVVIOGESTIONE
call :ipv6_off
call :mostra_stato
echo.
echo --- Prima diagnosi del PC (una volta sola) ---
call :scrivi_script DIAGJOB "%LOGDIR%\diagnosi.ps1"
echo.
echo --- Contatori delle prestazioni di Windows (servono alla diagnosi) ---
call :esegui_ps CONTATORI
call :esegui_ps DIAGPRIMA
call :registratore
echo.
echo --- Verifica finale: tutto al suo posto? ---
call :esegui_ps VERIFICA
>>"%LOG%" echo [%date% %time%] FAI TUTTO completato
call :esegui_ps EMAILFINE
call :chiedi_riavvio
goto fine_op

:op_diagavvia
call :diag_avvia
goto fine_op

:op_diagrisultati
call :esegui_ps DIAGREPORT
goto fine_op

:op_ipv6on
call :ipv6_on
call :chiedi_riavvio
goto fine_op

:op_fwoff
echo.
echo --- Spengo il firewall (emergenza) ---
netsh advfirewall set allprofiles state off >nul 2>&1
echo       Firewall SPENTO. Ricordati di riattivarlo: opzione 9, poi 3.
>>"%LOG%" echo [%date% %time%] Firewall spento (emergenza)
goto fine_op

:op_ripristina
call :ripristina
goto fine_op

:op_profilosql
call :esegui_ps PROFILOSQL
goto fine_op

:op_ipfisso
call :esegui_ps IPFISSO
goto fine_op

:op_reginstalla
if not "%AUTO%"=="1" if not exist "%LOGDIR%\dispositivi.txt" call :esegui_ps DISPOSITIVI
call :registratore
goto fine_op

:op_regnota
if not exist "%LOGDIR%\registratore.ps1" call :registratore
echo.
echo    Fotografo la cassa adesso. Poi si apre una finestra: scrivi cosa e successo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%LOGDIR%\registratore.ps1" nota
goto fine_op

:op_regassistenza
if not exist "%LOGDIR%\registratore.ps1" call :registratore
powershell -NoProfile -ExecutionPolicy Bypass -File "%LOGDIR%\registratore.ps1" assistenza
goto fine_op

:op_regtogli
call :esegui_ps REGTOGLI
goto fine_op

:op_problemi
call :esegui_ps PROBLEMI
goto fine_op

:registratore
echo.
echo --- Registratore dei problemi della cassa (blocchi, errori, rete, database: con la causa probabile) ---
call :scrivi_script REGISTRATORE "%LOGDIR%\registratore_nuovo.ps1"
call :scrivi_script SQLADESSO "%LOGDIR%\problemi_sql.ps1"
call :esegui_ps REGINSTALLA
exit /b

:op_nuovopc
call :scrivi_script AVVIOJOB "%LOGDIR%\avvio.ps1"
call :scrivi_script FILEJOB "%LOGDIR%\file_ufficio.ps1"
call :esegui_ps NUOVOPC
goto fine_op

:op_sqlcu
call :conferma_cassa
if not "%CASSA_OK%"=="1" goto fine_op
echo.
echo --- Ultimi aggiornamenti di SQL Server ---
echo    Serve Internet. Prima di aggiornare faccio il backup dei database.
call :esegui_ps SQLCU
call :chiedi_riavvio
goto fine_op

:sql_update
echo.
echo --- Aggiorna SQL Server e SSMS all'ultima versione ---
echo    Serve Internet. Puo durare 30-60 minuti. NON spegnere il PC.
del "%TEMP%\sql_aggiornato.flag" >nul 2>&1
call :esegui_ps SQLUPDATE
if exist "%TEMP%\sql_aggiornato.flag" call :dopo_aggiornamento_sql
exit /b

:dopo_aggiornamento_sql
del "%TEMP%\sql_aggiornato.flag" >nul 2>&1
set "REGOLE=0"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "@(Get-NetFirewallRule -DisplayName 'Negozio - *' -ErrorAction SilentlyContinue).Count"`) do set "REGOLE=%%A"
if "%REGOLE%"=="0" exit /b
echo.
echo    SQL e cambiato di cartella: aggiorno firewall e antivirus...
call :difesa
exit /b

:pulizia_settimanale
call :scrivi_script PULIZIAJOB+PULIZIA+DISMJOB+RIPARAJOB+SETTIMANA+REPORT "%LOGDIR%\pulizia_settimanale.ps1"
schtasks /Create /TN "Pulizia settimanale" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File %LOGDIR%\pulizia_settimanale.ps1" /SC WEEKLY /D %GIORNO_PULIZIA% /ST %ORA_PULIZIA% /RU SYSTEM /RL HIGHEST /F >nul 2>&1
if %errorlevel% neq 0 (
    echo       ERRORE - pulizia automatica non impostata
    >>"%LOG%" echo [%date% %time%] ERRORE creazione pulizia settimanale
    exit /b
)
echo       OK - pulizia automatica ogni settimana, notte tra lunedi e martedi alle %ORA_PULIZIA%
>>"%LOG%" echo [%date% %time%] Pulizia automatica impostata ogni %GIORNO_PULIZIA% alle %ORA_PULIZIA%
exit /b

:email
echo.
echo --- Email: avvisi e report settimanale ---
if "%AUTO%"=="1" goto email_attivita
call :esegui_ps EMAILSETUP
:email_attivita
call :scrivi_script CONTROLLOJOB "%LOGDIR%\controllo_giornaliero.ps1"
schtasks /Create /TN "Controllo giornaliero" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File %LOGDIR%\controllo_giornaliero.ps1" /SC DAILY /ST %ORA_CONTROLLO% /RU SYSTEM /RL HIGHEST /F >nul 2>&1
if %errorlevel% neq 0 (
    echo       ERRORE - controllo giornaliero non impostato
    >>"%LOG%" echo [%date% %time%] ERRORE creazione controllo giornaliero
    exit /b
)
echo       OK - controllo ogni notte alle %ORA_CONTROLLO%, avviso per email se trova un problema
>>"%LOG%" echo [%date% %time%] Controllo giornaliero impostato alle %ORA_CONTROLLO%
call :scrivi_script AVVIOJOB "%LOGDIR%\avvio.ps1"
call :scrivi_script FILEJOB "%LOGDIR%\file_ufficio.ps1"
call :esegui_ps AVVIOATTIVITA
exit /b

:: Copia nel log tutto quello che e' apparso sullo schermo (domande e risposte comprese)
:salva_schermo
if "%AUTO%"=="1" exit /b
if "%SCHERMO_SALVATO%"=="1" exit /b
call :esegui_ps SCHERMO
exit /b

:segna_dism
>"%LOGDIR%\ultima_pulizia_componenti.txt" echo %date% %time%
exit /b

:fine_op
call :salva_schermo
set "SCHERMO_SALVATO=0"
echo.
if "%AUTO%"=="1" goto esci
pause
goto menu

:esci
endlocal
exit /b


:: ##################################################
::   SPEGNIMENTO AUTOMATICO
:: ##################################################
:spegnimento
echo.
echo --- Spegnimento automatico alle %ORA_SPEGNIMENTO% ---
:: /F sovrascrive l'attivita' se esiste gia'; SYSTEM = funziona anche senza utente connesso
call :scrivi_script SPEGNIJOB "%LOGDIR%\spegnimento.ps1"
schtasks /Create /TN "%NOME_ATTIVITA%" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File %LOGDIR%\spegnimento.ps1" /SC DAILY /ST %ORA_SPEGNIMENTO% /RU SYSTEM /RL HIGHEST /F >nul 2>&1
if %errorlevel% equ 0 (
    echo       OK - il PC si spegne ogni giorno alle %ORA_SPEGNIMENTO% ^(se sta ancora aggiornando o riparando aspetta, max 2 ore^)
    >>"%LOG%" echo [%date% %time%] Spegnimento automatico impostato alle %ORA_SPEGNIMENTO%
) else (
    echo       ERRORE - attivita' non creata
    >>"%LOG%" echo [%date% %time%] ERRORE spegnimento automatico
)
exit /b


:: ##################################################
::   WINDOWS UPDATE SOLO DI NOTTE
:: ##################################################
:aggiornamenti
echo.
echo --- Windows Update dalle %ORA_AGGIORNAMENTI%:00 alle 24:00 ---
:: installazione automatica ogni giorno all'ora scelta
reg add "%WU%\AU" /v NoAutoUpdate /t REG_DWORD /d 0 /f >nul 2>&1
reg add "%WU%\AU" /v AUOptions /t REG_DWORD /d 4 /f >nul 2>&1
reg add "%WU%\AU" /v ScheduledInstallDay /t REG_DWORD /d 0 /f >nul 2>&1
reg add "%WU%\AU" /v ScheduledInstallEveryWeek /t REG_DWORD /d 1 /f >nul 2>&1
reg add "%WU%\AU" /v ScheduledInstallTime /t REG_DWORD /d %ORA_AGGIORNAMENTI% /f >nul 2>&1
:: riavvio dopo l'installazione (15 minuti dopo l'ora scelta)
reg add "%WU%\AU" /v AlwaysAutoRebootAtScheduledTime /t REG_DWORD /d 1 /f >nul 2>&1
reg add "%WU%\AU" /v AlwaysAutoRebootAtScheduledTimeMinutes /t REG_DWORD /d 15 /f >nul 2>&1
reg delete "%WU%\AU" /v NoAutoRebootWithLoggedOnUsers /f >nul 2>&1
:: orario di lavoro 05:00-23:00 = mai riavvii durante il giorno
reg add "%WU%" /v SetActiveHours /t REG_DWORD /d 1 /f >nul 2>&1
reg add "%WU%" /v ActiveHoursStart /t REG_DWORD /d 5 /f >nul 2>&1
reg add "%WU%" /v ActiveHoursEnd /t REG_DWORD /d %ORA_AGGIORNAMENTI% /f >nul 2>&1
:: niente nuove versioni di Windows (tipo 26H2) e niente driver da Windows Update: solo aggiornamenti di sicurezza
call :esegui_ps BLOCCOWU
net stop wuauserv >nul 2>&1
net start wuauserv >nul 2>&1
echo       OK - aggiornamenti e riavvio solo dalle %ORA_AGGIORNAMENTI%:00
echo       Nessun riavvio dalle 05:00 alle %ORA_AGGIORNAMENTI%:00
>>"%LOG%" echo [%date% %time%] Windows Update impostato alle %ORA_AGGIORNAMENTI%:00
exit /b


:: ##################################################
::   IPv6
:: ##################################################
:ipv6_off
echo.
echo --- Disattivo IPv6, IPv4 predefinito ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Disable-NetAdapterBinding -Name '*' -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue"
reg add "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters" /v DisabledComponents /t REG_DWORD /d 32 /f >nul 2>&1
echo       OK - serve un riavvio
>>"%LOG%" echo [%date% %time%] IPv6 disattivato
exit /b

:ipv6_on
echo.
echo --- Riattivo IPv6 ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Enable-NetAdapterBinding -Name '*' -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue"
reg delete "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters" /v DisabledComponents /f >nul 2>&1
echo       OK - serve un riavvio
>>"%LOG%" echo [%date% %time%] IPv6 riattivato
exit /b


:: ##################################################
::   ANTIVIRUS DEFENDER + FIREWALL
:: ##################################################
:difesa
echo.
echo --- Antivirus Defender + Firewall ---
call :esegui_ps DIFESA
>>"%LOG%" echo [%date% %time%] Defender e firewall configurati
exit /b


:: ##################################################
::   MANUTENZIONE DATABASE SQL
:: ##################################################
:sql
echo.
echo --- Manutenzione database SQL (ogni %GIORNO_SQL% alle %ORA_SQL%) ---
del "%TEMP%\sql_ok.flag" >nul 2>&1
call :esegui_ps SQLSETUP
if not exist "%TEMP%\sql_ok.flag" (
    reg query "HKLM\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL" >nul 2>&1
    if errorlevel 1 (
        echo       Qui non serve: il database e' sul PC principale, la manutenzione SQL si fa la'
        >>"%LOG%" echo [%date% %time%] Manutenzione SQL: non serve, nessun SQL su questo PC
        exit /b
    )
    echo       Manutenzione SQL NON impostata
    >>"%LOG%" echo [%date% %time%] Manutenzione SQL non impostata
    exit /b
)
del "%TEMP%\sql_ok.flag" >nul 2>&1
:: copia lo script di manutenzione in C:\Manutenzione
call :scrivi_script SQLJOB "%LOGDIR%\manutenzione_sql.ps1"
schtasks /Create /TN "Manutenzione SQL" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File %LOGDIR%\manutenzione_sql.ps1" /SC WEEKLY /D %GIORNO_SQL% /ST %ORA_SQL% /RU SYSTEM /RL HIGHEST /F >nul 2>&1
if %errorlevel% neq 0 (
    echo       ERRORE - attivita' non creata
    >>"%LOG%" echo [%date% %time%] ERRORE creazione attivita' manutenzione SQL
    exit /b
)
echo       OK - ogni settimana, notte tra domenica e lunedi alle %ORA_SQL%, tutti i database
echo       Risultati in: %LOGDIR%\sql_%COMPUTERNAME%.txt
>>"%LOG%" echo [%date% %time%] Manutenzione SQL impostata ogni %GIORNO_SQL% alle %ORA_SQL%
if not "%CHIEDI_SQL%"=="1" exit /b
if "%AUTO%"=="1" exit /b
echo.
echo       Puoi farla anche adesso, SOLO a negozio chiuso (la cassa rallenta).
choice /C SN /M "      Eseguire la manutenzione adesso"
if errorlevel 2 exit /b
schtasks /Run /TN "Manutenzione SQL" >nul 2>&1
echo       Avviata in background. Tra qualche minuto controlla il file:
echo       %LOGDIR%\sql_%COMPUTERNAME%.txt
exit /b


:: ##################################################
::   DIAGNOSI RALLENTAMENTI
:: ##################################################
:diag_avvia
echo.
echo --- Diagnosi rallentamenti ---
call :scrivi_script DIAGJOB "%LOGDIR%\diagnosi.ps1"
schtasks /End /TN "Diagnosi PC" >nul 2>&1
schtasks /Create /TN "Diagnosi PC" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File %LOGDIR%\diagnosi.ps1" /SC ONCE /ST 00:00 /RU SYSTEM /RL HIGHEST /F >nul 2>&1
schtasks /Run /TN "Diagnosi PC" >nul 2>&1
if %errorlevel% neq 0 (
    echo       ERRORE - diagnosi non avviata
    exit /b
)
:: se il PC si spegne o si riavvia, all accensione la diagnosi continua da sola
schtasks /Create /TN "Diagnosi PC riprendi" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File %LOGDIR%\diagnosi.ps1 riprendi" /SC ONSTART /RU SYSTEM /RL HIGHEST /F >nul 2>&1
echo       Diagnosi AVVIATA: registra CPU, RAM, disco e programmi ogni minuto
echo       fino alle 22:00. La cassa si usa normalmente.
echo       Alle 22:00 il risultato arriva per email, o guardalo con l'opzione 4.
echo       Consiglio: avviala la mattina, cosi registra tutta la giornata.
>>"%LOG%" echo [%date% %time%] Diagnosi rallentamenti avviata
exit /b


:: ##################################################
::   RIPRISTINA TUTTO COME PRIMA
:: ##################################################
:ripristina
echo.
echo --- RIPRISTINA TUTTO COME PRIMA ---
if not exist "%BACKUP%\completato.txt" (
    echo       Nessun backup della configurazione originale trovato.
    exit /b
)
type "%BACKUP%\completato.txt"
echo.
echo    Tutte le modifiche fatte da questo programma verranno annullate:
echo    spegnimento, Windows Update, IPv6, antivirus, firewall, SQL,
echo    risparmio energia, servizi, effetti grafici, ora.
echo.
if "%AUTO%"=="1" goto ripristina_via
choice /C SN /M "   Sei sicuro di voler ripristinare tutto"
if errorlevel 2 exit /b
:ripristina_via
set "RIPR_SQL="
if exist "%BACKUP%\sql.xml" set "RIPR_SQL=1"
if exist "%BACKUP%\sql_file.xml" set "RIPR_SQL=1"
if exist "%BACKUP%\sql_config.xml" set "RIPR_SQL=1"
if defined RIPR_SQL (
    echo.
    echo       SQL: rimetto le impostazioni originali...
    call :scrivi_script SQLRIPR "%LOGDIR%\ripristino_sql.ps1"
    schtasks /Create /TN "Ripristino SQL" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File %LOGDIR%\ripristino_sql.ps1" /SC ONCE /ST 00:00 /RU SYSTEM /RL HIGHEST /F >nul 2>&1
    del "%LOGDIR%\ripristino_sql_esito.txt" >nul 2>&1
    schtasks /Run /TN "Ripristino SQL" >nul 2>&1
    powershell -NoProfile -Command "Start-Sleep 3; $i=0; while ((Get-ScheduledTask -TaskName 'Ripristino SQL' -ErrorAction SilentlyContinue).State -eq 'Running' -and $i -lt 100) { Start-Sleep 2; $i++ }"
    schtasks /Delete /TN "Ripristino SQL" /F >nul 2>&1
    if exist "%LOGDIR%\ripristino_sql_esito.txt" type "%LOGDIR%\ripristino_sql_esito.txt"
)
echo.
call :esegui_ps REGTOGLI
call :esegui_ps RIPRISTINO
>>"%LOG%" echo [%date% %time%] RIPRISTINO TUTTO COME PRIMA eseguito
call :chiedi_riavvio
exit /b


:: ##################################################
::   ESEGUE UN BLOCCO POWERSHELL DI QUESTO FILE
:: ##################################################
:esegui_ps
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f=Get-Content -LiteralPath $env:SELF; function B($n) { $s=[array]::IndexOf($f,'#INIZIO_'+$n); $e=[array]::IndexOf($f,'#FINE_'+$n); $f[($s+1)..($e-1)] }; Invoke-Expression ((@(B 'COMUNE') + @(B '%~1')) -join [Environment]::NewLine)"
exit /b

:: Scrive in un file .ps1 uno o piu blocchi (es. A+B) con le funzioni comuni, per le attivita pianificate
:scrivi_script
set "DEST_PS=%~2"
powershell -NoProfile -Command "$f=Get-Content -LiteralPath $env:SELF; function B($n) { $s=[array]::IndexOf($f,'#INIZIO_'+$n); $e=[array]::IndexOf($f,'#FINE_'+$n); $f[($s+1)..($e-1)] }; Set-Content -LiteralPath $env:DEST_PS -Value (@(B 'COMUNE') + @('%~1'.Split('+') | ForEach-Object { B $_ })) -Encoding UTF8"
exit /b


:: ##################################################
::   TASTIERINO A TOCCHI PER IL MENU
:: ##################################################
:tastierino
del "%TEMP%\negozio_touch.flag" >nul 2>&1
call :scrivi_script TASTIERINO "%LOGDIR%\tastierino.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$pp=(Get-CimInstance Win32_Process -Filter ('ProcessId='+$PID)).ParentProcessId; Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile','-Sta','-ExecutionPolicy','Bypass','-File',(Join-Path $env:LOGDIR 'tastierino.ps1'),$pp"
exit /b


:: ##################################################
::   PUNTO DI RIPRISTINO
:: ##################################################
:punto_ripristino
if "%RIPRISTINO_FATTO%"=="1" exit /b
echo.
echo --- Punto di ripristino (sicurezza) ---
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v SystemRestorePointCreationFrequency /t REG_DWORD /d 0 /f >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "try { Enable-ComputerRestore -Drive 'C:\' -ErrorAction Stop; Checkpoint-Computer -Description 'Prima manutenzione' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop; '      OK' } catch { '      Non creato: ' + $_.Exception.Message }"
set "RIPRISTINO_FATTO=1"
exit /b


:: ##################################################
::   VELOCIZZA E PULISCI
:: ##################################################
:ottimizza
echo.
echo --- Velocizza e pulisci il PC ---
set "PRIMA="
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "[math]::Round((Get-PSDrive C).Free/1GB,1)"`) do set "PRIMA=%%A"
echo       Spazio libero su C prima: %PRIMA% GB
echo.

echo [1/12] Risparmio energia: massime prestazioni...
:: crea un piano nuovo "Cassa" (copia di Prestazioni elevate, o del piano attuale): l'originale non viene toccato
powercfg -list | find /i "6f1b2c3d-0000-4000-8000-000000000001" >nul
if errorlevel 1 (
    powercfg -duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 6f1b2c3d-0000-4000-8000-000000000001 >nul 2>&1
    if errorlevel 1 powercfg -duplicatescheme SCHEME_CURRENT 6f1b2c3d-0000-4000-8000-000000000001 >nul 2>&1
)
powercfg -changename 6f1b2c3d-0000-4000-8000-000000000001 "Cassa - Massime prestazioni" >nul 2>&1
powercfg -setactive 6f1b2c3d-0000-4000-8000-000000000001 >nul 2>&1
if errorlevel 1 (
    echo        Piano energetico non modificato
    goto salta_energia
)
powercfg -change -standby-timeout-ac 0
powercfg -change -hibernate-timeout-ac 0
powercfg -change -disk-timeout-ac 0
powercfg -change -monitor-timeout-ac 0
powercfg -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 100 >nul 2>&1
powercfg -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX 100 >nul 2>&1
:: tutti i core del processore sempre svegli e boost al massimo
powercfg -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR CPMINCORES 100 >nul 2>&1
powercfg -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR CPMAXCORES 100 >nul 2>&1
powercfg -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2 >nul 2>&1
powercfg -setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 >nul 2>&1
powercfg -setacvalueindex SCHEME_CURRENT SUB_PCIEXPRESS ASPM 0 >nul 2>&1
powercfg -setactive SCHEME_CURRENT
powercfg -h off >nul 2>&1
:salta_energia

echo [2/12] Scheda di rete: mai spenta per risparmio energia...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$k='HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'; $ids=(Get-NetAdapter -Physical -ErrorAction SilentlyContinue).InterfaceGuid; Get-ChildItem $k -ErrorAction SilentlyContinue | ForEach-Object { $p=Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue; if ($ids -contains $p.NetCfgInstanceId) { Set-ItemProperty $_.PSPath -Name PnPCapabilities -Value 24 -Type DWord; '       - ' + $p.DriverDesc } }"

echo [3/12] Data e ora: fuso orario Italia e sincronizzazione...
tzutil /s "W. Europe Standard Time" >nul 2>&1
sc config w32time start= auto >nul 2>&1
net start w32time >nul 2>&1
set "DOMINIO=False"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-CimInstance Win32_ComputerSystem).PartOfDomain"`) do set "DOMINIO=%%A"
if /i not "%DOMINIO%"=="True" w32tm /config /manualpeerlist:"time.windows.com,0x9 it.pool.ntp.org,0x9" /syncfromflags:manual /reliable:no /update >nul 2>&1
w32tm /resync /force >nul 2>&1

echo [4/12] Effetti grafici: prestazioni migliori...
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" /v VisualFXSetting /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKCU\Control Panel\Desktop" /v UserPreferencesMask /t REG_BINARY /d 9012038010000000 /f >nul 2>&1
reg add "HKCU\Control Panel\Desktop" /v MenuShowDelay /t REG_SZ /d 0 /f >nul 2>&1
reg add "HKCU\Control Panel\Desktop" /v FontSmoothing /t REG_SZ /d 2 /f >nul 2>&1
reg add "HKCU\Control Panel\Desktop\WindowMetrics" /v MinAnimate /t REG_SZ /d 0 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v EnableTransparency /t REG_DWORD /d 0 /f >nul 2>&1

echo [5/12] Servizi inutili per la cassa...
for %%S in (DiagTrack dmwappushservice SysMain WSearch MapsBroker RetailDemo WerSvc lfsvc Fax XblAuthManager XblGameSave XboxNetApiSvc XboxGipSvc) do (
    sc query %%S >nul 2>&1 && (
        sc stop %%S >nul 2>&1
        sc config %%S start= disabled >nul 2>&1
        echo        - %%S disattivato
    )
)

echo [6/12] Telemetria, app in background, Edge in background...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" /v AllowTelemetry /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy" /v LetAppsRunInBackground /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR" /v AllowGameDVR /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" /v DODownloadMode /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Edge" /v StartupBoostEnabled /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Edge" /v BackgroundModeEnabled /t REG_DWORD /d 0 /f >nul 2>&1
echo        Ottimizzazioni extra prese da AtlasOS e Chris Titus:
call :esegui_ps VELOCE

echo [7/12] Suggerimenti, pubblicita e schermata di blocco...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent" /v DisableWindowsConsumerFeatures /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent" /v DisableSoftLanding /t REG_DWORD /d 1 /f >nul 2>&1
for %%V in (SystemPaneSuggestionsEnabled SilentInstalledAppsEnabled SoftLandingEnabled RotatingLockScreenEnabled RotatingLockScreenOverlayEnabled SubscribedContent-338387Enabled SubscribedContent-338388Enabled SubscribedContent-338389Enabled SubscribedContent-353694Enabled SubscribedContent-353696Enabled SubscribedContent-310093Enabled) do (
    reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" /v %%V /t REG_DWORD /d 0 /f >nul 2>&1
)
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" /v ScoobeSystemSettingEnabled /t REG_DWORD /d 0 /f >nul 2>&1

echo [8/12] OneDrive e Teams non partono piu con Windows...
call :esegui_ps AVVIO

echo [9/12] Rimuovo app inutili (giochi, Xbox, notizie...)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$apps=@('*CandyCrush*','king.com.*','*Disney*','Microsoft.BingNews','Microsoft.BingWeather','Microsoft.GetHelp','Microsoft.Getstarted','Microsoft.MicrosoftSolitaireCollection','Microsoft.People','Microsoft.WindowsFeedbackHub','Microsoft.XboxApp','Microsoft.XboxGamingOverlay','Microsoft.XboxGameOverlay','Microsoft.Xbox.TCUI','Microsoft.GamingApp','Microsoft.ZuneMusic','Microsoft.ZuneVideo','Microsoft.MixedReality.Portal','Microsoft.Microsoft3DViewer','Microsoft.SkypeApp','Microsoft.WindowsMaps','Microsoft.MicrosoftOfficeHub','Microsoft.549981C3F5F10','Clipchamp.Clipchamp','MicrosoftTeams','MSTeams','Microsoft.Copilot','Microsoft.Windows.Ai.Copilot.Provider','Microsoft.OutlookForWindows','Microsoft.WindowsCommunicationsApps','Microsoft.YourPhone','Microsoft.Windows.DevHome','Microsoft.PowerAutomateDesktop','Microsoft.Todos','MicrosoftCorporationII.MicrosoftFamily','Microsoft.BingSearch','Microsoft.BingFinance','Microsoft.BingSports','Microsoft.MicrosoftJournal','Microsoft.Wallet','Microsoft.Messaging','Microsoft.OneConnect','Microsoft.Print3D','Microsoft.MSPaint','MicrosoftWindows.Client.WebExperience','*Spotify*','*Netflix*','*TikTok*','*Instagram*','*Facebook*','*Twitter*','*LinkedIn*','*AmazonVideo*','*PrimeVideo*','*Hulu*','*Roblox*','*HiddenCity*','*BubbleWitch*','*MarchofEmpires*','Microsoft.3DBuilder','Microsoft.BingFoodAndDrink','Microsoft.BingHealthAndFitness','Microsoft.BingTranslator','Microsoft.BingTravel','Microsoft.Windows.AIHub','Microsoft.PCManager','Microsoft.MicrosoftPCManager','Microsoft.MicrosoftPowerBIForWindows','Microsoft.NetworkSpeedTest','Microsoft.Office.Sway','*Duolingo*','*Flipboard*','*iHeartRadio*','*PandoraMedia*','*TuneInRadio*','*SlingTV*','*CaesarsSlots*','*COOKINGFEVER*','*FarmVille*','*Asphalt8*','*DisneyMagicKingdoms*','*NYTCrossword*','*PicsArt*','*PhotoshopExpress*','*AutodeskSketchBook*','*RoyalRevolt*','*CyberLinkMediaSuite*','*WinZipUniversal*','*DrawboardPDF*','*PhototasticCollage*','*PolarrPhotoEditor*','*LiveWallpaper*','*ActiproSoftware*','*ACGMediaPlayer*','*OneCalendar*','AD2F1837.myHP','AD2F1837.HPSupportAssistant','AD2F1837.HPJumpStarts','AD2F1837.HPWelcome','AD2F1837.HPRegistration','AD2F1837.HPPrivacySettings','AD2F1837.HPConnectedMusic','AD2F1837.HPConnectedPhotopoweredbySnapfish','AD2F1837.HPAIExperienceCenter','AD2F1837.HPQuickDrop','AD2F1837.HPWorkWell','AD2F1837.HPSureShieldAI','DellInc.DellSupportAssistforPCs','DellInc.DellDigitalDelivery','DellInc.DellMobileConnect','E046963F.LenovoCompanion','AcerIncorporated.AcerCareCenterS','AcerIncorporated.AcerRegistration','B9ECED6F.ASUSPCAssistant'); foreach ($a in $apps) { Get-AppxPackage -AllUsers -Name $a -ErrorAction SilentlyContinue | ForEach-Object { '       - ' + $_.Name; Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction SilentlyContinue }; Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object DisplayName -like $a | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null }"

echo [10/12] Pulizia file temporanei, cache aggiornamenti, cestino...
if "%PULIZIA_FATTA%"=="1" (echo        Gia fatta all'inizio) else (call :esegui_ps PULIZIA)

echo [11/12] Pulizia componenti di Windows...
set "FARE_DISM=SI"
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "$f='%LOGDIR%\ultima_pulizia_componenti.txt'; if ((Test-Path $f) -and ((Get-Item $f).LastWriteTime -gt (Get-Date).AddDays(-30))) { 'NO' } elseif (Get-ScheduledTask -TaskName 'Pulizia settimanale' -ErrorAction SilentlyContinue) { 'AUTO' } else { 'SI' }"`) do set "FARE_DISM=%%A"
if /i "%FARE_DISM%"=="NO" (
    set "TESTO_DISM=gia fatta negli ultimi 30 giorni"
    echo        Gia fatta negli ultimi 30 giorni: la salto
    goto ottimizza_disco
)
if /i "%FARE_DISM%"=="AUTO" (
    set "TESTO_DISM=la fa da sola la pulizia automatica"
    echo        La fa da sola la pulizia automatica di notte: la salto
    goto ottimizza_disco
)
echo        Da 5 a 30 minuti, attendere...
Dism.exe /Online /Cleanup-Image /StartComponentCleanup
set "ESITO_DISM=%errorlevel%"
set "TESTO_DISM=errore %ESITO_DISM%, non grave: riprova dopo il riavvio"
if "%ESITO_DISM%"=="0" set "TESTO_DISM=OK"
if "%ESITO_DISM%"=="3010" set "TESTO_DISM=OK, completa al prossimo riavvio"
if "%ESITO_DISM%"=="0" call :segna_dism
if "%ESITO_DISM%"=="3010" call :segna_dism
echo.
echo       Pulizia componenti: %TESTO_DISM%

:ottimizza_disco
echo.
echo [12/12] Ottimizzazione disco (SSD = TRIM, HDD = deframmentazione)...
defrag %SystemDrive% /O /U
set "ESITO_DEFRAG=%errorlevel%"
set "TESTO_DEFRAG=OK"
if not "%ESITO_DEFRAG%"=="0" set "TESTO_DEFRAG=errore %ESITO_DEFRAG%, non grave"
echo       Ottimizzazione disco: %TESTO_DEFRAG%

set "DOPO="
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "[math]::Round((Get-PSDrive C).Free/1GB,1)"`) do set "DOPO=%%A"
echo.
echo       Spazio libero su C:  prima %PRIMA% GB  -  dopo %DOPO% GB
>>"%LOG%" echo [%date% %time%] Ottimizzazione eseguita - spazio libero prima %PRIMA% GB, dopo %DOPO% GB - pulizia componenti: %TESTO_DISM% - disco: %TESTO_DEFRAG%
exit /b


:: ##################################################
::   CONTROLLO STATO
:: ##################################################
:mostra_stato
call :stato > "%TEMP%\stato_pc.txt" 2>&1
type "%TEMP%\stato_pc.txt"
type "%TEMP%\stato_pc.txt" >> "%LOG%"
move /y "%TEMP%\stato_pc.txt" "%LOGDIR%\ultimo_stato.txt" >nul 2>&1
echo.
echo       Log salvato in: %LOG%
exit /b

:stato
echo.
echo ==================================================
echo    STATO PC  %COMPUTERNAME%  -  %date% %time%
echo    Versione del file: %VERSIONE%
echo ==================================================
echo.
echo --- Spazio libero ---
powershell -NoProfile -Command "Get-PSDrive -PSProvider FileSystem | Where-Object Used -ne $null | ForEach-Object { '   ' + $_.Name + ':  libero ' + [math]::Round($_.Free/1GB,1) + ' GB su ' + [math]::Round(($_.Used+$_.Free)/1GB,1) + ' GB' }"
echo.
echo --- Salute disco (Healthy = OK, Warning/Unhealthy = da cambiare) ---
powershell -NoProfile -Command "Get-PhysicalDisk | ForEach-Object { '   ' + $_.FriendlyName + '  [' + $_.MediaType + ']  ' + $_.HealthStatus + '  ' + [math]::Round($_.Size/1GB) + ' GB' }"
echo.
echo --- Spegnimento automatico ---
powershell -NoProfile -Command "$t=Get-ScheduledTask -TaskName '%NOME_ATTIVITA%' -ErrorAction SilentlyContinue; if ($t) { '   Attivo - prossimo spegnimento: ' + ('{0:dd/MM/yyyy HH:mm}' -f ($t | Get-ScheduledTaskInfo).NextRunTime) } else { '   NON IMPOSTATO' }"
echo.
echo --- Windows Update (ora installazione) ---
powershell -NoProfile -Command "$v=(Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' -ErrorAction SilentlyContinue).ScheduledInstallTime; if ($v -ne $null) { '   Alle ' + $v + ':00' } else { '   Non impostato (predefinito Windows)' }"
echo.
echo --- IPv6 sulle schede di rete (False = disattivato) ---
powershell -NoProfile -Command "Get-NetAdapterBinding -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue | ForEach-Object { '   ' + $_.Name + ': ' + $_.Enabled }"
echo.
echo --- Risparmio energia ---
powercfg /getactivescheme
echo.
echo --- Ora del PC e sincronizzazione ---
powershell -NoProfile -Command "'   Ora attuale: ' + (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')"
for /f "delims=" %%A in ('w32tm /query /source 2^>nul') do echo    Fonte ora: %%A
echo.
echo --- Manutenzione database SQL ---
call :esegui_ps STATOSQL
echo.
echo --- Email: avvisi e report ---
call :esegui_ps STATOEMAIL
echo.
echo --- Pulizia automatica del disco ---
powershell -NoProfile -Command "$t=Get-ScheduledTask -TaskName 'Pulizia settimanale' -ErrorAction SilentlyContinue; if ($t) { '   Prossima: ' + ('{0:dd/MM/yyyy HH:mm}' -f ($t | Get-ScheduledTaskInfo).NextRunTime) } else { '   NON IMPOSTATA (opzione 1)' }; $f='%LOGDIR%\ultima_pulizia_componenti.txt'; if (Test-Path $f) { '   Pulizia componenti Windows: ultima il ' + (Get-Item $f).LastWriteTime.ToString('dd/MM/yyyy') + ' (si ripete ogni 30 giorni)' } else { '   Pulizia componenti Windows: mai fatta' }"
echo.
echo --- Antivirus e firewall ---
powershell -NoProfile -Command "$s=Get-MpComputerStatus -ErrorAction SilentlyContinue; if ($s) { '   Defender attivo: ' + $s.AntivirusEnabled + '   Tempo reale: ' + $s.RealTimeProtectionEnabled } else { '   Defender non attivo (forse altro antivirus)' }; Get-NetFirewallProfile -ErrorAction SilentlyContinue | ForEach-Object { '   Firewall ' + $_.Name + ': ' + $_.Enabled }; '   Regole Negozio nel firewall: ' + @(Get-NetFirewallRule -DisplayName 'Negozio - *' -ErrorAction SilentlyContinue).Count"
echo.
call :esegui_ps STATOEXTRA
echo.
echo --- Backup configurazione originale (per ripristino) ---
if exist "%BACKUP%\completato.txt" (type "%BACKUP%\completato.txt") else (echo    NON presente)
echo.
echo --- Windows e memoria RAM ---
powershell -NoProfile -Command "$o=Get-CimInstance Win32_OperatingSystem; '   ' + $o.Caption + '  build ' + $o.BuildNumber; '   RAM: ' + [math]::Round($o.TotalVisibleMemorySize/1MB,1) + ' GB totale, ' + [math]::Round($o.FreePhysicalMemory/1MB,1) + ' GB libera'"
echo.
exit /b


:: ##################################################
::   CONFERMA CHIUSURA PROGRAMMA DI CASSA
:: ##################################################
:conferma_cassa
if "%CASSA_OK%"=="1" exit /b
if "%AUTO%"=="1" (
    set "CASSA_OK=1"
    exit /b
)
echo.
echo    ATTENZIONE: prima chiudi il programma di cassa (TS Retail)
echo    e fai questa operazione solo a negozio chiuso.
echo.
choice /C SN /M "   Programma di cassa chiuso, continuare"
if errorlevel 2 (set "CASSA_OK=0") else (set "CASSA_OK=1")
exit /b


:: ##################################################
::   RIAVVIO
:: ##################################################
:chiedi_riavvio
echo.
if "%AUTO%"=="1" (
    echo    Modalita automatica: riavvio NON eseguito, riavvia quando puoi.
    exit /b
)
choice /C SN /M "   Riavviare il PC adesso"
if errorlevel 2 exit /b
>>"%LOG%" echo [%date% %time%] Riavvio dal programma di manutenzione
call :salva_schermo
set "SCHERMO_SALVATO=1"
shutdown /r /t 5
exit /b


:: ==================================================
::   CODICE POWERSHELL (usato dal menu)
::   COMUNE = funzioni usate da tutti gli altri blocchi
::   Non modificare le righe che iniziano con #INIZIO_ e #FINE_
:: ==================================================

#INIZIO_COMUNE
# Funzioni in comune: caricate automaticamente prima di ogni blocco
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$AUTO = ($env:AUTO -eq '1')
$NOMI_VER = @{ 12 = '2014'; 13 = '2016'; 14 = '2017'; 15 = '2019'; 16 = '2022'; 17 = '2025' }
$AVVIO_ON = [byte[]](2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
$AVVIO_OFF = [byte[]](3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

function Log($t) { if ($env:LOG) { Add-Content -LiteralPath $env:LOG -Value ('[' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + '] ' + ([string]$t).TrimEnd()) } }
function Chiedi($domanda, $predefinito) {
    if ($AUTO) { return $predefinito }
    $r = Read-Host ($domanda + ' (S/N)')
    return ($r -match '^[sSyY]')
}
function LiberoC { [math]::Round((Get-PSDrive C).Free / 1GB, 2) }
# grandezza vera dei settori del disco C (SQL accetta solo 512 e 4096)
function SettoreDisco {
    if ($env:SETTORE_FINTO) { return [int]$env:SETTORE_FINTO }
    $max = 0
    foreach ($r in @(& fsutil.exe fsinfo sectorinfo C: 2>$null)) { if ([string]$r -match 'PhysicalBytesPerSectorFor\w+\s*:\s*(\d+)') { if ([int]$Matches[1] -gt $max) { $max = [int]$Matches[1] } } }
    try { $d = Get-Partition -DriveLetter C -ErrorAction Stop | Get-Disk -ErrorAction Stop; $pd = Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.DeviceId -eq [string]$d.Number } | Select-Object -First 1; if ($pd -and [int]$pd.PhysicalSectorSize -gt $max) { $max = [int]$pd.PhysicalSectorSize } } catch { }
    $max
}
# Scarica un programma e controlla che sia firmato da chi deve (Microsoft, AnyDesk...)
function Scarica($url, $file, $firma) {
    if (-not $firma) { $firma = 'Microsoft' }
    $ProgressPreference = 'SilentlyContinue'
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
    Write-Host ('       Scarico ' + (Split-Path $file -Leaf) + ' ...')
    Remove-Item -LiteralPath $file -Force
    try { Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing -ErrorAction Stop } catch { Write-Host ('       ERRORE download (manca Internet?): ' + $_.Exception.Message); return $false }
    $sig = Get-AuthenticodeSignature -FilePath $file
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch $firma) {
        Write-Host ('       ERRORE: il file scaricato non e firmato da ' + $firma + ', lo elimino')
        Remove-Item -LiteralPath $file -Force
        return $false
    }
    return $true
}
function Avvia($exe, $argomenti, $cartella) {
    if (-not $cartella) { $cartella = $dl }
    $p = Start-Process -FilePath $exe -ArgumentList $argomenti -WorkingDirectory $cartella -Wait -PassThru -WindowStyle Hidden
    return $p.ExitCode
}
# Domande del PC nuovo (NUOVO_xxx nell ambiente = risposta gia data, per i test)
function ChiediTesto($domanda, $predefinito, $var) {
    $v = [Environment]::GetEnvironmentVariable($var)
    if ($v) { return $v.Trim() }
    $t = $domanda
    if ($predefinito) { $t += ' [INVIO = ' + $predefinito + ']' }
    $r = ([string](Read-Host $t)).Trim()
    if (-not $r) { $r = [string]$predefinito }
    $r
}
function ChiediPassword($domanda, $var) {
    $v = [Environment]::GetEnvironmentVariable($var)
    if ($v) { return $v }
    while ($true) {
        $a = Read-Host $domanda -AsSecureString
        $b = Read-Host '       Scrivila di nuovo' -AsSecureString
        $pa = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($a))
        $pb = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($b))
        if (-not $pa) { Write-Host '       La password non puo essere vuota'; continue }
        if ($pa -ne $pb) { Write-Host '       Le due password sono diverse, riprova'; continue }
        return $pa
    }
}
# Impostazioni SQL di un negozio che funziona: modello per i PC nuovi (niente password)
function LeggiProfiloSql {
    $i = @(Istanze) | Select-Object -First 1
    if (-not $i) { return $null }
    $p = [ordered]@{ Istanza = $i.Nome; Versione = $i.Versione; Lingua = 'it-IT'; Collation = ''; Misto = $true; Porta = ''; Negozio = (NomeNegozio); PC = $env:COMPUTERNAME; Data = (Get-Date -Format 'dd/MM/yyyy HH:mm') }
    try { $p.Lingua = [Globalization.CultureInfo]::GetCultureInfo($i.Lingua).Name } catch { }
    $cn = Connetti $i $true $true
    if ($cn) {
        try { $p.Collation = [string](SqlValore $cn "SELECT CONVERT(nvarchar(128), SERVERPROPERTY('Collation'))"); $p.Misto = ([int](SqlValore $cn "SELECT CONVERT(int, SERVERPROPERTY('IsIntegratedSecurityOnly'))") -eq 0) } catch { }
        $cn.Close()
    }
    $tcp = Get-ItemProperty ($i.Chiave + '\MSSQLServer\SuperSocketNetLib\Tcp\IPAll')
    if ($tcp) { $p.Porta = ([string]$tcp.TcpPort).Trim(); if (-not $p.Porta) { $p.Porta = 'dinamica ' + ([string]$tcp.TcpDynamicPorts).Trim() } }
    $p
}
# Windows sta installando aggiornamenti, o aspetta un riavvio per finirli: in quel caso non si tocca niente
function AggiornamentiOccupati {
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { return $true }
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { return $true }
    if (@(Get-Process -Name TiWorker, wusa, TrustedInstaller -ErrorAction SilentlyContinue).Count -gt 0) { return $true }
    return $false
}
# ---- Email: avvisi e report (account Gmail dei negozi) ----
function CartellaManutenzione { if ($env:LOGDIR) { return $env:LOGDIR }; if ($PSScriptRoot) { return $PSScriptRoot }; return 'C:\Manutenzione' }
function LeggiEmail {
    $d = CartellaManutenzione
    $j = Join-Path $d 'email.json'
    $p = Join-Path $d 'email.dat'
    if (-not (Test-Path -LiteralPath $j) -or -not (Test-Path -LiteralPath $p)) { return $null }
    try {
        Add-Type -AssemblyName System.Security
        $c = Get-Content -LiteralPath $j -Raw | ConvertFrom-Json
        $b = [Convert]::FromBase64String(([string](Get-Content -LiteralPath $p -Raw)).Trim())
        $pw = [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect($b, $null, [Security.Cryptography.DataProtectionScope]::LocalMachine))
        if (-not $c.Account -or -not $pw) { return $null }
        return [pscustomobject]@{ Account = [string]$c.Account; Avvisi = [string]$c.Avvisi; Negozio = [string]$c.Negozio; Password = $pw }
    } catch { return $null }
}
function SalvaEmail($account, $avvisi, $negozio, $password) {
    $d = CartellaManutenzione
    if ($password) {
        Add-Type -AssemblyName System.Security
        # Password cifrata: si puo leggere solo su questo PC
        $b = [Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($password), $null, [Security.Cryptography.DataProtectionScope]::LocalMachine)
        $p = Join-Path $d 'email.dat'
        Set-Content -LiteralPath $p -Value ([Convert]::ToBase64String($b)) -Encoding ASCII
        & icacls.exe $p /inheritance:r /grant:r '*S-1-5-32-544:F' '*S-1-5-18:F' 2>&1 | Out-Null
    }
    [pscustomobject]@{ Account = $account; Avvisi = $avvisi; Negozio = $negozio } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $d 'email.json') -Encoding UTF8
}
function InviaEmail($cfg, $a, $oggetto, $testo, $allegato, $tentativi) {
    if (-not $tentativi) { $tentativi = 1 }
    for ($t = 1; $t -le $tentativi; $t++) {
        $m = $null; $s = $null
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $m = New-Object System.Net.Mail.MailMessage
            $m.From = New-Object System.Net.Mail.MailAddress($cfg.Account, ('PC ' + $cfg.Negozio))
            $m.To.Add($a)
            $m.Subject = $oggetto
            $m.SubjectEncoding = [Text.Encoding]::UTF8
            $m.Body = $testo
            $m.BodyEncoding = [Text.Encoding]::UTF8
            $m.BodyTransferEncoding = [System.Net.Mime.TransferEncoding]::Base64
            foreach ($x in @($allegato)) { if ($x -and (Test-Path -LiteralPath $x)) { $m.Attachments.Add((New-Object System.Net.Mail.Attachment($x))) } }
            $s = New-Object System.Net.Mail.SmtpClient('smtp.gmail.com', 587)
            $s.EnableSsl = $true
            $s.Timeout = 60000
            $s.Credentials = New-Object System.Net.NetworkCredential($cfg.Account, $cfg.Password)
            $s.Send($m)
            $script:ErroreEmail = ''
            return $true
        } catch {
            $e = $_.Exception; $msg = $e.Message
            while ($e.InnerException) { $e = $e.InnerException; $msg += ' / ' + $e.Message }
            $script:ErroreEmail = $msg
            if ($t -lt $tentativi) { Start-Sleep -Seconds 120 } else { $script:ErroreEmail = (MotivoSmtp $cfg) + '   [' + $msg + ']' }
        } finally {
            if ($m) { $m.Dispose() }
            if ($s) { $s.Dispose() }
        }
    }
    return $false
}
# Se l'invio fallisce, rifa i primi passi a mano per capire il motivo vero
# (SmtpClient di .NET dice solo "connessione chiusa" anche quando la password e sbagliata)
function MotivoSmtp($cfg) {
    $tc = $null
    try {
        $tc = New-Object System.Net.Sockets.TcpClient
        $ar = $tc.BeginConnect('smtp.gmail.com', 587, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne(15000) -or -not $tc.Connected) { return 'il PC non raggiunge smtp.gmail.com sulla porta 587 (internet, firewall o VPN)' }
        $tc.EndConnect($ar)
        $tc.ReceiveTimeout = 15000
        $ns = $tc.GetStream()
        $r = New-Object System.IO.StreamReader($ns); $w = New-Object System.IO.StreamWriter($ns); $w.NewLine = "`r`n"; $w.AutoFlush = $true
        function Risposta($rd) { $l = ''; do { $l = $rd.ReadLine() } while ($l -and $l.Length -ge 4 -and $l[3] -eq '-'); return [string]$l }
        [void](Risposta $r)
        $w.WriteLine('EHLO negozio'); [void](Risposta $r)
        $w.WriteLine('STARTTLS'); $x = Risposta $r
        if ($x -notmatch '^220') { return ('Gmail non accetta la connessione sicura: ' + $x) }
        $ssl = New-Object System.Net.Security.SslStream($ns, $false)
        try { $ssl.AuthenticateAsClient('smtp.gmail.com', $null, [System.Security.Authentication.SslProtocols]::Tls12, $false) } catch { return 'connessione sicura (TLS 1.2) non riuscita: controlla data e ora del PC' }
        $r = New-Object System.IO.StreamReader($ssl); $w = New-Object System.IO.StreamWriter($ssl); $w.NewLine = "`r`n"; $w.AutoFlush = $true
        $w.WriteLine('EHLO negozio'); [void](Risposta $r)
        $w.WriteLine('AUTH LOGIN'); [void](Risposta $r)
        $w.WriteLine([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($cfg.Account))); [void](Risposta $r)
        $w.WriteLine([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($cfg.Password))); $x = Risposta $r
        $w.WriteLine('QUIT')
        if ($x -match '^235') { return 'password OK, ma l invio non e riuscito' }
        if ($x -match '^535') { return 'Gmail non accetta la password per le app (sbagliata o cancellata) o la verifica in due passaggi non e attiva' }
        if ($x -match '^534') { return 'Gmail chiede di confermare l accesso: entra in Gmail dal browser e controlla gli avvisi di sicurezza' }
        return ('risposta di Gmail: ' + $x)
    } catch { return ('il PC non riesce a parlare con smtp.gmail.com: ' + $_.Exception.Message) }
    finally { if ($tc) { $tc.Close() } }
}
# Risultato della diagnosi rallentamenti (opzione 4 e email alla fine della diagnosi)
function RapportoDiagnosi($finale) {
    Write-Host ''
    Write-Host '--- Diagnosi rallentamenti ---'
    $t = @(Get-ScheduledTask -TaskName 'Diagnosi PC', 'Diagnosi PC riprendi' | Where-Object { $_.State -eq 'Running' }) | Select-Object -First 1
    if (-not $finale -and $t) { Write-Host '   Diagnosi IN CORSO - si ferma da sola alle 22:00 e manda il risultato per email' }
    $f = Get-ChildItem -LiteralPath (CartellaManutenzione) -Filter ('diagnosi_' + $env:COMPUTERNAME + '_*.csv') | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $f) {
        Write-Host '   Nessuna diagnosi trovata: avviala con l opzione 4'
    } else {
        $d = @(Import-Csv -LiteralPath $f.FullName -Delimiter ';')
        $tot = $d.Count
        if ($tot -lt 2) {
            Write-Host '   Dati ancora insufficienti, riprova tra qualche minuto'
        } else {
            $cpu = @($d | ForEach-Object { [int]$_.CPU })
            $ram = @($d | ForEach-Object { [int]$_.RAMliberaMB })
            $ms = @($d | ForEach-Object { [int]$_.DiscoMs })
            $mC = $cpu | Measure-Object -Average -Maximum
            $mM = $ms | Measure-Object -Average -Maximum
            $cC = @($d | Where-Object { $_.Critico -like '*CPU*' }).Count
            $cR = @($d | Where-Object { $_.Critico -like '*RAM*' }).Count
            $cD = @($d | Where-Object { $_.Critico -like '*DISCO*' }).Count
            Write-Host ('   File: ' + $f.Name)
            Write-Host ('   Periodo: ' + $d[0].Ora + '  ->  ' + $d[-1].Ora + '   (' + $tot + ' minuti registrati)')
            Write-Host ''
            $senza = ($mC.Maximum -eq 0 -and @($d | Where-Object { $_.TopProcesso }).Count -eq 0)
            if ($senza) { Write-Host '   CPU:    NON MISURATA (i contatori delle prestazioni di Windows non funzionavano)' }
            else { Write-Host ('   CPU:    media ' + [int]$mC.Average + '%,  massimo ' + $mC.Maximum + '%      minuti oltre 90%: ' + $cC) }
            Write-Host ('   RAM:    libera minima ' + ($ram | Measure-Object -Minimum).Minimum + ' MB                minuti sotto 10%: ' + $cR)
            if ($senza) { Write-Host '   DISCO:  NON MISURATO (stesso motivo)' }
            else { Write-Host ('   DISCO:  risposta media ' + [int]$mM.Average + ' ms,  massimo ' + $mM.Maximum + ' ms   minuti lento/pieno: ' + $cD) }
            $crit = @($d | Where-Object { $_.Critico })
            Write-Host ''
            Write-Host ('   Momenti critici: ' + $crit.Count + ' minuti')
            $crit | Select-Object -Last 15 | ForEach-Object { Write-Host ('     ' + $_.Ora + '  ' + $_.Critico + '   -> ' + $_.TopCPU) }
            if ($crit.Count -gt 0) {
                Write-Host ''
                Write-Host '   Programmi piu pesanti nei momenti critici:'
                $crit | Group-Object TopProcesso | Sort-Object Count -Descending | Select-Object -First 5 | ForEach-Object { Write-Host ('     ' + $_.Name + ': ' + $_.Count + ' volte') }
            }
            Write-Host ''
            Write-Host '   VERDETTO:'
            $soglia = [math]::Max(3, [int]($tot * 0.03))
            $v = $false
            if ($cD -ge $soglia) { Write-Host '     - DISCO lento: e la causa piu probabile dei blocchi. Soluzione: SSD.'; $v = $true }
            if ($cR -ge $soglia) { Write-Host '     - RAM insufficiente: aggiungere RAM (almeno 8 GB).'; $v = $true }
            if ($cC -ge $soglia) { Write-Host '     - PROCESSORE al limite: guarda i programmi qui sopra.'; $v = $true }
            if ($senza) { Write-Host '     - CPU e disco NON MISURATI: i contatori delle prestazioni di Windows non funzionavano. Il controllo di ogni notte prova a ripararli da solo: rifai la diagnosi (opzione 4) tra un giorno. Solo la RAM e misurata.'; $v = $true }
            if (-not $v) { Write-Host '     - Risorse del PC OK. Se la cassa si blocca, la causa e probabilmente rete, stampante o il programma stesso.' }
            $pb = @(LeggiProblemi $f.CreationTime)
            if ($pb.Count) { Write-Host ''; Write-Host '   Problemi della cassa registrati nello stesso periodo:'; foreach ($x in @(@(RiassuntoProblemi $pb) + @(RigheAttese $f.CreationTime))) { Write-Host ('     ' + $x) } }
        }
    }

    Write-Host ''
    Write-Host '--- Errori SQL Server (circa ultima settimana) ---'
    $istanze = @(Istanze)
    if ($istanze.Count -eq 0) { Write-Host '   Nessun SQL Server trovato' }
    foreach ($ist in $istanze) {
        $par = Get-ItemProperty ($ist.Chiave + '\MSSQLServer\Parameters')
        $arg = $null
        if ($par) { $arg = $par.PSObject.Properties | Where-Object { $_.Name -like 'SQLArg*' -and ([string]$_.Value) -like '-e*' } | Select-Object -First 1 }
        if (-not $arg) { Write-Host ('   ' + $ist.Nome + ': file ERRORLOG non trovato'); continue }
        $dirLog = Split-Path (([string]$arg.Value).Substring(2)) -Parent
        $righe = @(Get-ChildItem -LiteralPath $dirLog -Filter 'ERRORLOG*' | ForEach-Object { Get-Content -LiteralPath $_.FullName })
        $lenti = @($righe | Where-Object { $_ -match '(Error|Errore): 833\b' })
        $guasti = @($righe | Where-Object { $_ -match '(Error|Errore): 82[345]\b' })
        Write-Host ('   ' + $ist.Nome + ':  disco troppo lento (errore 833): ' + $lenti.Count + ' volte    errori disco (823/824/825): ' + $guasti.Count)
        if ($lenti.Count -gt 0) { Write-Host ('     ultimo: ' + $lenti[-1].Substring(0, [math]::Min(22, $lenti[-1].Length)) + '  -> il disco non regge: consigliato SSD') }
        if ($guasti.Count -gt 0) { Write-Host '     ATTENZIONE: errori di lettura/scrittura del disco - controlla il disco e fai subito un backup!' }
        if ($lenti.Count -eq 0 -and $guasti.Count -eq 0) { Write-Host '     Nessun problema di disco segnalato da SQL' }
    }
}
# Avviso per email: lo stesso problema al massimo una volta ogni 7 giorni
function Avviso($chiave, $testo, $giorni = 6.5) {
    $cfg = LeggiEmail
    if (-not $cfg -or -not $cfg.Avvisi) { return }
    $f = Join-Path (CartellaManutenzione) 'avvisi_inviati.txt'
    $oggi = Get-Date
    if (Test-Path -LiteralPath $f) {
        foreach ($r in @(Get-Content -LiteralPath $f)) {
            $p = $r -split '\|', 2
            $d = [datetime]::MinValue
            if ($p.Count -eq 2 -and $p[1] -eq $chiave -and [datetime]::TryParseExact($p[0], 'yyyy-MM-dd', $null, [Globalization.DateTimeStyles]::None, [ref]$d) -and ($oggi - $d).TotalDays -lt $giorni) { return }
        }
    }
    $a = "`r`n"
    $ogg = '[ATTENZIONE] ' + $cfg.Negozio + ' - ' + $env:COMPUTERNAME + ' - ' + $chiave
    $corpo = $testo + $a + $a + 'Negozio: ' + $cfg.Negozio + $a + 'PC: ' + $env:COMPUTERNAME + $a + 'Data: ' + $oggi.ToString('dd/MM/yyyy HH:mm') + $a + $a + $(if ($giorni -lt 2) { 'Se il problema resta, questo avviso si ripete il giorno dopo.' } else { 'Se il problema resta, questo avviso si ripete dopo 7 giorni.' })
    if (InviaEmail $cfg $cfg.Avvisi $ogg $corpo $null 3) { Add-Content -LiteralPath $f -Value ($oggi.ToString('yyyy-MM-dd') + '|' + $chiave); Log ('Email di avviso inviata: ' + $chiave) }
    else { Log ('Email di avviso NON inviata (' + $script:ErroreEmail + '): ' + $chiave) }
}
# Ogni notte: i problemi della cassa dall ultima volta. Se lo script Google e aggiornato li manda li (un riepilogo unico di tutti i negozi),
# se no manda una email da questo PC. Se non c e stato niente, non manda niente
function RiepilogoProblemi {
    $fu = Join-Path (CartellaManutenzione) 'blocchi\ultimo_riepilogo.txt'
    $a = Get-Date; $da = $a.AddDays(-1)
    if (Test-Path -LiteralPath $fu) { try { $x = [datetime]::ParseExact(([string](Get-Content -LiteralPath $fu -TotalCount 1)).Trim(), 'yyyy-MM-dd HH:mm:ss', $null); $da = $(if ($x -gt $a.AddDays(-7)) { $x } else { $a.AddDays(-7) }) } catch { } }
    # sul PC con il database: casse che si bloccano a vicenda, errori e richieste lente visti da SQL
    foreach ($i in @(Istanze)) {
        $cn = Connetti $i $false $false; if (-not $cn) { continue }
        try {
            foreach ($g in @((LeggiProblemiSql $cn $da $a) | Group-Object { $_.Tipo + '|' + $(if ($_.Tipo -eq 'BLOCCO TRA CASSE') { $_.Quando } else { $_.Testo -replace '\d+', '#' }) } | Select-Object -First 30)) {
                $p = $g.Group[0]; $t = $p.Testo; if ($g.Count -gt 1) { $t += ' (' + $g.Count + ' volte)' }
                ScriviProblema $p.Quando $p.Tipo ($g.Group | Measure-Object Sec -Maximum).Maximum 'DATABASE' $t ''
            }
        } catch { Log ('Problemi SQL non leggibili: ' + $_.Exception.Message) }
        $cn.Close()
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $fu) | Out-Null
    Set-Content -LiteralPath $fu -Value $a.ToString('yyyy-MM-dd HH:mm:ss') -Encoding ASCII
    $seri = @(LeggiProblemi $da $a | Sort-Object Quando)
    if ($seri.Count -eq 0) { Log 'Problemi della cassa: nessuno'; return }
    Log ('Problemi della cassa dall ultimo riepilogo: ' + $seri.Count)
    if (LeggiGoogle) {
        $ok = $true
        if (-not (Test-Path -LiteralPath (Join-Path (Split-Path $fu) 'senza_attesa.txt'))) { Start-Sleep -Seconds (Get-Random -Minimum 0 -Maximum 480) }   # ogni PC in un momento diverso (il file serve solo per i test)
        for ($n = 0; $n -lt [math]::Min($seri.Count, 60) -and $ok; $n += 6) {
            $righe = @($seri | Select-Object -Skip $n -First 6 | ForEach-Object { $te = $_.Testo; if ($te.Length -gt 260) { $k = $te.IndexOf('Era nella funzione'); $co = $(if ($k -gt 0 -and $te.Length - $k -lt 180) { $te.Substring($k) } else { '' }); $te = $te.Substring(0, 256 - $co.Length) + '... ' + $co }; , @($_.Quando.ToString('yyyy-MM-dd HH:mm:ss'), $_.Tipo, [string]$_.Sec, $_.Colpa, $te, $_.Cartella) })
            # di notte chiamano tutti i PC insieme: se Google fa aspettare riprovo, se lo script e vecchio no
            for ($k = 0; $k -lt 4; $k++) {
                $q = ChiamaGoogle (@{ tipo = 'problemi'; pc = $env:COMPUTERNAME; negozio = (NomeNegozio); dati = (ConvertTo-Json -InputObject $righe -Compress -Depth 3) }) 60
                $ok = [bool]($q -and $q.Trim().StartsWith('OK'))
                if ($ok -or ($q -and $q.Trim().StartsWith('ERRORE'))) { break }
                Start-Sleep -Seconds (Get-Random -Minimum 10 -Maximum 60)
            }
        }
        if ($ok) { Log 'Problemi della cassa mandati a Google (riepilogo unico dei negozi)'; return }
    }
    $cfg = LeggiEmail
    if (-not $cfg -or -not $cfg.Avvisi) { return }
    $nl = "`r`n"
    $corpo = 'Problemi della cassa registrati dal ' + $da.ToString('dd/MM HH:mm') + ' al ' + $a.ToString('dd/MM HH:mm') + ' - negozio ' + $cfg.Negozio + ', PC ' + $env:COMPUTERNAME + $nl + $nl + ((@(RiassuntoProblemi $seri) + @(RigheAttese $da $a)) -join $nl) + $nl + $nl + 'Elenco (tra [ ] la causa probabile):' + $nl +
        (@($seri | Select-Object -First 60 | ForEach-Object { '  ' + (RigaProblema $_) }) -join $nl) + $nl + $nl + 'Rapporti completi con le foto: sul PC, opzione 4 poi 4 (file zip per l assistenza) oppure C:\Manutenzione\blocchi'
    if (InviaEmail $cfg $cfg.Avvisi ('[CASSA] ' + $cfg.Negozio + ' - ' + $env:COMPUTERNAME + ' - problemi registrati: ' + $seri.Count) $corpo $null 2) { Log 'Riepilogo dei problemi della cassa inviato' } else { Log ('Riepilogo dei problemi della cassa NON inviato: ' + $script:ErroreEmail) }
}
# Spazio usato dai database rispetto al limite di SQL Express
function DatabaseSpazio {
    foreach ($i in @(Istanze)) {
        $limite = 0
        if ($i.Edizione -like '*Express*') { if ($i.Mag -ge 17) { $limite = 51200 } else { $limite = 10240 } }
        $dati = @()
        $cn = Connetti $i $false $true
        if ($cn) {
            try { foreach ($r in (SqlRighe $cn 'SELECT DB_NAME(database_id), SUM(CAST(size AS bigint)) * 8 / 1024 FROM sys.master_files WHERE type = 0 AND database_id > 4 GROUP BY database_id ORDER BY 1')) { $dati += [pscustomobject]@{ Nome = [string]$r[0]; MB = [int64]$r[1]; Perc = 0 } } } catch { }
            $cn.Close()
        }
        if ($dati.Count -eq 0 -and $i.DataRoot) {
            $sist = @('master', 'mastlog', 'model', 'modellog', 'msdbdata', 'msdblog', 'tempdb', 'templog', 'mssqlsystemresource')
            $file = @(Get-ChildItem -LiteralPath (Join-Path $i.DataRoot 'DATA') -File | Where-Object { $_.Extension -in '.mdf', '.ndf' -and $sist -notcontains $_.BaseName.ToLower() -and $_.BaseName -notlike 'tempdb*' })
            foreach ($g in ($file | Group-Object { $_.BaseName -replace '(_Data|_dat)$', '' })) { $dati += [pscustomobject]@{ Nome = $g.Name; MB = [int64](($g.Group | Measure-Object Length -Sum).Sum / 1MB); Perc = 0 } }
        }
        if ($limite -gt 0) { foreach ($x in $dati) { $x.Perc = [math]::Round($x.MB / $limite * 100) } }
        [pscustomobject]@{ Istanza = $i; Limite = $limite; Database = $dati }
    }
}
# Problemi da segnalare (usato dal controllo giornaliero e dal report)
function Controlli {
    $p = @()
    foreach ($k in @(Get-PhysicalDisk)) {
        if ($k.HealthStatus -and [string]$k.HealthStatus -ne 'Healthy') { $p += [pscustomobject]@{ Chiave = 'Disco da controllare'; Testo = ('Il disco ' + $k.FriendlyName + ' risulta ' + $k.HealthStatus + '. Fai subito una copia dei dati e valuta di cambiarlo.') } }
        if ([string]$k.BusType -eq 'USB') { continue }
        $rc = $k | Get-StorageReliabilityCounter
        if ($rc) {
            if ($rc.Wear -ge 80 -and $rc.Wear -le 100) { $p += [pscustomobject]@{ Chiave = 'Disco consumato'; Testo = ('Il disco ' + $k.FriendlyName + ' e consumato al ' + $rc.Wear + '%. Funziona ancora, ma conviene programmare la sostituzione prima che si rompa.') } }
            if ($rc.Temperature -ge 75 -and $rc.Temperature -le 120) { $p += [pscustomobject]@{ Chiave = 'Disco troppo caldo'; Testo = ('Il disco ' + $k.FriendlyName + ' e a ' + $rc.Temperature + ' gradi. Controlla che il PC non sia chiuso in un mobile senza aria e che le ventole girino.') } }
        }
    }
    $c = Get-PSDrive C
    if ($c -and ($c.Used + $c.Free) -gt 0) {
        $q = $c.Free / ($c.Used + $c.Free)
        if ($q -lt 0.10) { $p += [pscustomobject]@{ Chiave = 'Spazio su C quasi finito'; Testo = ('Su C: restano ' + [math]::Round($c.Free / 1GB, 1) + ' GB liberi (' + [math]::Round($q * 100) + '%). Fai la pulizia (opzione 8, poi 1).') } }
    }
    foreach ($x in @(DatabaseSpazio)) {
        foreach ($d in @($x.Database)) {
            if ($x.Limite -gt 0 -and $d.Perc -ge 80) { $p += [pscustomobject]@{ Chiave = 'Database quasi pieno'; Testo = ('Il database ' + $d.Nome + ' usa ' + $d.MB + ' MB, il ' + $d.Perc + '% del limite di SQL Express (' + ($x.Limite / 1024) + ' GB). Al 100% la cassa non salva piu: aggiorna SQL (opzione 6, poi 2) o chiedi a TeamSystem.') } }
        }
    }
    foreach ($i in @(Istanze)) {
        $cn = Connetti $i $false $true
        if (-not $cn) { continue }
        try {
            foreach ($r in (SqlRighe $cn ("SELECT d.name, d.log_reuse_wait_desc, SUM(CAST(f.size AS bigint)) * 8 / 1024 FROM sys.databases d JOIN sys.master_files f ON f.database_id = d.database_id AND f.type = 1 " +
                "WHERE d.database_id > 4 GROUP BY d.name, d.log_reuse_wait_desc"))) {
                if ([int64]$r[2] -ge 2048 -and [string]$r[1] -eq 'LOG_BACKUP') { $p += [pscustomobject]@{ Chiave = 'Log SQL troppo grande'; Testo = ('Il file di log del database ' + $r[0] + ' e di ' + [math]::Round([int64]$r[2] / 1024, 1) + ' GB e continua a crescere perche il database e in modalita FULL senza backup del log. Per la cassa non e urgente, ma riempie il disco: chiedi a TeamSystem se si puo passare a SIMPLE.') } }
            }
        } catch { }
        $cn.Close()
    }
    $st = Get-MpComputerStatus
    if ($st) {
        $altri = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct | Where-Object { $_.displayName -notmatch 'Defender' })
        if (-not $st.RealTimeProtectionEnabled -and $altri.Count -eq 0) { $p += [pscustomobject]@{ Chiave = 'Antivirus spento'; Testo = 'La protezione in tempo reale di Defender e spenta e non c e un altro antivirus. Riattivala (opzione 9, poi 3).' } }
        $v = @(Get-MpThreatDetection | Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddDays(-2) })
        if ($v.Count -gt 0) {
            $nomi = @(Get-MpThreat | Where-Object { @($v | ForEach-Object { $_.ThreatID }) -contains $_.ThreatID } | ForEach-Object { $_.ThreatName }) -join ', '
            $p += [pscustomobject]@{ Chiave = 'Virus trovato'; Testo = ('Defender ha trovato ' + $v.Count + ' minacce negli ultimi 2 giorni: ' + $nomi + '. Controlla in Sicurezza di Windows.') }
        }
    }
    $p
}
# Ultimi giorni: spegnimenti improvvisi (corrente, presa staccata, blocco) e chiusure per errore di TS Retail
function SpegnimentiImprovvisi($giorni) {
    @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 6008; StartTime = (Get-Date).AddDays(-$giorni) }).Count
}
function CrashCassa($giorni) {
    $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1026; StartTime = (Get-Date).AddDays(-$giorni) })
    @($ev | Where-Object { ((@($_.Properties | ForEach-Object { [string]$_.Value }) -join ' ') + ' ' + [string]$_.Message) -match 'RunPortal|TSDesktopPortal' })
}
# AnyDesk: se il servizio e fermo lo fa ripartire (se e disattivato avvisa soltanto)
function ControllaAccessoRemoto {
    $nomi = 'AnyDesk*'
    if ($env:SERVIZIO_ACCESSO_REMOTO) { $nomi = $env:SERVIZIO_ACCESSO_REMOTO }
    foreach ($s in @(Get-Service -Name $nomi)) {
        if ($s.Status -eq 'Running') { continue }
        if ([string]$s.StartType -eq 'Disabled') {
            [pscustomobject]@{ Chiave = 'AnyDesk disattivato'; Testo = ('Il servizio ' + $s.Name + ' e disattivato: da remoto non si entra nel PC. Non lo riattivo da solo: se non l hai spento tu, riattivalo da Servizi (services.msc).') }
            continue
        }
        try { Start-Service -Name $s.Name -ErrorAction Stop } catch { }
        Start-Sleep 3
        $s.Refresh()
        if ($s.Status -eq 'Running') { [pscustomobject]@{ Chiave = 'AnyDesk ripartito'; Testo = ('Il servizio ' + $s.Name + ' era fermo e l ho fatto ripartire. Se succede spesso, reinstalla o aggiorna AnyDesk.') } }
        else { [pscustomobject]@{ Chiave = 'AnyDesk fermo'; Testo = ('Il servizio ' + $s.Name + ' e fermo e non riparte: da remoto non si entra nel PC. Serve qualcuno in negozio per riavviare il PC.') } }
    }
}
# Riparazione dei file di Windows: DISM ripara la copia di riserva, poi SFC ripara i file. Il risultato si legge da CBS.log (sempre in inglese)
function RigheSfc($da) {
    $f = Join-Path $env:windir 'Logs\CBS\CBS.log'
    if ($env:CBS_LOG) { $f = $env:CBS_LOG }
    $out = New-Object System.Collections.ArrayList
    try {
        $s = New-Object System.IO.FileStream($f, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $r = New-Object System.IO.StreamReader($s)
        while ($null -ne ($l = $r.ReadLine())) {
            if ($l.Length -ge 19 -and $l.Contains('[SR]')) {
                $t = [datetime]::MinValue
                if ([datetime]::TryParseExact($l.Substring(0, 19), 'yyyy-MM-dd HH:mm:ss', $null, [Globalization.DateTimeStyles]::None, [ref]$t) -and $t -ge $da) { [void]$out.Add($l) }
            }
        }
        $r.Close()
    } catch { }
    return , ($out.ToArray())
}
function EsitoRiparazione($da, $codiceDism) {
    $sr = RigheSfc $da
    $nonRip = @($sr | Where-Object { $_ -match 'Cannot repair member file|Could not reproject corrupted file' }).Count
    $rip = @($sr | Where-Object { $_ -match 'Repairing corrupted file|Repairing file .+ from store' }).Count
    $ok = $true
    if ($sr.Count -eq 0) { $txt = 'SFC non ha finito (forse c e un riavvio in attesa: riavvia il PC e riprova con l opzione 5)' }
    elseif ($nonRip -gt 0) { $ok = $false; $txt = ([string]$nonRip + ' file di Windows danneggiati che SFC non riesce a riparare. Riprova con l opzione 5 dopo un riavvio; se resta, il disco potrebbe avere problemi.') }
    elseif ($rip -gt 0) { $txt = 'riparati ' + $rip + ' file di Windows danneggiati (consigliato un riavvio)' }
    else { $txt = 'nessun file di Windows danneggiato' }
    if ($codiceDism -eq 0 -or $codiceDism -eq 3010) { $txt += ', DISM OK' } else { $txt += ', DISM errore ' + $codiceDism + ' (di solito manca internet, non grave)' }
    $f = Join-Path (CartellaManutenzione) 'ultima_riparazione.txt'
    Set-Content -LiteralPath $f -Value ((Get-Date -Format 'dd/MM/yyyy HH:mm') + '|' + $(if ($ok) { 'OK' } else { 'PROBLEMA' }) + '|' + $txt)
    Log ('Riparazione Windows (DISM + SFC): ' + $txt)
    [pscustomobject]@{ Ok = $ok; Testo = $txt }
}
function UltimaRiparazione {
    $f = Join-Path (CartellaManutenzione) 'ultima_riparazione.txt'
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    $p = ([string](Get-Content -LiteralPath $f -TotalCount 1)) -split '\|', 3
    if ($p.Count -lt 3) { return $null }
    [pscustomobject]@{ Data = $p[0]; Ok = ($p[1] -eq 'OK'); Testo = $p[2]; Recente = ((Get-Item -LiteralPath $f).LastWriteTime -gt (Get-Date).AddDays(-14)) }
}
# Ora del PC: servizio Ora di Windows acceso e ora giusta (serve per scontrini e documenti)
function ScartoOra {
    $out = @(& w32tm.exe /stripchart /computer:time.windows.com /samples:1 /dataonly 2>$null)
    foreach ($l in $out) { if ([string]$l -match ',\s*([+-]?\d+[\.,]\d+)s') { return [math]::Abs([double]($matches[1] -replace ',', '.')) } }
    $null
}
function ControllaOra {
    $s = Get-Service -Name W32Time
    if (-not $s) { return }
    if ($s.Status -ne 'Running') {
        if ([string]$s.StartType -eq 'Disabled') { [pscustomobject]@{ Chiave = 'Ora del PC'; Testo = 'Il servizio Ora di Windows (W32Time) e disattivato: l ora del PC non si aggiorna da sola. Lancia FAI TUTTO (opzione 1).' }; return }
        try { Start-Service -Name W32Time -ErrorAction Stop } catch { }
        Start-Sleep 3
        $s.Refresh()
        if ($s.Status -ne 'Running') { [pscustomobject]@{ Chiave = 'Ora del PC'; Testo = 'Il servizio Ora di Windows (W32Time) e fermo e non riparte: l ora del PC non si aggiorna da sola.' }; return }
        Log 'Controllo giornaliero: il servizio Ora di Windows era fermo, fatto ripartire'
    }
    & w32tm.exe /resync /nowait 2>$null | Out-Null
    $sec = ScartoOra
    $soglia = 120
    if ($env:ORA_SOGLIA_SEC) { $soglia = [double]$env:ORA_SOGLIA_SEC }
    if ($null -ne $sec -and $sec -gt $soglia) {
        & w32tm.exe /resync /force 2>$null | Out-Null
        [pscustomobject]@{ Chiave = 'Ora del PC sbagliata'; Testo = ('L ora del PC era sbagliata di ' + [math]::Round($sec) + ' secondi. Ho provato a correggerla da sola; controlla anche l ora della stampante fiscale.') }
    }
}
# Dispositivi in rete del negozio: elenco in dispositivi.txt, una riga "nome|IP" oppure "nome|IP|porta"
function LeggiDispositivi {
    $f = Join-Path (CartellaManutenzione) 'dispositivi.txt'
    if (-not (Test-Path -LiteralPath $f)) { return }
    foreach ($r in @(Get-Content -LiteralPath $f)) {
        $p = @(([string]$r) -split '\|')
        if ($p.Count -ge 2 -and $p[0].Trim() -and $p[1].Trim()) {
            $porta = ''
            if ($p.Count -ge 3) { $porta = $p[2].Trim() }
            [pscustomobject]@{ Nome = $p[0].Trim(); Ip = $p[1].Trim(); Porta = $porta }
        }
    }
}
function RispondePing($ip) {
    $pg = New-Object System.Net.NetworkInformation.Ping
    for ($i = 0; $i -lt 3; $i++) {
        try { if ($pg.Send($ip, 1500).Status -eq 'Success') { return $true } } catch { }
        Start-Sleep -Milliseconds 300
    }
    $false
}
function RispondePorta($ip, $porta) {
    $c = New-Object System.Net.Sockets.TcpClient
    $ok = $false
    try { $a = $c.BeginConnect($ip, [int]$porta, $null, $null); if ($a.AsyncWaitHandle.WaitOne(1500)) { $ok = $c.Connected } } catch { }
    $c.Close()
    $ok
}
# --- IP fisso (opzione 10 e impostazioni del negozio > 4) ---
function IpNum($x) { $b = ([Net.IPAddress]::Parse($x)).GetAddressBytes(); [double]$b[0] * 16777216 + [double]$b[1] * 65536 + [double]$b[2] * 256 + [double]$b[3] }
function IpUsato($x) {
    # risposta al ping entro 0,8 secondi (cosi la ricerca di un indirizzo libero e veloce)
    try { if ((New-Object System.Net.NetworkInformation.Ping).Send($x, 800).Status -eq 'Success') { return $true } } catch { }
    [bool](Get-NetNeighbor -IPAddress $x -ErrorAction SilentlyContinue | Where-Object { @('Reachable', 'Stale', 'Delay', 'Probe') -contains [string]$_.State })
}
# schede di rete accese e collegate a un router, le vere prima delle virtuali
# (non uso Get-NetIPConfiguration: si ferma se sul PC c e una scheda fantasma, es. una VPN tolta)
function SchedeRouter {
    @(foreach ($r in @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Where-Object { [string]$_.NextHop -ne '0.0.0.0' })) {
        $a = @(Get-NetAdapter -InterfaceIndex $r.InterfaceIndex) | Select-Object -First 1
        $ip = @(Get-NetIPAddress -InterfaceIndex $r.InterfaceIndex -AddressFamily IPv4 | Sort-Object { [string]$_.IPAddress -like '169.254.*' }) | Select-Object -First 1
        if ($a -and [string]$a.Status -eq 'Up' -and $ip) { [pscustomobject]@{ Idx = [int]$r.InterfaceIndex; Nome = [string]$a.Name; Gw = [string]$r.NextHop; Ip = [string]$ip.IPAddress; Pref = [int]$ip.PrefixLength; Virtuale = [bool]$a.Virtual; Costo = [int]$r.RouteMetric + [int]@(Get-NetIPInterface -InterfaceIndex $r.InterfaceIndex -AddressFamily IPv4)[0].InterfaceMetric } }
    }) | Sort-Object Virtuale, Costo
}
# scheda di rete collegata al router: IP, router, DNS, automatico o fisso
function InfoRete {
    $cfg = @(SchedeRouter) | Select-Object -First 1
    if (-not $cfg) { return $null }
    $idx = $cfg.Idx; $gw = $cfg.Gw
    $dns = @(Get-DnsClientServerAddress -InterfaceIndex $idx -AddressFamily IPv4 | ForEach-Object { $_.ServerAddresses } | Select-Object -Unique)
    if ($dns.Count -eq 0) { $dns = @($gw) }
    [pscustomobject]@{ Idx = $idx; Nome = $cfg.Nome; Ip = $cfg.Ip; Pref = $cfg.Pref; Gw = $gw; Dns = $dns
        Dhcp = ([string](Get-NetIPInterface -InterfaceIndex $idx -AddressFamily IPv4).Dhcp -eq 'Enabled') }
}
# il router (o Internet) risponde? Se no con un IP fisso, il PC e stato spostato in un altra rete
function RouterRisponde($info) { (IpUsato $info.Gw) -or (RispondePorta 'www.google.com' 443) -or (RispondePorta 'download.microsoft.com' 443) }
function RimettiAutomatico($idx) {
    Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 | Remove-NetIPAddress -Confirm:$false
    Get-NetRoute -InterfaceIndex $idx -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Remove-NetRoute -Confirm:$false
    Set-NetIPInterface -InterfaceIndex $idx -AddressFamily IPv4 -Dhcp Enabled
    Set-DnsClientServerAddress -InterfaceIndex $idx -ResetServerAddresses
    & ipconfig.exe /renew | Out-Null
    for ($t = 0; $t -lt 8; $t++) {
        $n = InfoRete
        if ($n -and $n.Dhcp -and $n.Ip -notlike '169.254.*') { return $n }
        Start-Sleep -Seconds 5
    }
    $null
}
# chiede l IP fisso (propone il primo libero da .10 a .40). Torna: '' o 'NO' = niente, 'AUTO', 'ERR' = non valido, oppure l IP
function ScegliIp($info, $testoNo, [switch]$permettiAuto, $predefinito) {
    $blocco = [math]::Pow(2, 32 - $info.Pref)
    $rete = [math]::Floor((IpNum $info.Gw) / $blocco)
    $pre = (($info.Gw -split '\.')[0..2]) -join '.'
    $sugg = ''
    if (-not $env:NUOVO_IPFISSO) {
        Write-Host ('       Adesso l IP e ' + $(if ($info.Dhcp) { 'automatico' } else { 'fisso' }) + ' (' + $info.Ip + ', router ' + $info.Gw + '). Cerco un indirizzo libero (controlla che sia fuori dagli indirizzi automatici del router)...')
        foreach ($n in 10..40) { $c = $pre + '.' + $n; if ($c -eq $info.Gw -or $c -eq $info.Ip) { continue }; if ([math]::Floor((IpNum $c) / $blocco) -ne $rete) { continue }; if (-not (IpUsato $c)) { $sugg = $c; break } }
        if ($predefinito) { if ($sugg) { Write-Host ('       Primo indirizzo libero: ' + $sugg) }; $sugg = $predefinito }
    }
    $scelta = ''
    for ($prova = 0; $prova -lt 5; $prova++) {
        $scelta = ChiediTesto ('       IP fisso per questo PC (' + $testoNo + ')') $sugg 'NUOVO_IPFISSO'
        if (-not $scelta -or $scelta -ieq 'NO') { return 'NO' }
        if ($permettiAuto -and $scelta -ieq 'AUTO') { return 'AUTO' }
        $valido = $scelta -match '^\d{1,3}(\.\d{1,3}){3}$'
        if ($valido) { try { $valido = ([math]::Floor((IpNum $scelta) / $blocco) -eq $rete) -and $scelta -ne $info.Gw } catch { $valido = $false } }
        if ($valido -and $scelta -ne $info.Ip -and (IpUsato $scelta)) { Write-Host ('       ' + $scelta + ' e gia usato da un altro apparecchio, scegline un altro'); $valido = $false }
        elseif (-not $valido) { Write-Host ('       ' + $scelta + ' non va bene: deve essere nella rete del router (' + $pre + '.x), diverso dal router') }
        if ($valido) { return $scelta }
        if ($env:NUOVO_IPFISSO) { break }
    }
    'ERR'
}
# mette l IP fisso; se dopo il cambio la rete non va, torna come era prima (automatico o il fisso di prima)
function MettiIpFisso($info, $scelta) {
    $idx = $info.Idx
    Write-Host '       Cambio IP: se sei collegato con AnyDesk la connessione puo cadere per qualche secondo...'
    # se Internet c era (o no) prima, lo stesso dopo; senza Internet basta che risponda il router
    $netPrima = (RispondePorta 'www.google.com' 443) -or (RispondePorta 'download.microsoft.com' 443)
    try {
        Set-NetIPInterface -InterfaceIndex $idx -AddressFamily IPv4 -Dhcp Disabled -ErrorAction Stop
        Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 | Remove-NetIPAddress -Confirm:$false
        Get-NetRoute -InterfaceIndex $idx -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Remove-NetRoute -Confirm:$false
        New-NetIPAddress -InterfaceIndex $idx -IPAddress $scelta -PrefixLength $info.Pref -DefaultGateway $info.Gw -ErrorAction Stop | Out-Null
        Set-DnsClientServerAddress -InterfaceIndex $idx -ServerAddresses $info.Dns -ErrorAction Stop
        if ($env:NUOVO_PROVA_ROLLBACK -eq '1') { throw 'prova del ritorno all IP di prima (solo test)' }
        $net = $false
        for ($t = 0; $t -lt 6 -and -not $net; $t++) {
            Start-Sleep -Seconds 5
            if ($netPrima) { $net = (RispondePorta 'www.google.com' 443) -or (RispondePorta 'download.microsoft.com' 443) } else { $net = RispondePing $info.Gw }
        }
        if (-not $net) { if ($netPrima) { throw 'dopo il cambio Internet non risponde' } else { throw 'dopo il cambio il router non risponde' } }
        Log ('IP fisso ' + $scelta + ' (prima ' + $(if ($info.Dhcp) { 'automatico ' } else { 'fisso ' }) + $info.Ip + ')')
        return [pscustomobject]@{ Ok = $true; Testo = ('IP fisso ' + $scelta + '/' + $info.Pref + ', router ' + $info.Gw + ', DNS ' + ($info.Dns -join ' ')) }
    } catch {
        $m = $_.Exception.Message
        Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 | Remove-NetIPAddress -Confirm:$false
        Get-NetRoute -InterfaceIndex $idx -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | Remove-NetRoute -Confirm:$false
        if ($info.Dhcp) {
            Set-NetIPInterface -InterfaceIndex $idx -AddressFamily IPv4 -Dhcp Enabled
            Set-DnsClientServerAddress -InterfaceIndex $idx -ResetServerAddresses
            & ipconfig.exe /renew | Out-Null
            $come = 'rimesso automatico'
        } else {
            New-NetIPAddress -InterfaceIndex $idx -IPAddress $info.Ip -PrefixLength $info.Pref -DefaultGateway $info.Gw | Out-Null
            Set-DnsClientServerAddress -InterfaceIndex $idx -ServerAddresses $info.Dns
            $come = 'rimesso quello di prima (' + $info.Ip + ')'
        }
        Log ('IP fisso ' + $scelta + ' NON messo (' + $m + '): ' + $come)
        return [pscustomobject]@{ Ok = $false; Testo = ('IP fisso NON messo (' + $m + '): ' + $come) }
    }
}
# molti POS non rispondono al ping (nel menu del POS: PING = NO). Allora chiedo alla rete se qualcuno ha quell indirizzo (ARP): non apre nessuna porta e non disturba.
# Torna il numero della scheda di rete, oppure niente
function SchedaRete($ip) {
    $buona = '^(?!(00-){5}00|(FF-){5}FF)([0-9A-F]{2}-){5}[0-9A-F]{2}$'
    for ($i = 0; $i -lt 20; $i++) {
        if ($i % 10 -eq 0) { try { [void](New-Object System.Net.NetworkInformation.Ping).Send($ip, 500) } catch { } }   # (fa partire la domanda)
        $n = @(Get-NetNeighbor -IPAddress $ip -ErrorAction SilentlyContinue); if (-not $n.Count -and $i -ge 1) { break }   # non e nella rete di questo PC
        $n = @($n | Where-Object { [string]$_.LinkLayerAddress -match $buona })
        $x = @($n | Where-Object { [string]$_.State -in 'Reachable', 'Permanent' }) | Select-Object -First 1
        if ($x) {
            # e la scheda del router, che risponde al posto degli altri? Allora non so niente
            $gw = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' | ForEach-Object { [string]$_.NextHop } | Where-Object { $_ -ne '0.0.0.0' })
            if ($gw -notcontains $ip -and @(foreach ($g in $gw) { Get-NetNeighbor -IPAddress $g -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.LinkLayerAddress } }) -contains $x.LinkLayerAddress) { return '' }
            return [string]$x.LinkLayerAddress
        }
        if ($i -ge 8 -and -not @($n | Where-Object { [string]$_.State -in 'Stale', 'Delay', 'Probe' }).Count) { break }   # nessuno
        Start-Sleep -Milliseconds 500
    }
    ''
}
# come risponde: 'ping', 'rete' (al ping no, ma c e) o niente
function ComeRisponde($ip) {
    try { if ((New-Object System.Net.NetworkInformation.Ping).Send($ip, 1500).Status -eq 'Success') { return 'ping' } } catch { }
    if (SchedaRete $ip) { return 'rete' }
    if (-not @(Get-NetNeighbor -IPAddress $ip -ErrorAction SilentlyContinue).Count -and (RispondePing $ip)) { return 'ping' }
    ''
}
function DispositivoRisponde($d) {
    # la porta per ultima: aprire quella del POS puo disturbare un pagamento (accetta un solo collegamento per volta)
    if (ComeRisponde $d.Ip) { return $true }
    [bool]($d.Porta -and (RispondePorta $d.Ip $d.Porta))
}
# Cerca i dispositivi nella rete del negozio (ping veloce di tutta la rete del PC)
function VicinidiRete {
    $cfg = @(SchedeRouter) | Select-Object -First 1
    if (-not $cfg) { return }
    $mio = $cfg.Ip; $gw = $cfg.Gw
    $base = $mio -replace '\.\d+$', '.'
    $ping = @{}
    foreach ($n in 1..254) { $ip = $base + $n; if ($ip -ne $mio) { $ping[$ip] = (New-Object System.Net.NetworkInformation.Ping).SendPingAsync($ip, 1000) } }
    try { [void][System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]@($ping.Values), 6000) } catch { }
    $mac = @{}
    $conta = @{}
    $nv = @(Get-NetNeighbor -AddressFamily IPv4 | Where-Object { $_.IPAddress.StartsWith($base) -and ([string]$_.State) -in @('Reachable', 'Stale', 'Delay', 'Probe', 'Permanent') -and $_.LinkLayerAddress -and $_.LinkLayerAddress -ne '00-00-00-00-00-00' -and $_.LinkLayerAddress -ne 'FF-FF-FF-FF-FF-FF' })
    foreach ($v in $nv) { $mac[$v.IPAddress] = $v.LinkLayerAddress; $conta[$v.LinkLayerAddress]++ }
    foreach ($ip in @(@($ping.Keys) + @($mac.Keys) | Sort-Object -Unique { [version]$_ })) {
        $t = $ping[$ip]
        $risp = ($t -and $t.Status -eq 'RanToCompletion' -and $t.Result.Status -eq 'Success')
        if (-not $risp -and -not $mac.ContainsKey($ip)) { continue }
        # stesso MAC su tanti indirizzi (rete virtuale o router che risponde per tutti): si mostrano solo se rispondono al ping
        if (-not $risp -and $conta[$mac[$ip]] -gt 3) { continue }
        $nota = @()
        if ($ip -eq $gw) { $nota += 'router' }
        if (MacEpson $mac[$ip]) { $nota += 'EPSON' } elseif (MacPos $mac[$ip]) { $nota += 'POS Ingenico' } elseif (MacPaypod $mac[$ip]) { $nota += 'Paypod' }
        if (-not $risp) { $nota += 'non risponde al ping' }
        [pscustomobject]@{ Ip = $ip; Mac = [string]$mac[$ip]; Nota = ($nota -join ', ') }
    }
}
function UltimiDispositivi {
    $f = Join-Path (CartellaManutenzione) 'ultimo_controllo_dispositivi.txt'
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    $r = @(Get-Content -LiteralPath $f)
    [pscustomobject]@{ Data = [string]$r[0]; Righe = @($r | Select-Object -Skip 1); Recente = ((Get-Item -LiteralPath $f).LastWriteTime -gt (Get-Date).AddDays(-3)) }
}
# AnyDesk: numero ID del PC, letto dai file di configurazione di AnyDesk
function IdAnyDesk {
    $conf = @()
    $base = Join-Path $env:ProgramData 'AnyDesk'
    if (Test-Path -LiteralPath $base) { $conf += @(Get-ChildItem -LiteralPath $base -Filter 'system.conf' -Recurse -Depth 1 -File) }
    $conf += @(Get-ChildItem -Path (Join-Path $env:SystemDrive 'Users\*\AppData\Roaming\AnyDesk\system.conf') -File)
    $id = @()
    foreach ($c in $conf) {
        foreach ($r in @(Get-Content -LiteralPath $c.FullName)) { if ([string]$r -match '^\s*ad\.anynet\.id\s*=\s*(\d{6,12})') { $id += $matches[1] } }
    }
    (@($id | Select-Object -Unique) -join ', ')
}
# Collegamento con Google (web app dello script del riepilogo): link salvato in google.txt
function NomeNegozio {
    $j = Join-Path (CartellaManutenzione) 'email.json'
    try { $n = [string](Get-Content -LiteralPath $j -Raw -ErrorAction Stop | ConvertFrom-Json).Negozio; if ($n) { return $n } } catch { }
    # nome scritto nell opzione 10 (PC nuovo), finche l email non e impostata
    $fn = Join-Path (CartellaManutenzione) 'negozio.txt'
    if (Test-Path -LiteralPath $fn) { $n = ([string](Get-Content -LiteralPath $fn -TotalCount 1)).Trim(); if ($n) { return $n } }
    $env:COMPUTERNAME
}
function VersioneInstallata {
    $fv = Join-Path (CartellaManutenzione) 'versione.txt'
    if (Test-Path -LiteralPath $fv) { return ([string](Get-Content -LiteralPath $fv -Raw)).Trim() }
    ''
}
# "02/12/2026-1" -> 2026120201 per sapere quale versione e piu nuova
function ValoreVersione($v) {
    if ([string]$v -match '(\d+)/(\d+)/(\d+)(-(\d+))?') { return [int64]$matches[3] * 1000000 + [int64]$matches[2] * 10000 + [int64]$matches[1] * 100 + [int64]('0' + $matches[5]) }
    [int64]0
}
function LeggiGoogle {
    $f = Join-Path (CartellaManutenzione) 'google.txt'
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    $u = ([string](Get-Content -LiteralPath $f -TotalCount 1)).Trim()
    if ($u -match '^https?://\S+$') { return $u }
    $null
}
function DatiPC {
    @{ pc = $env:COMPUTERNAME; negozio = (NomeNegozio); ver = (VersioneInstallata); anydesk = (IdAnyDesk) }
}
function ChiamaGoogle($parametri, $secondi) {
    $u = LeggiGoogle
    if (-not $u) { $script:ErroreGoogle = 'collegamento non impostato (opzione 3 (Google))'; return $null }
    if (-not $secondi) { $secondi = 30 }
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
    $q = (@($parametri.Keys | ForEach-Object { [uri]::EscapeDataString([string]$_) + '=' + [uri]::EscapeDataString([string]$parametri[$_]) })) -join '&'
    $sep = '?'
    if ($u.Contains('?')) { $sep = '&' }
    try {
        $r = Invoke-WebRequest -Uri ($u + $sep + $q) -UseBasicParsing -TimeoutSec $secondi -ErrorAction Stop
        # Google risponde sempre in UTF-8: leggo i byte cosi (PowerShell 5 a volte sbaglia e rovina le lettere accentate: piu, citta, euro)
        $c = $null
        try { $c = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) } catch { }
        if ($null -eq $c) { $c = $r.Content; if ($c -is [byte[]]) { $c = [Text.Encoding]::UTF8.GetString($c) } }
        return [string]$c
    } catch { $script:ErroreGoogle = $_.Exception.Message; return $null }
}
# Attivita "Avvio PC": all accensione e alle 10:30 manda il segnale a Google e controlla i dispositivi in rete
function AttivitaAvvio {
    foreach ($vecchia in 'Controllo dispositivi', 'Segnale accensione') {
        if (Get-ScheduledTask -TaskName $vecchia) { Unregister-ScheduledTask -TaskName $vecchia -Confirm:$false }
    }
    foreach ($vf in 'dispositivi.ps1', 'segnale.ps1') { Remove-Item -LiteralPath (Join-Path (CartellaManutenzione) $vf) -Force }
    $google = [bool](LeggiGoogle)
    $disp = @(LeggiDispositivi).Count + $(if (Principale) { 1 } else { 0 })
    $fileUff = AttivitaFileUfficio $google
    if (-not $google -and $disp -eq 0) {
        if (Get-ScheduledTask -TaskName 'Avvio PC') { Unregister-ScheduledTask -TaskName 'Avvio PC' -Confirm:$false }
        return 'controllo del mattino non attivo (niente dispositivi e niente Google)'
    }
    $az = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path (CartellaManutenzione) 'avvio.ps1') + '"')
    $t1 = New-ScheduledTaskTrigger -AtStartup
    $t1.Delay = 'PT2M'
    $t2 = New-ScheduledTaskTrigger -Daily -At '10:30'
    $t2.StartBoundary = (Get-Date -Format 'yyyy-MM-dd') + 'T10:30:00'   # senza +01:00: se no con l ora legale parte alle 11:30
    $pr = New-ScheduledTaskPrincipal -UserId (NomeSystem) -LogonType ServiceAccount -RunLevel Highest
    $im = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 1)
    $cosa = @()
    if ($google) { $cosa += 'segnale a Google' }
    if ($disp -gt 0) { $cosa += ('controllo di ' + $disp + ' dispositivi') }
    try { Register-ScheduledTask -TaskName 'Avvio PC' -Action $az -Trigger $t1, $t2 -Principal $pr -Settings $im -Force -ErrorAction Stop | Out-Null; 'ogni mattina (all accensione e alle 10:30): ' + ($cosa -join ' + ') + $fileUff }
    catch { 'ERRORE: attivita del mattino non impostata - ' + $_.Exception.Message }
}
# --- File mandati dall ufficio: cartella Drive "File per i negozi" (TUTTI, oppure quella col nome del negozio) ---
# Ogni notte alle 01:30 il PC li scarica a pezzi (riprende da dove era rimasto) e li mette sul desktop, cartella "File ufficio".
# Non li apre e non li installa: li mette solo li.
$PEZZO_FILE = 8MB
function AttivitaFileUfficio($google) {
    if (-not $google) {
        foreach ($n in 'File dall ufficio', 'File dall ufficio subito') { if (Get-ScheduledTask -TaskName $n) { Unregister-ScheduledTask -TaskName $n -Confirm:$false } }
        return ''
    }
    $az = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path (CartellaManutenzione) 'file_ufficio.ps1') + '"')
    $tr = New-ScheduledTaskTrigger -Daily -At '01:30'
    $tr.StartBoundary = (Get-Date -Format 'yyyy-MM-dd') + 'T01:30:00'
    $pr = New-ScheduledTaskPrincipal -UserId (NomeSystem) -LogonType ServiceAccount -RunLevel Highest
    $im = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 3)
    $esito = ''
    try { Register-ScheduledTask -TaskName 'File dall ufficio' -Action $az -Trigger $tr -Principal $pr -Settings $im -Force -ErrorAction Stop | Out-Null; $esito = ' | file dall ufficio: ogni notte alle 01:30' }
    catch { $esito = ' | ERRORE attivita file dall ufficio: ' + $_.Exception.Message }
    # cartella SUBITO: file piccoli (max 50 MB) controllati ogni 15 minuti, anche di giorno
    $az2 = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path (CartellaManutenzione) 'file_ufficio.ps1') + '" subito')
    $tr2 = New-ScheduledTaskTrigger -Once -At ((Get-Date).Date.AddMinutes(7)) -RepetitionInterval (New-TimeSpan -Minutes 15)
    $im2 = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 30)
    try { Register-ScheduledTask -TaskName 'File dall ufficio subito' -Action $az2 -Trigger $tr2 -Principal $pr -Settings $im2 -Force -ErrorAction Stop | Out-Null; $esito += ' + SUBITO ogni 15 minuti' }
    catch { $esito += ' | ERRORE attivita file subito: ' + $_.Exception.Message }
    $esito
}
function CartellaFileUfficio {
    $d = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'File ufficio'
    if ($env:FILE_UFFICIO_CARTELLA) { $d = $env:FILE_UFFICIO_CARTELLA }
    if (-not (Test-Path -LiteralPath $d)) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        # tutti gli utenti del PC possono aprire, spostare e cancellare i file
        & icacls.exe $d /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
    }
    $d
}
# Dove va un file: la "Descrizione" del file su Drive puo contenere una cartella (es. C:\TeamSystem Software\Config)
# o il percorso completo del file. Vuota = desktop, cartella "File ufficio".
# Restituisce @{ Ok; File (percorso finale); Motivo }
function DestinazioneFileUfficio($f) {
    $nome = ([string]$f.nome -replace '[\\/:*?"<>|]', '_').Trim()
    $d = ([string]$f.dest).Trim().Trim('"').Trim()
    if (-not $d) { return @{ Ok = $true; File = (Join-Path (CartellaFileUfficio) $nome); Desktop = $true } }
    if ($d -notmatch '^[A-Za-z]:\\' -or $d -match '[*?"<>|]' -or $d -match '\\\.\.(\\|$)' -or $d.Length -gt 240) { return @{ Ok = $false; Motivo = 'percorso non valido (deve essere tipo C:\cartella)' } }
    try { $d = [IO.Path]::GetFullPath($d).TrimEnd('\') } catch { return @{ Ok = $false; Motivo = 'percorso non valido' } }
    # cartelle di Windows e di questo programma: mai
    $vietate = @($env:WINDIR, (Join-Path $env:SystemDrive 'System Volume Information'), (Join-Path $env:SystemDrive '$Recycle.Bin'), (Join-Path $env:SystemDrive 'Boot'), (Join-Path $env:ProgramData 'Microsoft'), (CartellaManutenzione))
    foreach ($v in $vietate) { if ($v -and ($d -eq $v.TrimEnd('\') -or $d.StartsWith($v.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase))) { return @{ Ok = $false; Motivo = 'cartella protetta: ' + $v } } }
    if ($d.Length -le 3) { return @{ Ok = $false; Motivo = 'non metto file nella radice del disco' } }
    if (Test-Path -LiteralPath $d -PathType Container) { return @{ Ok = $true; File = (Join-Path $d $nome) } }
    # percorso completo di un file (anche con un nome diverso), in una cartella che esiste
    $su = Split-Path -Parent $d
    if ([IO.Path]::GetExtension($d) -and (Test-Path -LiteralPath $su -PathType Container)) { return @{ Ok = $true; File = $d } }
    @{ Ok = $false; Motivo = 'la cartella ' + $d + ' non esiste su questo PC' }
}
# Windows sposta il file alla prossima accensione, prima che parta qualsiasi programma (come fanno gli aggiornamenti)
function SpostaAllAccensione($da, $a) {
    if (-not ('Manut.Sposta' -as [type])) {
        Add-Type -Namespace Manut -Name Sposta -MemberDefinition '[DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] public static extern bool MoveFileEx(string lpExistingFileName, string lpNewFileName, int dwFlags);'
    }
    # 1 = sostituisci se esiste, 4 = alla prossima accensione
    if (-not [Manut.Sposta]::MoveFileEx($da, $a, 5)) { throw ('Windows non accetta lo spostamento (errore ' + [Runtime.InteropServices.Marshal]::GetLastWin32Error() + ')') }
}
function SpostamentiInAttesa {
    [string]((Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager').PendingFileRenameOperations -join "`n")
}
# Dopo l accensione: i file da sostituire all accensione sono al loro posto? Lo dico a Google e al log
function ControllaFileInAttesa {
    $cart = Join-Path (CartellaManutenzione) 'file_ufficio'
    $fa = Join-Path $cart 'in_attesa.txt'
    if (-not (Test-Path -LiteralPath $fa)) { return }
    $fr = Join-Path $cart 'ricevuti.txt'
    $pend = SpostamentiInAttesa
    $restano = @()
    foreach ($riga in @(Get-Content -LiteralPath $fa)) {
        $c = $riga -split "`t"
        if ($c.Count -lt 6) { continue }
        $chiave = $c[0]; $dest = $c[1]; $md5 = $c[2]; $bk = $c[3]
        $f = @{ id = $c[4]; nome = $c[5] }
        $nuovo = $dest + '.nuovo'
        # il PC non si e ancora riacceso
        if ($pend.IndexOf($nuovo, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $restano += $riga; continue }
        $h = $null
        if (Test-Path -LiteralPath $dest) { try { $h = (Get-FileHash -LiteralPath $dest -Algorithm MD5 -ErrorAction Stop).Hash.ToLower() } catch { $restano += $riga; continue } }
        if ($h -eq $md5) {
            Log ('File dall ufficio: ' + $dest + ' sostituito all accensione (il vecchio e in ' + $bk + ')')
            StatoFileGoogle $f ('OK in ' + $dest + ' (sostituito all accensione, vecchio salvato)')
            continue
        }
        # non e andata: rimetto le cose a posto e riprovo la notte dopo
        if (-not (Test-Path -LiteralPath $dest) -and (Test-Path -LiteralPath $bk)) { Copy-Item -LiteralPath $bk -Destination $dest -Force }
        Remove-Item -LiteralPath $nuovo -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $fr) { @(Get-Content -LiteralPath $fr | Where-Object { $_ -ne $chiave }) | Set-Content -LiteralPath $fr }
        Log ('File dall ufficio: ' + $dest + ' NON sostituito all accensione, riprovo stanotte')
        StatoFileGoogle $f 'non sostituito all accensione: riprova stanotte'
    }
    if ($restano.Count -gt 0) { $restano | Set-Content -LiteralPath $fa } else { Remove-Item -LiteralPath $fa -Force }
}
function StatoFileGoogle($f, $stato) {
    $p = DatiPC
    $p['tipo'] = 'statofile'; $p['id'] = $f.id; $p['nome'] = $f.nome; $p['stato'] = $stato
    $null = ChiamaGoogle $p 30
}
# $subito: cartella SUBITO (ogni 15 minuti, file fino a 50 MB). Altrimenti: la notte, cartelle TUTTI e del negozio.
$MAX_SUBITO = 50MB
function ScaricaFileUfficio([switch]$subito) {
    $ProgressPreference = 'SilentlyContinue'
    if (-not (LeggiGoogle)) { return }
    # alle 03:50 smetto (alle 4 il PC si spegne): quello che manca lo scarica la notte dopo
    $fine = (Get-Date).Date.AddHours(3).AddMinutes(50)
    if ((Get-Date) -ge $fine) { $fine = (Get-Date).AddHours(2) }
    if ($subito) { $fine = (Get-Date).AddMinutes(12) }
    if ($env:FILE_MINUTI) { $fine = (Get-Date).AddMinutes([int]$env:FILE_MINUTI) }
    $d = DatiPC
    $q = @{ tipo = 'file'; pc = $d.pc; negozio = $d.negozio }
    if ($subito) { $q['subito'] = '1' }
    $r = ChiamaGoogle $q 120
    # ogni 15 minuti: se Google non risponde non riempio il log, ci riprova dopo
    if (-not $r) { if (-not $subito) { Log ('File dall ufficio: Google non risponde (' + $script:ErroreGoogle + ')') }; return }
    $r = $r.Trim()
    if (-not $r.StartsWith('{')) { if (-not $subito) { Log ('File dall ufficio: risposta strana da Google (' + $r.Substring(0, [math]::Min(80, $r.Length)) + '). Hai aggiornato lo script Google?') }; return }
    $elenco = @(($r | ConvertFrom-Json).file | Where-Object { $_ -and $_.id -match '^[A-Za-z0-9_-]+$' -and $_.ver -match '^[A-Za-z0-9]+$' })
    $cart = Join-Path (CartellaManutenzione) 'file_ufficio'
    New-Item -ItemType Directory -Path $cart -Force | Out-Null
    ControllaFileInAttesa
    $fr = Join-Path $cart 'ricevuti.txt'
    $ricevuti = @()
    if (Test-Path -LiteralPath $fr) { $ricevuti = @(Get-Content -LiteralPath $fr) }
    # pezzi di file tolti da Drive o cambiati nel frattempo: non servono piu
    $validi = @($elenco | ForEach-Object { $_.id + '_' + $_.ver + '.part' })
    if (-not $subito) { Get-ChildItem -LiteralPath $cart -Filter '*.part' | Where-Object { $validi -notcontains $_.Name } | Remove-Item -Force }
    # in modo SUBITO i file rifiutati li segnalo una volta sola, non ogni 15 minuti
    $fs = Join-Path $cart 'subito_scartati.txt'
    $scartati = @()
    if ($subito -and (Test-Path -LiteralPath $fs)) { $scartati = @(Get-Content -LiteralPath $fs) }
    foreach ($f in $elenco) {
        $chiave = $f.id + '|' + $f.ver
        if (([string]$f.dest).Trim()) { $chiave += '|' + ([string]$f.dest).Trim().ToLower() }
        if ($ricevuti -contains $chiave) { continue }
        if ($subito -and $scartati -contains $chiave) { continue }
        if ((Get-Date) -ge $fine) { if (-not $subito) { Log 'File dall ufficio: tempo finito, continuo la prossima notte' }; break }
        if ($subito -and [int64]$f.byte -gt $MAX_SUBITO) {
            Log ('File dall ufficio: ' + $f.nome + ' (' + [math]::Round([int64]$f.byte / 1MB) + ' MB) troppo grande per SUBITO (massimo 50 MB): mettilo in TUTTI, arriva di notte')
            StatoFileGoogle $f 'troppo grande per SUBITO (max 50 MB): mettilo in TUTTI'
            Add-Content -LiteralPath $fs -Value $chiave; $scartati += $chiave
            continue
        }
        $dove = DestinazioneFileUfficio $f
        if (-not $dove.Ok) {
            Log ('File dall ufficio: ' + $f.nome + ' NON scaricato: ' + $dove.Motivo); StatoFileGoogle $f ('NON messo: ' + $dove.Motivo)
            if ($subito) { Add-Content -LiteralPath $fs -Value $chiave; $scartati += $chiave }
            continue
        }
        # senza l impronta MD5 di Google non posso garantire che arrivi intero: non lo scarico
        if ([string]$f.md5 -notmatch '^[0-9a-fA-F]{32}$') { Log ('File dall ufficio: ' + $f.nome + ' saltato, Google non da il controllo MD5 (e un documento Google o una scorciatoia?)'); StatoFileGoogle $f 'saltato: senza controllo MD5'; continue }
        $part = Join-Path $cart ($f.id + '_' + $f.ver + '.part')
        $tot = [int64]$f.byte
        $fatti = [int64]0
        if (Test-Path -LiteralPath $part) { $fatti = [int64](Get-Item -LiteralPath $part).Length }
        if ($fatti -gt $tot) { Remove-Item -LiteralPath $part -Force; $fatti = 0 }
        $libero = [int64](Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace
        $riserva = 10GB
        if ($env:FILE_RISERVA_GB) { $riserva = [int64]$env:FILE_RISERVA_GB * 1GB }
        $serve = $tot - $fatti + $riserva
        if ($libero -lt $serve) {
            $t = 'Per scaricare ' + $f.nome + ' (' + [math]::Round($tot / 1GB, 1) + ' GB) servono almeno ' + [math]::Round($serve / 1GB, 1) + ' GB liberi su C:, ce ne sono ' + [math]::Round($libero / 1GB, 1) + '. Libera spazio e la notte dopo riprova da solo.'
            Log ('File dall ufficio: ' + $t)
            StatoFileGoogle $f 'spazio insufficiente'
            Avviso 'Spazio per i file dall ufficio' $t
            continue
        }
        $err = ''
        $t0 = Get-Date
        $partenza = $fatti
        while ($fatti -lt $tot -and (Get-Date) -lt $fine) {
            $a = [math]::Min($tot, $fatti + $PEZZO_FILE) - 1
            $dati = $null
            foreach ($prova in 1..4) {
                $b = ChiamaGoogle (@{ tipo = 'pezzo'; pc = $d.pc; negozio = $d.negozio; id = $f.id; da = $fatti; a = $a }) 300
                if ($b -and -not $b.StartsWith('ERRORE')) {
                    try { $dati = [Convert]::FromBase64String($b.Trim()) } catch { $dati = $null }
                    if ($dati -and $dati.Length -eq ($a - $fatti + 1)) { break }
                    $script:ErroreGoogle = 'pezzo arrivato incompleto'
                } elseif ($b) { $script:ErroreGoogle = $b.Trim() }
                $dati = $null
                if ($prova -lt 4) { $att = 20; if ($env:FILE_ATTESA) { $att = [int]$env:FILE_ATTESA }; Start-Sleep -Seconds ($att * $prova) }
            }
            if (-not $dati) { $err = $script:ErroreGoogle; break }
            # se non riesco a scrivere (disco pieno, cartella bloccata) mi fermo: la notte dopo riprende da dove e arrivato
            try {
                $s = New-Object System.IO.FileStream($part, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write)
                try { $s.Write($dati, 0, $dati.Length) } finally { $s.Close() }
            } catch { $err = 'non riesco a scrivere su disco: ' + $_.Exception.Message; break }
            $fatti += $dati.Length
            $dati = $null; $b = $null
        }
        $min = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1)
        $mb = [math]::Round(($fatti - $partenza) / 1MB)
        if ($fatti -lt $tot) {
            $perc = [math]::Floor($fatti * 100 / $tot)
            if ($err) { Log ('File dall ufficio: ' + $f.nome + ' fermo al ' + $perc + '% (' + $err + '), riprovo la prossima notte') }
            else { Log ('File dall ufficio: ' + $f.nome + ' scaricato al ' + $perc + '% (' + $mb + ' MB in ' + $min + ' min), continua la prossima notte') }
            StatoFileGoogle $f ('in corso ' + $perc + '%')
            if ($err) { break }
            continue
        }
        if ((Get-Item -LiteralPath $part).Length -ne $tot -or (Get-FileHash -LiteralPath $part -Algorithm MD5).Hash.ToLower() -ne ([string]$f.md5).ToLower()) {
            Remove-Item -LiteralPath $part -Force
            Log ('File dall ufficio: ' + $f.nome + ' arrivato rovinato (controllo MD5), lo riscarico la prossima notte')
            StatoFileGoogle $f 'arrivato rovinato, lo riscarica'
            continue
        }
        $dest = $dove.File
        $nome = Split-Path -Leaf $dest
        $salvato = ''
        if (Test-Path -LiteralPath $dest) {
            # il file vecchio e aperto da un programma (es. TS Retail)? Non lo tocco: riprovo la notte dopo
            $usabile = $true
            # (file in sola lettura = non e aperto da nessuno: lo tratto come libero)
            try { $st = [IO.File]::Open($dest, 'Open', 'ReadWrite', 'None'); $st.Close() } catch { if (-not ($_.Exception -is [UnauthorizedAccessException] -or $_.Exception.InnerException -is [UnauthorizedAccessException])) { $usabile = $false } }
            if (-not $usabile -and $dove.Desktop) {
                Log ('File dall ufficio: ' + $dest + ' e aperto, lo sostituisco la prossima notte')
                StatoFileGoogle $f ('scaricato, ma ' + $nome + ' e aperto: riprova la notte dopo')
                continue
            }
            if (-not $usabile) {
                # aperto da un programma (es. TS Retail): non lo chiudo. Metto il nuovo accanto e Windows li scambia
                # alla prossima accensione, prima che parta il programma. Il vecchio va nella cartella dei sostituiti.
                $nuovo = $dest + '.nuovo'
                if ((SpostamentiInAttesa).IndexOf($nuovo, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    Log ('File dall ufficio: ' + $dest + ' ha gia una sostituzione che aspetta l accensione, questa versione la metto dopo')
                    StatoFileGoogle $f 'aspetta: c e gia una sostituzione per la prossima accensione'
                    continue
                }
                $radice = [IO.Path]::GetPathRoot($dest)
                if ($radice -ieq [IO.Path]::GetPathRoot($cart)) { $bkDir = Join-Path $cart ('sostituiti\' + (Get-Date -Format 'yyyy-MM-dd_HHmmss')) }
                else { $bkDir = Join-Path $radice ('Manutenzione_sostituiti\' + (Get-Date -Format 'yyyy-MM-dd_HHmmss')) }
                $bk = Join-Path $bkDir $nome
                $primo = $false
                try {
                    Copy-Item -LiteralPath $part -Destination $nuovo -Force -ErrorAction Stop
                    if ((Get-Item -LiteralPath $nuovo).Length -ne $tot) { throw 'copia incompleta' }
                    New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
                    SpostaAllAccensione $dest $bk
                    $primo = $true
                    SpostaAllAccensione $nuovo $dest
                } catch {
                    # se Windows ha gia segnato di spostare il vecchio, gli dico anche di rimetterlo al suo posto (cosi all accensione non manca)
                    if ($primo) { try { SpostaAllAccensione $bk $dest } catch { } }
                    Remove-Item -LiteralPath $nuovo -Force -ErrorAction SilentlyContinue
                    Log ('File dall ufficio: ' + $nome + ' non preparato per l accensione: ' + $_.Exception.Message)
                    StatoFileGoogle $f ('errore: ' + $_.Exception.Message)
                    continue
                }
                Remove-Item -LiteralPath $part -Force
                New-Item -ItemType Directory -Path (Join-Path $cart 'sostituiti') -Force | Out-Null
                Add-Content -LiteralPath (Join-Path $cart 'in_attesa.txt') -Value (@($chiave, $dest, ([string]$f.md5).ToLower(), $bk, $f.id, $f.nome) -join "`t")
                Add-Content -LiteralPath (Join-Path $cart 'sostituiti\elenco.txt') -Value ((Get-Date -Format 'dd/MM/yyyy HH:mm') + ' | ' + $dest + ' | alla prossima accensione, vecchio in ' + $bk)
                Add-Content -LiteralPath $fr -Value $chiave
                $ricevuti += $chiave
                Log ('File dall ufficio: ' + $dest + ' e aperto da un programma: il nuovo e pronto, Windows lo mette alla prossima accensione')
                StatoFileGoogle $f 'pronto: lo mette alla prossima accensione (il programma era aperto)'
                continue
            }
            if (-not $dove.Desktop) {
                # copia del vecchio, per poterlo rimettere (se la copia non riesce non tocco niente)
                $bk = Join-Path $cart ('sostituiti\' + (Get-Date -Format 'yyyy-MM-dd_HHmmss'))
                New-Item -ItemType Directory -Path $bk -Force | Out-Null
                $vecchio = Join-Path $bk $nome
                try {
                    Copy-Item -LiteralPath $dest -Destination $vecchio -Force -ErrorAction Stop
                    if ((Get-Item -LiteralPath $vecchio).Length -ne (Get-Item -LiteralPath $dest).Length) { throw 'copia del vecchio incompleta' }
                } catch {
                    Log ('File dall ufficio: ' + $nome + ' non messo, non riesco a salvare il vecchio: ' + $_.Exception.Message)
                    StatoFileGoogle $f ('non messo: non riesco a salvare il vecchio (' + $_.Exception.Message + ')')
                    continue
                }
                Add-Content -LiteralPath (Join-Path $cart 'sostituiti\elenco.txt') -Value ((Get-Date -Format 'dd/MM/yyyy HH:mm') + ' | ' + $dest + ' | vecchio in ' + (Join-Path $bk $nome))
                $salvato = ', il vecchio e in ' + (Join-Path $bk $nome)
            }
        }
        $tmp = $dest + '.nuovo'
        if (-not $salvato) { $vecchio = '' }
        try {
            # prima lo copio accanto con un altro nome, controllo che sia intero, poi lo scambio col vecchio
            Copy-Item -LiteralPath $part -Destination $tmp -Force -ErrorAction Stop
            if ((Get-Item -LiteralPath $tmp).Length -ne $tot) { throw 'copia incompleta' }
            if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Force -ErrorAction Stop }
            Move-Item -LiteralPath $tmp -Destination $dest -Force -ErrorAction Stop
            Remove-Item -LiteralPath $part -Force
        } catch {
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
            # se il vecchio era gia stato tolto lo rimetto
            if ($vecchio -and -not (Test-Path -LiteralPath $dest) -and (Test-Path -LiteralPath $vecchio)) { Copy-Item -LiteralPath $vecchio -Destination $dest -Force }
            Log ('File dall ufficio: ' + $nome + ' scaricato ma non riesco a metterlo in ' + $dest + ': ' + $_.Exception.Message)
            StatoFileGoogle $f ('scaricato, ma non riesco a metterlo al suo posto: ' + $_.Exception.Message)
            continue
        }
        Add-Content -LiteralPath $fr -Value $chiave
        $ricevuti += $chiave
        if ($dove.Desktop) {
            Log ('File dall ufficio: ' + $nome + ' (' + [math]::Round($tot / 1MB) + ' MB) messo sul desktop nella cartella File ufficio (' + $min + ' min)')
            StatoFileGoogle $f 'OK (intero, controllato)'
        } else {
            Log ('File dall ufficio: ' + $nome + ' (' + [math]::Round($tot / 1MB) + ' MB) messo in ' + $dest + $salvato)
            StatoFileGoogle $f ('OK in ' + $dest + $(if ($salvato) { ' (vecchio salvato)' } else { '' }))
        }
    }
}
# Aggiornamento automatico: se su Google c e una versione piu nuova la scarica e la installa alle 02:30 (FAI TUTTO automatico)
function ControllaAggiornamento {
    if (-not (LeggiGoogle)) { return }
    $p = DatiPC
    $p['tipo'] = 'aggiornamento'
    $r = ChiamaGoogle $p 120
    if ($null -eq $r) { Log ('Aggiornamento automatico: Google non risponde (' + $script:ErroreGoogle + ')'); return }
    $r = $r.TrimStart([char]0xFEFF)
    if ($r.Trim().StartsWith('NESSUNO')) { return }
    $nuova = ''
    if ($r -match 'set "VERSIONE=(\d\d/\d\d/\d{4}-\d+)"') { $nuova = $matches[1] }
    $valido = $nuova -and $r.StartsWith('@echo off') -and $r.Contains('#INIZIO_COMUNE') -and $r.Contains('#FINE_COMUNE') -and $r.Contains('#INIZIO_REPORT') -and $r.Length -gt 50000
    if (-not $valido) { Log 'Aggiornamento automatico: il file ricevuto da Google non e un file di manutenzione valido, ignorato'; return }
    $attuale = VersioneInstallata
    if ((ValoreVersione $nuova) -le (ValoreVersione $attuale)) { return }
    $dir = Join-Path (CartellaManutenzione) 'aggiornamento'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $f = Join-Path $dir 'manutenzione_negozi.bat'
    [IO.File]::WriteAllText($f, (($r -replace "`r`n", "`n") -replace "`n", "`r`n"), [Text.Encoding]::ASCII)
    $quando = (Get-Date).Date.AddHours(2).AddMinutes(30)
    # dopo le 02:30: subito se c e ancora tempo prima dello spegnimento delle 04:00, se no la notte dopo (mai di giorno con la cassa aperta)
    if ($quando -lt (Get-Date).AddMinutes(2)) {
        if ((Get-Date).Hour -lt 3) { $quando = (Get-Date).AddMinutes(2) } else { $quando = (Get-Date).Date.AddDays(1).AddHours(2).AddMinutes(30) }
    }
    $az = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument ('/c ""' + $f + '" 11"')
    $pr = New-ScheduledTaskPrincipal -UserId (NomeSystem) -LogonType ServiceAccount -RunLevel Highest
    $im = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
    try {
        Register-ScheduledTask -TaskName 'Aggiornamento manutenzione' -Action $az -Trigger (New-ScheduledTaskTrigger -Once -At $quando) -Principal $pr -Settings $im -Force -ErrorAction Stop | Out-Null
        Log ('Aggiornamento automatico: scaricata la versione ' + $nuova + ' (adesso ' + $attuale + '), si installa da sola alle ' + $quando.ToString('HH:mm'))
    } catch { Log ('Aggiornamento automatico: ERRORE nel programmare l installazione - ' + $_.Exception.Message) }
}
# Opzione 2 (VERIFICA): controlla che tutto quello che il file imposta sia al suo posto e funzioni (non cambia niente)
function Verifica {
    $v = New-Object System.Collections.ArrayList
    $cart = CartellaManutenzione
    function V($esito, $voce, $dettaglio) { [void]$v.Add([pscustomobject]@{ Esito = $esito; Voce = $voce; Dettaglio = [string]$dettaglio }) }

    # file
    $verF = VersioneInstallata
    $verB = ''
    $fb = Join-Path $cart 'manutenzione_negozi.bat'
    if (Test-Path -LiteralPath $fb) { $m = Select-String -LiteralPath $fb -Pattern 'set "VERSIONE=([^"]+)"' | Select-Object -First 1; if ($m) { $verB = $m.Matches[0].Groups[1].Value } }
    if ($verB -and $verB -eq $verF) { V 'OK' 'File di manutenzione' ('versione ' + $verF) }
    else { V 'NO' 'File di manutenzione' ('in C:\Manutenzione c e ' + $verB + ', ultima usata ' + $verF + ': lancia FAI TUTTO (opzione 1) con il file nuovo') }
    if (Test-Path -LiteralPath (Join-Path $cart 'backup_originale\completato.txt')) { V 'OK' 'Copia impostazioni originali' 'presente (serve per l opzione 9, poi 4)' }
    else { V 'NO' 'Copia impostazioni originali' 'manca: l opzione 9, poi 4, non puo rimettere tutto come prima' }

    # attivita pianificate
    $nomeSp = 'shutdown'
    if ($env:NOME_ATTIVITA) { $nomeSp = $env:NOME_ATTIVITA }
    $sql = @(Istanze)
    $lista = @(
        @{ N = $nomeSp; F = 'spegnimento.ps1'; G = 3; C = 'Spegnimento alle 4' },
        @{ N = 'Controllo giornaliero'; F = 'controllo_giornaliero.ps1'; G = 3; C = 'Controllo ogni notte' },
        @{ N = 'Pulizia settimanale'; F = 'pulizia_settimanale.ps1'; G = 9; C = 'Pulizia e report del martedi' })
    if ($sql.Count -gt 0) { $lista += @{ N = 'Manutenzione SQL'; F = 'manutenzione_sql.ps1'; G = 9; C = 'Manutenzione SQL del lunedi' } }
    if ((LeggiGoogle) -or (Test-Path -LiteralPath (Join-Path $cart 'dispositivi.txt')) -or (Principale)) { $lista += @{ N = 'Avvio PC'; F = 'avvio.ps1'; G = 3; C = 'Controllo del mattino' } }
    if (LeggiGoogle) { $lista += @{ N = 'File dall ufficio'; F = 'file_ufficio.ps1'; G = 3; C = 'File dall ufficio (notte)' }; $lista += @{ N = 'File dall ufficio subito'; F = 'file_ufficio.ps1'; G = 1; C = 'File dall ufficio SUBITO (ogni 15 min)' } }
    foreach ($a in $lista) {
        $t = Get-ScheduledTask -TaskName $a.N
        if (-not $t) { V 'NO' $a.C ('attivita "' + $a.N + '" mancante: lancia FAI TUTTO (opzione 1)'); continue }
        if ([string]$t.State -eq 'Disabled') { V 'NO' $a.C ('attivita "' + $a.N + '" disattivata: lancia FAI TUTTO (opzione 1)'); continue }
        if ($a.F -and -not (Test-Path -LiteralPath (Join-Path $cart $a.F))) { V 'NO' $a.C ('manca il file ' + $a.F + ': lancia FAI TUTTO (opzione 1)'); continue }
        $i = $t | Get-ScheduledTaskInfo
        $cod = [int64]$i.LastTaskResult
        $quando = ''
        if ($i.LastRunTime -and $i.LastRunTime.Year -gt 2000) { $quando = $i.LastRunTime.ToString('dd/MM HH:mm') }
        $prossima = ''
        if ($i.NextRunTime -and $i.NextRunTime.Year -gt 2000) { $prossima = ', prossima ' + $i.NextRunTime.ToString('dd/MM HH:mm') }
        if ($cod -eq 267011 -or -not $quando) { V '--' $a.C ('impostata, non ancora eseguita' + $prossima); continue }
        if ($cod -eq 267009) { V 'OK' $a.C ('in esecuzione adesso (partita ' + $quando + ')'); continue }
        $okCod = ($cod -eq 0 -or ($a.N -eq $nomeSp -and $cod -eq 1073807364))
        if (-not $okCod) { V 'NO' $a.C ('ultima volta ' + $quando + ' finita con errore 0x' + ('{0:X}' -f $cod) + $prossima); continue }
        if ($i.LastRunTime -lt (Get-Date).AddDays(-$a.G)) { V 'NO' $a.C ('non parte da ' + [math]::Floor(((Get-Date) - $i.LastRunTime).TotalDays) + ' giorni (ultima ' + $quando + '): a quell ora il PC era spento?' + $prossima) }
        else { V 'OK' $a.C ('ultima ' + $quando + ' senza errori' + $prossima) }
    }

    # Windows Update e antivirus
    $wu = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU').ScheduledInstallTime
    if ($null -ne $wu) { V 'OK' 'Windows Update' ('installa alle ' + $wu + ':00') } else { V 'NO' 'Windows Update' 'orario non impostato: lancia FAI TUTTO (opzione 1)' }
    $wp = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    $ora = [string](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion
    $drv = $(if ($wp.ExcludeWUDriversInQualityUpdate -eq 1) { ', driver solo a mano' } else { ', driver ANCORA da Windows Update' })
    if ($wp.TargetReleaseVersion -eq 1 -and $wp.TargetReleaseVersionInfo) {
        $st = 'OK'; if ($drv -match 'ANCORA') { $st = 'NO' }
        V $st 'Versione di Windows' ('bloccata su ' + $wp.TargetReleaseVersionInfo + ' (adesso ' + $ora + ')' + $drv)
    } elseif (VersioneFinita) { V '--' 'Versione di Windows' ($ora + ' non riceve piu aggiornamenti di sicurezza: lasciata libera apposta, Windows Update la porta alla versione nuova' + $drv) }
    else { V 'NO' 'Versione di Windows' ('non bloccata: Windows puo passare da solo a una versione nuova' + $drv + '. Lancia FAI TUTTO') }
    $mp = Get-MpComputerStatus
    if (-not $mp) { V '--' 'Antivirus Defender' 'non disponibile (forse c e un altro antivirus)' }
    elseif (-not $mp.RealTimeProtectionEnabled) { V 'NO' 'Antivirus Defender' 'protezione in tempo reale SPENTA' }
    elseif ($mp.AntivirusSignatureAge -gt 3) { V 'NO' 'Antivirus Defender' ('definizioni vecchie di ' + $mp.AntivirusSignatureAge + ' giorni') }
    else { V 'OK' 'Antivirus Defender' ('attivo, definizioni di ' + $mp.AntivirusSignatureAge + ' giorni fa') }

    # email
    $cfg = LeggiEmail
    if (-not $cfg) { V 'NO' 'Email' 'non configurata: opzione 3 (email) (senza email non arrivano avvisi e report)' }
    else {
        $ultima = $null
        if ($env:LOG -and (Test-Path -LiteralPath $env:LOG)) { $ultima = Get-Content -LiteralPath $env:LOG -Tail 20000 | Where-Object { $_ -match '(Email|Report settimanale).*inviat[oa]' -and $_ -notmatch '\] Verifica: ' } | Select-Object -Last 1 }
        if ($ultima -and $ultima -match 'NON inviat') { V 'NO' 'Email' ('configurata per ' + $cfg.Negozio + ', ma l ultima NON e partita: ' + $ultima.Substring(0, [math]::Min(150, $ultima.Length))) }
        elseif ($ultima) { $q = ''; if ($ultima -match '^\[([^\]]+)\]') { $q = $matches[1].Trim() }; V 'OK' 'Email' ('negozio ' + $cfg.Negozio + ', ultima partita il ' + $q) }
        else { V 'OK' 'Email' ('configurata, negozio ' + $cfg.Negozio + ' (nessuna email nel log recente)') }
    }

    # Google
    if (-not (LeggiGoogle)) { V '--' 'Collegamento Google' 'non collegato: opzione 3 (Google) (aggiornamento automatico e segnale di accensione)' }
    else {
        $p = DatiPC
        $p['tipo'] = 'prova'
        $r = ChiamaGoogle $p 30
        if ($r -and $r.Trim().StartsWith('OK')) { V 'OK' 'Collegamento Google' 'risponde' } else { V 'NO' 'Collegamento Google' ('non risponde: ' + $script:ErroreGoogle) }
    }

    # SQL
    if ($sql.Count -eq 0) { V '--' 'SQL Server' 'non installato su questo PC' }
    $sys = NomeSystem
    foreach ($i in $sql) {
        $nomeS = 'SQL ' + $i.Nome
        $svc = 'MSSQL$' + $i.Nome
        if ($i.Nome -eq 'MSSQLSERVER') { $svc = 'MSSQLSERVER' }
        $s = Get-Service -Name $svc
        if (-not $s -or $s.Status -ne 'Running') { V 'NO' $nomeS 'servizio SQL fermo: la cassa non funziona'; continue }
        $cn = Connetti $i $false $true
        if (-not $cn) { V 'NO' $nomeS 'acceso ma non riesco a collegarmi'; continue }
        $adm = -1
        try {
            $io = [int](SqlValore $cn "SELECT ISNULL(IS_SRVROLEMEMBER('sysadmin'), 0)")
            if ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -eq 'S-1-5-18') { $adm = $io }
            elseif ($io -eq 1) { $adm = [int](SqlValore $cn ("SELECT ISNULL(IS_SRVROLEMEMBER('sysadmin', N'" + $sys.Replace("'", "''") + "'), 0)")) }
        } catch { }
        $cn.Close()
        if ($adm -eq -1) { V '--' $nomeS ('acceso, ' + $i.Versione + ' (permessi della manutenzione notturna non verificabili con questo utente)'); continue }
        if ($adm -ne 1) { V 'NO' $nomeS 'SYSTEM non puo fare la manutenzione notturna: lancia FAI TUTTO (opzione 1)'; continue }
        V 'OK' $nomeS ('acceso, ' + $i.Versione + ', manutenzione notturna autorizzata')
    }
    if ($sql.Count -gt 0) {
        $u = UltimaSQL
        if (-not $u) { V '--' 'Manutenzione SQL' 'mai eseguita (si fa da sola il lunedi notte, o dal menu: opzione 6, poi 1)' }
        elseif (-not $u.Ok) { V 'NO' 'Manutenzione SQL' ('ultima ' + $u.Data + ': ' + $u.Esito) }
        else { V 'OK' 'Manutenzione SQL' ('ultima ' + $u.Data + ' tutto OK') }
    }

    # AnyDesk, ora, dispositivi, disco, file di Windows
    $ad = @(Get-Service -Name 'AnyDesk*')
    $idAd = IdAnyDesk
    if ($ad.Count -eq 0) { V 'NO' 'AnyDesk' 'servizio non trovato: da remoto non si entra' }
    elseif (@($ad | Where-Object { $_.Status -ne 'Running' }).Count -gt 0) { V 'NO' 'AnyDesk' 'servizio fermo' }
    else { V 'OK' 'AnyDesk' ('acceso, ID ' + $(if ($idAd) { $idAd } else { 'non letto' })) }
    $w = Get-Service -Name W32Time
    $sc = ScartoOra
    if (-not $w -or $w.Status -ne 'Running') { V 'NO' 'Ora del PC' 'servizio ora di Windows fermo (il controllo notturno lo fa ripartire)' }
    elseif ($null -eq $sc) { V '--' 'Ora del PC' 'servizio acceso, scarto non misurato (internet?)' }
    elseif ($sc -gt 120) { V 'NO' 'Ora del PC' ('sbagliata di ' + [math]::Round($sc) + ' secondi') }
    else { V 'OK' 'Ora del PC' ('giusta (scarto ' + [math]::Round($sc, 1) + ' secondi)') }
    $pf = @(Get-NetFirewallProfile | Where-Object { [string]$_.Enabled -ne 'True' })
    $rb = @(RegoleCheBloccano)
    if ($pf.Count -gt 0) { V 'NO' 'Firewall' ('spento (' + (@($pf | ForEach-Object { $_.Name }) -join ', ') + '): per riaccenderlo opzione 9, poi 3') }
    elseif ($rb.Count -gt 0) { V 'NO' 'Firewall' ('blocca programmi della cassa: ' + (@($rb | ForEach-Object { Split-Path $_.Programma -Leaf } | Select-Object -Unique) -join ', ') + '. Opzione 8, poi 4') }
    else { V 'OK' 'Firewall' 'acceso, nessuna regola blocca i programmi della cassa' }
    if ($sql.Count -eq 0) {
        $pp = Principale
        if (-not $pp) { if (@(CartelleCassa).Count) { V '--' 'PC principale (database)' 'non ancora riconosciuto: si riconosce da solo quando TS Retail e aperto' } }
        elseif (RispondePorta $pp.Ip $pp.Porta) { V 'OK' 'PC principale (database)' ($pp.Nome + ' (' + $pp.Ip + ' porta ' + $pp.Porta + ') risponde') }
        elseif (RispondePing $pp.Ip) { V 'NO' 'PC principale (database)' ($pp.Nome + ' e acceso ma il database non risponde sulla porta ' + $pp.Porta + ': SQL fermo o firewall sul principale') }
        else { V 'NO' 'PC principale (database)' ($pp.Nome + ' (' + $pp.Ip + ') NON risponde: spento o fuori rete') }
    }
    $ld = @(LeggiDispositivi)
    if ($ld.Count -eq 0) { V '--' 'Dispositivi in rete' 'non configurati: opzione 3 (dispositivi)' }
    else {
        $tp = @($ld | ForEach-Object { TipoDispositivo $_.Nome }); $man = @()
        if ($tp -notcontains 'POS') { $man += 'POS' }; if ($tp -notcontains 'STAMPANTE') { $man += 'stampante fiscale' }; if ($tp -notcontains 'PAYPOD') { $man += 'Paypod' }
        if ($man.Count) { V '--' 'Dispositivi della cassa' ('non in elenco: ' + ($man -join ', ') + ' (se questa cassa li ha, aggiungili: opzione 3, poi 2)') }
    }
    foreach ($d in $ld) { if (DispositivoRisponde $d) { V 'OK' ('Dispositivo ' + $d.Nome) ($d.Ip + ' risponde') } else { V 'NO' ('Dispositivo ' + $d.Nome) ($d.Ip + ' NON risponde') } }
    $lib = [math]::Round((Get-PSDrive C).Free / 1GB)
    if ($lib -lt 10) { V 'NO' 'Disco C' ('solo ' + $lib + ' GB liberi') } else { V 'OK' 'Disco C' ([string]$lib + ' GB liberi') }
    $mal = @(Get-PhysicalDisk | Where-Object { [string]$_.HealthStatus -ne 'Healthy' })
    if ($mal.Count -gt 0) { V 'NO' 'Salute dischi' ((@($mal | ForEach-Object { [string]$_.FriendlyName + ' ' + [string]$_.HealthStatus })) -join ', ') } else { V 'OK' 'Salute dischi' 'tutti sani' }
    if (ContatoriOk) { V 'OK' 'Contatori prestazioni' 'funzionano (servono alla diagnosi)' } else { V 'NO' 'Contatori prestazioni' 'non funzionano: il controllo notturno prova a ripararli (o FAI TUTTO)' }
    $tr = Get-ScheduledTask -TaskName 'Registratore blocchi cassa'
    $pb = @(LeggiProblemi (Get-Date).AddDays(-7))
    if ($pb.Count) { V '--' 'Problemi della cassa (7 giorni)' ([string]$pb.Count + ': ' + (@($pb | Group-Object Colpa | Sort-Object Count -Descending | Select-Object -First 4 | ForEach-Object { $_.Name + ' ' + $_.Count }) -join ', ') + '. Elenco: opzione 4, poi 5') }
    elseif ($tr) { V 'OK' 'Problemi della cassa (7 giorni)' 'nessuno registrato' }
    if (-not $tr) { V '--' 'Registratore blocchi cassa' 'non ancora installato (FAI TUTTO)' }
    else {
        $gira = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { [string]$_.CommandLine -match 'registratore\.ps1"?\s*$' }).Count -gt 0
        $qualcuno = [bool](Get-CimInstance Win32_ComputerSystem).UserName
        $vr = [string](@(Get-Content -LiteralPath (Join-Path $env:LOGDIR ('blocchi\registro_' + $env:COMPUTERNAME + '.txt')) | Where-Object { $_ -match 'rete della cassa: vedo' }) | Select-Object -Last 1)
        if ($gira -and $vr -match 'non e amministratore') { V '--' 'Registratore blocchi cassa' 'acceso, ma chi usa questo PC non e amministratore di Windows: non vede quando rispondono POS e stampante' }
        elseif ($gira) { V 'OK' 'Registratore blocchi cassa' 'acceso (salva solo quando c e un problema)' }
        elseif ($qualcuno) { V 'NO' 'Registratore blocchi cassa' 'installato ma spento: riavvia il PC o FAI TUTTO' }
        else { V '--' 'Registratore blocchi cassa' 'parte quando qualcuno accede a Windows' }
    }
    $rw = UltimaRiparazione
    if (-not $rw) { V '--' 'File di Windows' 'non ancora controllati (lo fa da sola il martedi notte, o opzione 5)' }
    elseif (-not $rw.Ok) { V 'NO' 'File di Windows' ($rw.Data + ': ' + $rw.Testo) }
    else { V 'OK' 'File di Windows' ($rw.Data + ': ' + $rw.Testo) }
    return , ($v.ToArray())
}
# Contatori delle prestazioni di Windows (servono alla diagnosi per misurare CPU, disco e programmi)
function ContatoriOk {
    if ($env:CONTATORI_FINTI_ROTTI -eq '1' -and -not $script:ContatoriProvati) { return $false }
    $a = Get-CimInstance Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
    $b = Get-CimInstance Win32_PerfRawData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
    $c = @(Get-CimInstance Win32_PerfRawData_PerfProc_Process | Select-Object -First 3)
    ($null -ne $a -and $null -ne $b -and $c.Count -gt 0 -and [double]$a.Timestamp_Sys100NS -gt 0)
}
# Se non funzionano li ripara: prima winmgmt /resyncperf, se non basta lodctr /R (ricostruisce i contatori dalla copia di Windows)
function RiparaContatori {
    if (ContatoriOk) { return [pscustomobject]@{ Ok = $true; Riparati = $false; Testo = 'funzionano' } }
    Log 'Contatori delle prestazioni di Windows non funzionano: provo a ripararli (winmgmt /resyncperf)'
    $script:ContatoriProvati = $true
    & (Join-Path $env:windir 'System32\wbem\winmgmt.exe') /resyncperf 2>&1 | Out-Null
    Start-Sleep 15
    if (ContatoriOk) { Log 'Contatori delle prestazioni riparati (winmgmt /resyncperf)'; return [pscustomobject]@{ Ok = $true; Riparati = $true; Testo = 'non funzionavano, riparati' } }
    Log 'Contatori delle prestazioni: provo lodctr /R'
    & (Join-Path $env:windir 'System32\lodctr.exe') /R 2>&1 | Out-Null
    $w = Join-Path $env:windir 'SysWOW64\lodctr.exe'
    if (Test-Path -LiteralPath $w) { & $w /R 2>&1 | Out-Null }
    & (Join-Path $env:windir 'System32\wbem\winmgmt.exe') /resyncperf 2>&1 | Out-Null
    Start-Sleep 20
    if (ContatoriOk) { Log 'Contatori delle prestazioni riparati (lodctr /R)'; return [pscustomobject]@{ Ok = $true; Riparati = $true; Testo = 'non funzionavano, riparati' } }
    Log 'Contatori delle prestazioni: NON riparati, forse serve un riavvio del PC'
    [pscustomobject]@{ Ok = $false; Riparati = $false; Testo = 'non funzionano neanche dopo la riparazione: riavvia il PC; se resta cosi la diagnosi non puo misurare CPU e disco' }
}
# Risultato dell'ultima manutenzione SQL notturna
function UltimaSQL {
    $l = Join-Path (CartellaManutenzione) ('sql_' + $env:COMPUTERNAME + '.txt')
    if (-not (Test-Path -LiteralPath $l)) { return $null }
    $righe = @(Get-Content -LiteralPath $l)
    $i = -1
    for ($k = $righe.Count - 1; $k -ge 0; $k--) { if ($righe[$k] -match 'INIZIO manutenzione') { $i = $k; break } }
    $ultima = @(if ($i -ge 0) { $righe[$i..($righe.Count - 1)] } else { $righe | Select-Object -Last 4 })
    $data = '?'
    if ($ultima.Count -gt 0) { $data = $ultima[0].Substring(0, [math]::Min(16, $ultima[0].Length)) }
    $finita = [bool]($ultima | Where-Object { $_ -match '===== FINE' })
    $problemi = @($ultima | Where-Object { $_ -match 'PROBLEMI|ERRORE' })
    $esito = 'tutto OK'
    if (-not $finita) { $esito = 'NON FINITA (forse il PC si e spento): ripeti dal menu: opzione 6, poi 1' }
    elseif ($problemi.Count -gt 0) { $esito = 'ATTENZIONE - ci sono problemi' }
    [pscustomobject]@{ Data = $data; Esito = $esito; Ok = ($finita -and $problemi.Count -eq 0); Righe = @($ultima | Where-Object { $_ -notmatch '=====' }) }
}
function NomeSystem { (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-18')).Translate([System.Security.Principal.NTAccount]).Value }
function PercorsoServizio($nome) {
    $s = Get-CimInstance Win32_Service -Filter ("Name='" + $nome + "'")
    if ($s -and $s.PathName -match '^"?([^"]+?\.exe)') { return $Matches[1] }
    return $null
}

# --- Dispositivi della cassa e PC principale ---
# che cosa e un dispositivo, dal nome scritto nell opzione 3 > 2
function TipoDispositivo($nome) {
    if ($nome -match 'paypod|cassa auto|contant|\bcpi\b|cash') { return 'PAYPOD' }
    if ($nome -match 'pos\b|bancomat|carte|pagament|ingenico|nexi|\bpax\b|sumup|worldline|verifone|satispay') { return 'POS' }
    if ($nome -match 'epson|stampant|fiscal|registrat|\brt\b|scontrin') { return 'STAMPANTE' }
    if ($nome -match 'principale|database|\bsql\b|server') { return 'SQL' }
    'ALTRO'
}
function MacEpson($mac) { [string]$mac -match '^(00-26-AB|64-EB-8C|AC-18-26|44-D2-44|38-1A-52|9C-AE-D3|A4-EE-57|B0-E8-92|DC-CD-2F|E0-BB-9E|F8-D0-27|00-00-48)' }
# apparecchi che si riconoscono dalla scheda di rete: POS Ingenico, cassa automatica Paypod
function MacPos($mac) { [string]$mac -match '^(54-E1-40|B4-00-16|00-03-81|54-7F-54|F8-43-60|10-1E-DA|38-EF-E3|44-D4-7F)' }
function MacPaypod($mac) { [string]$mac -match '^00-19-B8' }
function IpMiei { @(Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { [string]$_.IPAddress }) }
function IpLocale($ip) { $ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.)' }
# SQL Server Browser risponde con le istanze SQL di un PC e la loro porta (anche se la porta non e 1433)
function CercaSql($ip) {
    $u = New-Object System.Net.Sockets.UdpClient
    try {
        $u.Client.ReceiveTimeout = 1500
        $u.Connect($ip, 1434)
        [void]$u.Send([byte[]](3), 1)
        $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
        $b = $u.Receive([ref]$ep)
        $t = [Text.Encoding]::ASCII.GetString($b, 3, $b.Length - 3)
        foreach ($p in ($t -split ';;')) {
            $x = $p -split ';'; $h = @{}
            for ($i = 0; $i -lt $x.Count - 1; $i += 2) { $h[$x[$i]] = $x[$i + 1] }
            if ($h['InstanceName']) { [pscustomobject]@{ Pc = [string]$h['ServerName']; Istanza = [string]$h['InstanceName']; Porta = [string]$h['tcp'] } }
        }
    } catch { } finally { $u.Close() }
}
# PC principale (quello con il database), solo sulle casse secondarie: scritto dall opzione 10 o visto dal registratore (NOME|IP|PORTA)
function Principale {
    if (@(Istanze).Count -gt 0) { return $null }
    $f = Join-Path (CartellaManutenzione) 'principale.txt'
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    $p = @(([string](Get-Content -LiteralPath $f -TotalCount 1)) -split '\|')
    if (-not $p[0].Trim()) { return $null }
    $porta = '1433'; if ($p.Count -ge 3 -and $p[2].Trim() -match '^\d+$') { $porta = $p[2].Trim() }
    $ip = ''; if ($p.Count -ge 2) { $ip = $p[1].Trim() }
    # il nome vince: se il principale cambia IP, il nome resta
    try { $a = @([System.Net.Dns]::GetHostAddresses($p[0].Trim()) | Where-Object { $_.AddressFamily -eq 'InterNetwork' }) | Select-Object -First 1; if ($a) { $ip = $a.IPAddressToString } } catch { }
    [pscustomobject]@{ Nome = $p[0].Trim(); Ip = $ip; Porta = $porta }
}
function SalvaPrincipale($nome, $ip, $porta) {
    $f = Join-Path (CartellaManutenzione) 'principale.txt'
    $r = [string]$nome + '|' + $ip + '|' + $porta
    if ((Test-Path -LiteralPath $f) -and ([string](Get-Content -LiteralPath $f -TotalCount 1)) -eq $r) { return }
    Set-Content -LiteralPath $f -Value $r -Encoding ASCII
    if ($?) { Log ('PC principale (database): ' + $nome + ' ' + $ip + ' porta ' + $porta) }
}
# il POS scritto nelle impostazioni di TS Retail (FrontEnd\POSConfig\TSRetailPOSPayment.config): indirizzo, porta e tempi. Lo leggo soltanto, non lo cambio mai
function PosTsRetail {
    $c = @(Get-Process | Where-Object { [string]$_.Path -match 'TeamSystem|TSRetail|TS Retail' -and [string]$_.Path -notmatch 'Microsoft SQL Server' } | ForEach-Object { Split-Path $_.Path })
    $c += @(foreach ($x in @(CartelleCassa)) { Get-Item -Path (Join-Path $x 'FrontEnd'), (Join-Path $x '*\FrontEnd') | ForEach-Object { $_.FullName } })
    foreach ($x in @($c | Select-Object -Unique)) {
        $f = Join-Path $x 'POSConfig\TSRetailPOSPayment.config'; if (-not (Test-Path -LiteralPath $f)) { continue }
        $h = @{}; $righe = @(Get-Content -LiteralPath $f | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -match '^\w+\s*=' })
        foreach ($r in $righe) { $k, $v = $r -split '\s*=\s*', 2; $h[$k.ToUpper()] = $v }
        $ip = $null; if (-not [System.Net.IPAddress]::TryParse([string]$h['HOST'], [ref]$ip) -or -not ((IpLocale $ip.ToString()) -or ($env:REG_TEST -eq '1' -and $ip.ToString() -like '127.*'))) { continue }
        $att = 0; if ([string]$h['STOPWATCH_TIMER'] -match '^\d{4,7}$') { $att = [int]([int]$h['STOPWATCH_TIMER'] / 1000) }
        return [pscustomobject]@{ Ip = $ip.ToString(); Porta = $(if ([string]$h['PORT'] -match '^\d{1,5}$') { $h['PORT'] } else { '' }); Attesa = $att; Righe = $righe; File = $f }
    }
}
# la stampante scritta nelle impostazioni di EpsonFpMate (solo se in rete c e davvero una Epson a quell indirizzo)
function StampanteFpMate {
    foreach ($f in @(Get-Item -Path (Join-Path $env:ProgramData 'EPSON\EpsonFpMate\Settings.xml'), (Join-Path $env:SystemDrive '\Users\*\AppData\Local\VirtualStore\ProgramData\EPSON\EpsonFpMate\Settings.xml') | Sort-Object LastWriteTime -Descending)) {
        $io = @(IpMiei)
        foreach ($m in [regex]::Matches([string](Get-Content -LiteralPath $f.FullName -Raw), '(?<![\d.])\d{1,3}(\.\d{1,3}){3}(?![\d.])')) {
            $ip = $m.Value; $x = $null; if ($io -contains $ip -or -not (IpLocale $ip) -or -not [System.Net.IPAddress]::TryParse($ip, [ref]$x)) { continue }
            if (MacEpson (SchedaRete $ip)) { return $ip }
        }
    }
}
# apparecchi della rete con cui parla adesso TS Retail (o visti dal registratore, o scritti nelle impostazioni) e non ancora in elenco: aiuta a trovare l IP di POS, stampante, Paypod.
# Tipo = che cosa sembra (POS carte, Stampante fiscale, Cassa automatica Paypod); Da = da dove lo so
function ApparecchiCassa {
    $noti = @(LeggiDispositivi | ForEach-Object { $_.Ip }) + @(IpMiei)
    $pr = Principale; if ($pr) { $noti += $pr.Ip }
    $v = [ordered]@{}; $tipi = @{}
    $pids = @(Get-Process | Where-Object { [string]$_.Path -match 'TeamSystem|TSRetail|TS Retail|Paypod' -and [string]$_.Path -notmatch 'Microsoft SQL Server' } | ForEach-Object { $_.Id })
    foreach ($c in @(Get-NetTCPConnection -State Established, SynSent, CloseWait | Where-Object { $pids -contains $_.OwningProcess })) { $v[[string]$c.RemoteAddress] = [string]$c.RemotePort }
    $f = Join-Path (CartellaManutenzione) 'blocchi\apparecchi.txt'
    if (Test-Path -LiteralPath $f) { foreach ($r in @(Get-Content -LiteralPath $f)) { $p = @($r -split '\|'); if ($p.Count -ge 4 -and $p[3]) { $tipi[$p[0]] = $p[3]; $v[$p[0]] = $p[1] }; if ($p.Count -ge 2 -and -not $v.Contains($p[0])) { $v[$p[0]] = $p[1] } } }
    $da = @{}
    $x = PosTsRetail; if ($x) { $tipi[$x.Ip] = 'POS carte'; $da[$x.Ip] = 'nelle impostazioni di TS Retail il POS e'; if (-not $v.Contains($x.Ip) -or $x.Porta) { $v[$x.Ip] = $x.Porta } }
    $x = StampanteFpMate; if ($x) { $tipi[$x] = 'Stampante fiscale'; $da[$x] = 'nelle impostazioni di EpsonFpMate la stampante e'; if (-not $v.Contains($x)) { $v[$x] = '' } }
    foreach ($ip in @($v.Keys)) {
        if (-not (IpLocale $ip) -or $noti -contains $ip -or $v[$ip] -eq '1433') { continue }
        if (-not $tipi[$ip]) { $m = SchedaRete $ip; $tipi[$ip] = $(if (MacEpson $m) { 'Stampante fiscale' } elseif (MacPos $m) { 'POS carte' } elseif (MacPaypod $m) { 'Cassa automatica Paypod' } else { '' }) }
        [pscustomobject]@{ Ip = $ip; Porta = $v[$ip]; Tipo = [string]$tipi[$ip]; Da = [string]$da[$ip] }
    }
}

# --- Problemi della cassa registrati (C:\Manutenzione\blocchi\problemi.csv): blocchi, chiusure, errori, rete, SQL ---
function FileProblemi { Join-Path (CartellaManutenzione) 'blocchi\problemi.csv' }
function ScriviProblema($quando, $tipo, $sec, $colpa, $testo, $cart) {
    $f = FileProblemi
    $riga = @($quando.ToString('yyyy-MM-dd HH:mm:ss'), $tipo, [int]$sec, $colpa, (([string]$testo -replace '"', "'") -replace '[;\s]+', ' ').Trim(), $cart) -join ';'
    for ($i = 0; $i -lt 10; $i++) {
        try {
            if (-not (Test-Path -LiteralPath $f)) { New-Item -ItemType Directory -Force -Path (Split-Path $f) | Out-Null; Set-Content -LiteralPath $f -Value 'Quando;Tipo;Sec;Colpa;Testo;Cartella' -Encoding UTF8 -ErrorAction Stop }
            Add-Content -LiteralPath $f -Value $riga -Encoding UTF8 -ErrorAction Stop; return
        } catch { Start-Sleep -Milliseconds 200 }
    }
}
function LeggiProblemi($da, $a) {
    $f = FileProblemi
    if (-not (Test-Path -LiteralPath $f)) { return }
    if (-not $a) { $a = (Get-Date).AddDays(1) }
    foreach ($r in @(Import-Csv -LiteralPath $f -Delimiter ';' -Encoding UTF8)) {
        $q = [datetime]::MinValue
        if (-not [datetime]::TryParseExact([string]$r.Quando, 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$q)) { continue }
        if ($q -ge $da -and $q -le $a) { [pscustomobject]@{ Quando = $q; Tipo = [string]$r.Tipo; Sec = [int]$r.Sec; Colpa = [string]$r.Colpa; Testo = [string]$r.Testo; Cartella = [string]$r.Cartella } }
    }
}
# attese normali (TS Retail fermo mentre il cliente paga): non sono problemi, solo un conto per giorno (Giorno;Chi;Volte;Secondi;Max)
function ContaAttesa($quando, $chi, $sec) {
    $f = Join-Path (Split-Path (FileProblemi)) 'attese.csv'; $g = $quando.ToString('yyyy-MM-dd')
    $v = @(if (Test-Path -LiteralPath $f) { Import-Csv -LiteralPath $f -Delimiter ';' }); $x = @($v | Where-Object { $_.Giorno -eq $g -and $_.Chi -eq $chi }) | Select-Object -First 1
    if ($x) { $x.Volte = [int]$x.Volte + 1; $x.Secondi = [int]$x.Secondi + $sec; $x.Max = [math]::Max([int]$x.Max, $sec) } else { $v += [pscustomobject]@{ Giorno = $g; Chi = $chi; Volte = 1; Secondi = $sec; Max = $sec } }
    @('Giorno;Chi;Volte;Secondi;Max') + @($v | Select-Object -Last 200 | ForEach-Object { @($_.Giorno, $_.Chi, $_.Volte, $_.Secondi, $_.Max) -join ';' }) | Set-Content -LiteralPath $f -Encoding ASCII
}
function RigheAttese($da, $a) {
    $f = Join-Path (Split-Path (FileProblemi)) 'attese.csv'
    if (-not (Test-Path -LiteralPath $f)) { return }
    if (-not $a) { $a = (Get-Date).AddDays(1) }
    $v = @(Import-Csv -LiteralPath $f -Delimiter ';' | Where-Object { $_.Giorno -ge $da.ToString('yyyy-MM-dd') -and $_.Giorno -le $a.ToString('yyyy-MM-dd') })
    foreach ($g in @($v | Group-Object Chi)) {
        $n = ($g.Group | Measure-Object Volte -Sum).Sum; $s = ($g.Group | Measure-Object Secondi -Sum).Sum; $m = ($g.Group | ForEach-Object { [int]$_.Max } | Measure-Object -Maximum).Maximum
        if ($n) { $(if ($g.Name -eq 'AVVIO') { 'Apertura di TS Retail (finestra ferma mentre carica): ' } else { 'Attese normali di ' + $g.Name + ' (TS Retail resta fermo mentre il cliente paga): ' }) + $n + ', in media ' + [math]::Round($s / $n) + ' s, la piu lunga ' + $m + ' s' }
    }
}
function RiassuntoProblemi($lista) {
    foreach ($g in @($lista | Group-Object Tipo | Sort-Object Count -Descending)) {
        $colpe = @($g.Group | Group-Object Colpa | Sort-Object Count -Descending | ForEach-Object { $_.Name + ' ' + $_.Count }) -join ', '
        $g.Name + ': ' + $g.Count + '   (' + $colpe + ')'
    }
    FunzioniFerme $lista
}
# in quali funzioni di TS Retail si e fermato, e quante volte (lo scrive il registratore)
function FunzioniFerme($lista) {
    $f = @(foreach ($p in $lista) { if ([string]$p.Testo -match 'Era nella funzione ([^:(]+?)(?: \(.+?\))?: |\(funzione (.+?)\)\.') { $(if ($Matches[1]) { $Matches[1] } else { $Matches[2] }) } })
    if ($f.Count) { 'Dove si ferma TS Retail (funzioni del programma): ' + (@($f | Group-Object | Sort-Object Count -Descending | Select-Object -First 5 | ForEach-Object { $_.Name + ' ' + $_.Count + $(if ($_.Count -eq 1) { ' volta' } else { ' volte' }) }) -join ', ') }
}
function RigaProblema($p) { $p.Quando.ToString('dd/MM HH:mm:ss') + '  ' + $p.Tipo + $(if ($p.Sec -gt 0) { ' ' + $p.Sec + ' s' } else { '' }) + '  [' + $p.Colpa + ']  ' + $p.Testo }
# --- Firewall: regole che bloccano la cassa e dispositivi del negozio ---
# Le regole che BLOCCANO nascono da sole quando qualcuno tocca "Annulla" nella domanda del firewall, e vincono su quelle che permettono
function RegoleCheBloccano {
    foreach ($r in @(Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True)) {
        $p = [string]($r | Get-NetFirewallApplicationFilter).Program
        if ($p -match 'TeamSystem|TSRetail|TS Retail|RunPortal|Paypod|Epson|sqlservr\.exe|sqlbrowser\.exe|AnyDesk') { [pscustomobject]@{ Nome = [string]$r.DisplayName; Id = [string]$r.Name; Programma = $p } }
    }
}
function TogliRegoleCheBloccano { foreach ($r in @(RegoleCheBloccano)) { Disable-NetFirewallRule -Name $r.Id; if ($?) { $r } } }
# POS, stampante e Paypod possono chiamare loro questo PC (es. il POS che manda l esito): permesso solo ai loro indirizzi
function RegolaDispositivi {
    Get-NetFirewallRule -DisplayName 'Negozio - Dispositivi' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    $ip = @(LeggiDispositivi | ForEach-Object { $x = $null; if ([System.Net.IPAddress]::TryParse($_.Ip, [ref]$x)) { $x.ToString() } } | Select-Object -Unique)
    if ($ip.Count) { New-NetFirewallRule -DisplayName 'Negozio - Dispositivi' -Direction Inbound -RemoteAddress $ip -Action Allow -Profile Any | Out-Null }
    $ip.Count
}
# cartelle dei programmi della cassa (TeamSystem, TS Retail, Paypod)
function CartelleCassa {
    $pf = $env:ProgramFiles; $pf86 = ${env:ProgramFiles(x86)}
    $radici = @('C:\', 'D:\', $pf, $pf86, $env:ProgramData, "$pf\Common Files", "$pf86\Common Files") | Where-Object { $_ -and (Test-Path $_) }
    $c = @()
    foreach ($r in $radici) { foreach ($m in '*TeamSystem*', '*TSRetail*', '*TS Retail*', '*Paypod*') { $c += @(Get-ChildItem -LiteralPath $r -Directory -Filter $m | ForEach-Object { $_.FullName }) } }
    if ($env:CARTELLE_EXTRA) { $c += @($env:CARTELLE_EXTRA -split ';' | Where-Object { $_ -and (Test-Path $_) }) }
    @($c | Where-Object { $_ } | Sort-Object -Unique)
}

# --- SQL Server: istanze installate su questo PC ---
function Istanze {
    $k = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL'
    if (-not $k) { return }
    foreach ($p in @($k.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' })) {
        $id = [string]$p.Value
        $mag = 0
        if ($id -match '^MSSQL(\d+)\.') { $mag = [int]$Matches[1] }
        $chiave = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\' + $id
        $st = Get-ItemProperty ($chiave + '\Setup')
        $srv = '.\' + $p.Name
        $svc = 'MSSQL$' + $p.Name
        if ($p.Name -eq 'MSSQLSERVER') { $srv = '.'; $svc = 'MSSQLSERVER' }
        $ver = $NOMI_VER[$mag]
        if (-not $ver) { $ver = [string]$mag }
        [pscustomobject]@{
            Nome = $p.Name; Id = $id; Mag = $mag; Versione = $ver; Edizione = [string]$st.Edition
            Lingua = [int]$st.Language; Patch = [string]$st.PatchLevel; Server = $srv
            Exe = (PercorsoServizio $svc); DataRoot = [string]$st.SQLDataRoot; Chiave = $chiave
        }
    }
}

# --- SQL Server: connessione (Windows, oppure password di sa se serve) ---
function Connetti($i, $chiediSa, $soloLettura) {
    try {
        $cn = New-Object System.Data.SqlClient.SqlConnection ('Server=' + $i.Server + ';Database=master;Integrated Security=True;Connect Timeout=15;Application Name=Manutenzione negozi')
        $cn.Open()
        if ($soloLettura) { return $cn }
        if ([int](SqlValore $cn "SELECT IS_SRVROLEMEMBER('sysadmin')") -eq 1) { return $cn }
        $cn.Close()
    } catch { }
    if (-not $chiediSa) { return $null }
    if ($AUTO) { Write-Host ('       ' + $i.Server + ': serve la password di sa, in modalita automatica non viene chiesta'); return $null }
    $pw = Read-Host ('       Password di sa per ' + $i.Server + ' (INVIO per saltare)') -AsSecureString
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($pw))
    if (-not $plain) { return $null }
    $b = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
    $b['Data Source'] = $i.Server; $b['Initial Catalog'] = 'master'; $b['User ID'] = 'sa'; $b['Password'] = $plain; $b['Connect Timeout'] = 15; $b['Application Name'] = 'Manutenzione negozi'
    try { $cn = New-Object System.Data.SqlClient.SqlConnection ($b.ConnectionString); $cn.Open(); return $cn }
    catch { Write-Host '       Connessione non riuscita: password sbagliata, utente sa disattivato o SQL spento'; return $null }
}
function SqlValore($cn, $q) { $c = $cn.CreateCommand(); $c.CommandTimeout = 0; $c.CommandText = $q; return $c.ExecuteScalar() }
function SqlEsegui($cn, $q, $timeout) {
    $c = $cn.CreateCommand()
    $c.CommandTimeout = 0
    if ($timeout) { $c.CommandTimeout = $timeout }
    $c.CommandText = $q
    [void]$c.ExecuteNonQuery()
}
# restituisce SEMPRE un array di righe (ogni riga = array di colonne): usare  $r = SqlRighe ...  (senza @())
function SqlRighe($cn, $q) {
    $c = $cn.CreateCommand(); $c.CommandTimeout = 0; $c.CommandText = $q
    $out = New-Object System.Collections.ArrayList
    $rd = $c.ExecuteReader()
    try { while ($rd.Read()) { $r = New-Object object[] $rd.FieldCount; [void]$rd.GetValues($r); [void]$out.Add($r) } } finally { $rd.Close() }
    return , ($out.ToArray())
}
# restituisce SEMPRE un array con la prima colonna
function SqlColonna($cn, $q) {
    $v = New-Object System.Collections.Generic.List[string]
    foreach ($r in (SqlRighe $cn $q)) { $v.Add([string]$r[0]) }
    return , ($v.ToArray())
}
function Q($nome) { '[' + ([string]$nome).Replace(']', ']]') + ']' }
function DisattivaAutoClose($cn) {
    $fatti = New-Object System.Collections.Generic.List[string]
    foreach ($x in (SqlColonna $cn "SELECT name FROM sys.databases WHERE database_id > 4 AND state_desc = 'ONLINE' AND (is_auto_close_on = 1 OR is_auto_shrink_on = 1)")) {
        try { SqlEsegui $cn ('ALTER DATABASE ' + (Q $x) + ' SET AUTO_CLOSE OFF; ALTER DATABASE ' + (Q $x) + ' SET AUTO_SHRINK OFF;') 60; $fatti.Add($x) }
        catch { Write-Host ('       ' + $x + ': AUTO_CLOSE non modificato - ' + $_.Exception.Message) }
    }
    return , ($fatti.ToArray())
}
# VLF = pezzi interni del file di log. Con troppi pezzi (oltre 1000) SQL parte piano e le scritture rallentano.
# Colonne: database, VLF, modello recupero, attesa log, file di log, MB log, nome file log (serve SQL 2016 SP2 o piu nuovo)
$Q_VLF = "SELECT d.name, COUNT(*), d.recovery_model_desc, d.log_reuse_wait_desc, " +
    "(SELECT COUNT(*) FROM sys.master_files f WHERE f.database_id = d.database_id AND f.type = 1), " +
    "(SELECT SUM(CAST(f.size AS bigint)) * 8 / 1024 FROM sys.master_files f WHERE f.database_id = d.database_id AND f.type = 1), " +
    "(SELECT TOP 1 f.name FROM sys.master_files f WHERE f.database_id = d.database_id AND f.type = 1) " +
    "FROM sys.databases d CROSS APPLY sys.dm_db_log_info(d.database_id) l " +
    "WHERE d.database_id > 4 AND d.state_desc = 'ONLINE' AND d.is_read_only = 0 " +
    "GROUP BY d.name, d.database_id, d.recovery_model_desc, d.log_reuse_wait_desc ORDER BY d.name"
function SistemaVlf($cn) {
    $fatti = New-Object System.Collections.Generic.List[string]
    $soglia = 1000
    if ($env:VLF_SOGLIA) { $soglia = [int]$env:VLF_SOGLIA }
    $righe = @()
    try { $righe = SqlRighe $cn $Q_VLF } catch { return , ($fatti.ToArray()) }
    foreach ($r in $righe) {
        $db = [string]$r[0]; $n = [int]$r[1]; $fn = [string]$r[6]
        if ($n -le $soglia) { continue }
        if ([string]$r[2] -ne 'SIMPLE') { $fatti.Add($db + ': log con ' + $n + ' VLF, non toccato perche il database e in ' + $r[2]); continue }
        if ([int]$r[4] -ne 1 -or @('NOTHING', 'CHECKPOINT') -notcontains [string]$r[3]) { $fatti.Add($db + ': log con ' + $n + ' VLF, non toccato adesso (log in uso: ' + $r[3] + ')'); continue }
        $mb = [int64]$r[5]
        $giusto = [math]::Max(256, [math]::Min($mb, 8192))
        $nf = "N'" + $fn.Replace("'", "''") + "'"
        try {
            $cn.ChangeDatabase($db)
            foreach ($k in 1, 2) { SqlEsegui $cn 'CHECKPOINT' 600; SqlEsegui $cn ('DBCC SHRINKFILE (' + $nf + ', 1) WITH NO_INFOMSGS') 600 }
            $ora = [int64](SqlValore $cn 'SELECT SUM(CAST(size AS bigint)) * 8 / 1024 FROM sys.database_files WHERE type = 1')
            if ($ora -lt $giusto) { SqlEsegui $cn ('ALTER DATABASE ' + (Q $db) + ' MODIFY FILE (NAME = ' + $nf + ', SIZE = ' + $giusto + 'MB)') 900 }
            $dopo = [int](SqlValore $cn 'SELECT COUNT(*) FROM sys.dm_db_log_info(DB_ID())')
            $fatti.Add($db + ': log riorganizzato, VLF da ' + $n + ' a ' + $dopo + ' (log ' + $mb + ' MB -> ' + [math]::Max($ora, $giusto) + ' MB)')
        } catch { $fatti.Add('ERRORE riorganizzazione log ' + $db + ': ' + $_.Exception.Message) }
        finally { try { $cn.ChangeDatabase('master') } catch { } }
    }
    return , ($fatti.ToArray())
}
# Dopo un aggiornamento di .NET Windows deve ricompilare i programmi (TS Retail compreso): lo faccio di notte,
# cosi la mattina la cassa parte subito invece di farlo mentre si lavora
function OttimizzaNet {
    $t0 = Get-Date
    foreach ($d in @('Framework64', 'Framework')) {
        $e = Join-Path $env:WINDIR ('Microsoft.NET\' + $d + '\v4.0.30319\ngen.exe')
        if (Test-Path -LiteralPath $e) { & $e executeQueuedItems /nologo /silent | Out-Null }
    }
    $sec = [math]::Round(((Get-Date) - $t0).TotalSeconds)
    if ($sec -ge 60) { Log ('Programmi .NET ricompilati dopo un aggiornamento (' + $sec + ' secondi)') }
    return $sec
}
# Crescita dei file a 64 MB (non a 1 MB o a percentuale) e verifica pagine CHECKSUM, con copia dei valori originali
function SistemaFileSql($cn, $server) {
    $fatti = New-Object System.Collections.Generic.List[string]
    $fb = Join-Path (CartellaManutenzione) 'backup_originale\sql_file.xml'
    $vecchi = @(); if (Test-Path -LiteralPath $fb) { $vecchi = @(Import-Clixml -LiteralPath $fb) }
    $nuovi = @()
    $file = SqlRighe $cn ("SELECT d.name, f.name, f.growth, f.is_percent_growth FROM sys.master_files f JOIN sys.databases d ON d.database_id = f.database_id " +
        "WHERE d.database_id > 4 AND d.state_desc = 'ONLINE' AND d.is_read_only = 0 AND f.growth > 0 AND (f.is_percent_growth = 1 OR f.growth < 8192)")
    $pv = SqlRighe $cn "SELECT name, page_verify_option_desc FROM sys.databases WHERE database_id > 4 AND state_desc = 'ONLINE' AND is_read_only = 0 AND page_verify_option_desc <> 'CHECKSUM'"
    foreach ($r in $file) {
        $db = [string]$r[0]; $fn = [string]$r[1]
        if (-not @($vecchi + $nuovi | Where-Object { $_.Istanza -eq $server -and $_.Db -eq $db -and $_.File -eq $fn }).Count) { $nuovi += [pscustomobject]@{ Istanza = $server; Db = $db; File = $fn; Crescita = [int64]$r[2]; Percento = [bool]$r[3]; Verifica = $null } }
    }
    foreach ($r in $pv) {
        $db = [string]$r[0]
        if (-not @($vecchi + $nuovi | Where-Object { $_.Istanza -eq $server -and $_.Db -eq $db -and $_.Verifica }).Count) { $nuovi += [pscustomobject]@{ Istanza = $server; Db = $db; File = $null; Crescita = 0; Percento = $false; Verifica = [string]$r[1] } }
    }
    if ($nuovi.Count -gt 0 -and (Test-Path -LiteralPath (Split-Path $fb))) { @($vecchi + $nuovi) | Export-Clixml -LiteralPath $fb }
    foreach ($r in $file) {
        $db = [string]$r[0]; $fn = [string]$r[1]
        try { SqlEsegui $cn ('ALTER DATABASE ' + (Q $db) + " MODIFY FILE (NAME = N'" + $fn.Replace("'", "''") + "', FILEGROWTH = 64MB)") 120; $fatti.Add($db + ' (' + $fn + '): crescita file a 64 MB') }
        catch { $fatti.Add('ERRORE crescita ' + $db + ' (' + $fn + '): ' + $_.Exception.Message) }
    }
    foreach ($r in $pv) {
        $db = [string]$r[0]
        try { SqlEsegui $cn ('ALTER DATABASE ' + (Q $db) + ' SET PAGE_VERIFY CHECKSUM') 120; $fatti.Add($db + ': verifica pagine CHECKSUM (era ' + [string]$r[1] + ')') }
        catch { $fatti.Add('ERRORE verifica pagine ' + $db + ': ' + $_.Exception.Message) }
    }
    return , ($fatti.ToArray())
}
# Diritto di Windows "Esecuzione attivita di manutenzione volume" (SQL ingrandisce i file subito, senza riempirli di zeri)
function DirittoVolume($account, $aggiungi) {
    if (-not ('DirittiLsa' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DirittiLsa {
    [StructLayout(LayoutKind.Sequential)] struct LSA_UNICODE_STRING { public UInt16 Length; public UInt16 MaximumLength; public IntPtr Buffer; }
    [StructLayout(LayoutKind.Sequential)] struct LSA_OBJECT_ATTRIBUTES { public int Length; public IntPtr RootDirectory; public IntPtr ObjectName; public int Attributes; public IntPtr SecurityDescriptor; public IntPtr SecurityQualityOfService; }
    [DllImport("advapi32.dll")] static extern uint LsaOpenPolicy(IntPtr SystemName, ref LSA_OBJECT_ATTRIBUTES ObjectAttributes, int DesiredAccess, out IntPtr PolicyHandle);
    [DllImport("advapi32.dll")] static extern uint LsaAddAccountRights(IntPtr PolicyHandle, byte[] AccountSid, LSA_UNICODE_STRING[] UserRights, int CountOfRights);
    [DllImport("advapi32.dll")] static extern uint LsaRemoveAccountRights(IntPtr PolicyHandle, byte[] AccountSid, bool AllRights, LSA_UNICODE_STRING[] UserRights, int CountOfRights);
    [DllImport("advapi32.dll")] static extern uint LsaClose(IntPtr PolicyHandle);
    [DllImport("advapi32.dll")] static extern int LsaNtStatusToWinError(uint Status);
    public static int Cambia(byte[] sid, string diritto, bool aggiungi) {
        LSA_OBJECT_ATTRIBUTES oa = new LSA_OBJECT_ATTRIBUTES();
        oa.Length = Marshal.SizeOf(typeof(LSA_OBJECT_ATTRIBUTES));
        IntPtr h;
        uint r = LsaOpenPolicy(IntPtr.Zero, ref oa, 0x000F0FFF, out h);
        if (r != 0) return LsaNtStatusToWinError(r);
        LSA_UNICODE_STRING[] u = new LSA_UNICODE_STRING[1];
        u[0].Buffer = Marshal.StringToHGlobalUni(diritto);
        u[0].Length = (UInt16)(diritto.Length * 2);
        u[0].MaximumLength = (UInt16)((diritto.Length + 1) * 2);
        try { r = aggiungi ? LsaAddAccountRights(h, sid, u, 1) : LsaRemoveAccountRights(h, sid, false, u, 1); }
        finally { Marshal.FreeHGlobal(u[0].Buffer); LsaClose(h); }
        return r == 0 ? 0 : LsaNtStatusToWinError(r);
    }
}
'@
    }
    $sid = (New-Object System.Security.Principal.NTAccount($account)).Translate([System.Security.Principal.SecurityIdentifier])
    $b = New-Object byte[] $sid.BinaryLength
    $sid.GetBinaryForm($b, 0)
    return [DirittiLsa]::Cambia($b, 'SeManageVolumePrivilege', [bool]$aggiungi)
}
# Impostazioni di SQL consigliate anche dalla guida TeamSystem: soglia parallelismo 50, optimize for ad hoc, inizializzazione veloce dei file
# (i valori originali vanno in backup_originale\sql_config.xml)
function SistemaConfigSql($cn, $i) {
    $fatti = New-Object System.Collections.Generic.List[string]
    $server = $i.Server
    $fb = Join-Path (CartellaManutenzione) 'backup_originale\sql_config.xml'
    $vecchi = @(); if (Test-Path -LiteralPath $fb) { $vecchi = @(Import-Clixml -LiteralPath $fb) }
    $v = @{}
    foreach ($x in (SqlRighe $cn "SELECT name, CAST(value AS int) FROM sys.configurations WHERE name IN ('show advanced options', 'cost threshold for parallelism', 'optimize for ad hoc workloads', 'blocked process threshold (s)')")) { $v[[string]$x[0]] = [int]$x[1] }
    $ifi = ''
    try { $ifi = [string](SqlValore $cn "SELECT TOP 1 instant_file_initialization_enabled FROM sys.dm_server_services WHERE filename LIKE '%sqlservr.exe%'") } catch { }
    $svc = 'MSSQL$' + $i.Nome
    if ($i.Nome -eq 'MSSQLSERVER') { $svc = 'MSSQLSERVER' }
    $account = [string](Get-CimInstance Win32_Service -Filter ("Name='" + $svc + "'")).StartName
    $dare = ($ifi -eq 'N' -and $account -and $account -notmatch '^(LocalSystem|NT AUTHORITY\\SYSTEM)$')
    $orig = @($vecchi | Where-Object { $_.Istanza -eq $server }) | Select-Object -First 1
    if (-not $orig -and (Test-Path -LiteralPath (Split-Path $fb))) {
        $orig = [pscustomobject]@{ Istanza = $server; Avanzate = $v['show advanced options']; Soglia = $v['cost threshold for parallelism']; AdHoc = $v['optimize for ad hoc workloads']; Ifi = $ifi; Account = $account; Concesso = $dare; Blocchi = $v['blocked process threshold (s)'] }
        @($vecchi + $orig) | Export-Clixml -LiteralPath $fb
    } elseif ($orig -and -not $orig.PSObject.Properties['Blocchi']) {
        # copia fatta da una versione vecchia del file: aggiungo questo valore (ancora originale)
        $orig | Add-Member -NotePropertyName Blocchi -NotePropertyValue $v['blocked process threshold (s)']
        @($vecchi) | Export-Clixml -LiteralPath $fb
    }
    $q = ''
    if ($v['cost threshold for parallelism'] -eq 5) { $q += "EXEC sp_configure 'cost threshold for parallelism', 50; "; $fatti.Add('soglia parallelismo 50 (era 5)') }
    if ($v['optimize for ad hoc workloads'] -eq 0) { $q += "EXEC sp_configure 'optimize for ad hoc workloads', 1; "; $fatti.Add('optimize for ad hoc workloads attivo') }
    if ($q) {
        try {
            SqlEsegui $cn ("EXEC sp_configure 'show advanced options', 1; RECONFIGURE; " + $q + 'RECONFIGURE;') 120
            if ($v['show advanced options'] -eq 0) { SqlEsegui $cn "EXEC sp_configure 'show advanced options', 0; RECONFIGURE;" 120 }
        } catch { $fatti.Clear(); $fatti.Add('ERRORE impostazioni SQL: ' + $_.Exception.Message) }
    }
    if ($dare) {
        try {
            $e = DirittoVolume $account $true
            if ($e -eq 0) { $fatti.Add('inizializzazione veloce dei file concessa a ' + $account + ' (attiva dal prossimo avvio del PC)') }
            else { $fatti.Add('ERRORE inizializzazione veloce dei file: codice ' + $e) }
        } catch { $fatti.Add('ERRORE inizializzazione veloce dei file: ' + $_.Exception.Message) }
    }
    return , ($fatti.ToArray())
}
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
            "ADD EVENT sqlserver.error_reported(" + $az + " WHERE ([severity] >= 13 AND [error_number] <> 1205 AND " + $noi + ")), " +
            "ADD EVENT sqlserver.rpc_completed(" + $az + " WHERE (([duration] >= 8000000 OR ([duration] >= 3000000 AND [result] = 2)) AND " + $noi + ")), " +
            "ADD EVENT sqlserver.sql_batch_completed(" + $az + " WHERE (([duration] >= 8000000 OR ([duration] >= 3000000 AND [result] = 2)) AND " + $noi + ")) " +
            "ADD TARGET package0.event_file(SET filename = N'negozio_problemi.xel', max_file_size = (5), max_rollover_files = (3)) " +
            "WITH (MAX_MEMORY = 2048 KB, EVENT_RETENTION_MODE = ALLOW_SINGLE_EVENT_LOSS, MAX_DISPATCH_LATENCY = 5 SECONDS, STARTUP_STATE = ON)") 60
    }
    if ([int](SqlValore $cn ("SELECT COUNT(*) FROM sys.dm_xe_sessions WHERE name = N'" + $SESSIONE_SQL + "'")) -eq 0) { SqlEsegui $cn ('ALTER EVENT SESSION [' + $SESSIONE_SQL + '] ON SERVER STATE = START') 60 }
    'OK'
}
function Accorcia($t, $n) { $t = ([string]$t -replace '\s+', ' ').Trim(); if ($t.Length -gt $n) { $t.Substring(0, $n) + '...' } else { $t } }
# problemi registrati da SQL tra $da e $a: Quando, Tipo, Sec, Testo
function LeggiProblemiSql($cn, $da, $a) {
    # (senza CAST alcune versioni di SQL non trovano niente)
    $dove = ''
    if ([int](SqlValore $cn "SELECT CAST(SERVERPROPERTY('ProductMajorVersion') AS int)") -ge 14) { $dove = " WHERE CAST(timestamp_utc AS datetimeoffset) >= '" + $da.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss') + "+00:00'" }
    $out = New-Object System.Collections.Generic.List[object]
    $visti = @{}
    foreach ($r in (SqlRighe $cn ("SELECT CAST(event_data AS nvarchar(max)) FROM sys.fn_xe_file_target_read_file(N'negozio_problemi*.xel', NULL, NULL, NULL)" + $dove))) {
        try { $x = ([xml][string]$r[0]).event } catch { continue }
        $t = ([datetime]::Parse([string]$x.timestamp, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal)).ToLocalTime()
        if ($t -lt $da -or $t -gt $a) { continue }
        $d = @{}; foreach ($n in @($x.data | Where-Object { $_ })) { $d[[string]$n.name] = $n }
        $az = @{}; foreach ($n in @($x.action | Where-Object { $_ })) { $az[[string]$n.name] = [string]$n['value'].InnerText }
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
            'error_reported' { $out.Add([pscustomobject]@{ Quando = $t; Tipo = 'ERRORE SQL'; Sec = 0; Testo = ($chi + ': errore ' + $d['error_number']['value'].InnerText + ' - ' + (Accorcia $d['message']['value'].InnerText 200) + $(if ($sql) { ' | ' + $sql } else { '' })) }) }
            default {
                $sec = [math]::Round([double]$d['duration']['value'].InnerText / 1000000); $scad = ($d['result']['value'].InnerText -eq '2')
                $out.Add([pscustomobject]@{ Quando = $t.AddSeconds(-$sec); Tipo = $(if ($scad) { 'TEMPO SCADUTO' } else { 'RICHIESTA LENTA' }); Sec = $sec; Testo = ($chi + $(if ($scad) { ' ha smesso di aspettare la risposta dopo ' + $sec + ' s: ' } else { ' ha aspettato ' + $sec + ' s: ' }) + $sql) })
            }
        }
    }
    # una richiesta lenta perche bloccata da un altra cassa e gia nel blocco: non la ripeto
    $bl = @($out | Where-Object { $_.Tipo -eq 'BLOCCO TRA CASSE' })
    return , (@($out | Where-Object { $r = $_; $r.Tipo -ne 'RICHIESTA LENTA' -or -not @($bl | Where-Object { [math]::Abs(($_.Quando - $r.Quando).TotalSeconds) -le 8 }).Count } | Sort-Object Quando))
}
# cosa succede in SQL in questo momento: chi aspetta chi, richieste lente, transazioni lasciate aperte
function SqlAdesso($cn) {
    $q = "SELECT s.host_name, s.program_name, r.wait_type, r.total_elapsed_time / 1000, b.host_name, b.program_name, b.status, SUBSTRING(t.text, 1, 200), r.blocking_session_id " +
        "FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id OUTER APPLY sys.dm_exec_sql_text(r.sql_handle) t " +
        "LEFT JOIN sys.dm_exec_sessions b ON b.session_id = r.blocking_session_id AND r.blocking_session_id > 0 " +
        "WHERE s.is_user_process = 1 AND r.session_id <> @@SPID AND r.total_elapsed_time > 2000 AND s.program_name <> N'Manutenzione negozi'"
    foreach ($r in (SqlRighe $cn $q)) {
        $chi = [string]$r[0] + ' (' + (Accorcia $r[1] 40) + ')'
        if ([int]$r[8] -gt 0) { $chi + ' aspetta da ' + $r[3] + ' s ' + [string]$r[4] + ' (' + (Accorcia $r[5] 40) + ')' + $(if ([string]$r[6] -eq 'sleeping') { ', che ha lasciato aperta una transazione' } else { '' }) + ': ' + (Accorcia $r[7] 160) }
        else { $chi + ': richiesta in corso da ' + $r[3] + ' s (' + [string]$r[2] + '): ' + (Accorcia $r[7] 160) }
    }
    $q = "SELECT host_name, program_name, DATEDIFF(second, last_request_end_time, GETDATE()) FROM sys.dm_exec_sessions " +
        "WHERE is_user_process = 1 AND status = 'sleeping' AND open_transaction_count > 0 AND DATEDIFF(second, last_request_end_time, GETDATE()) >= 5"
    foreach ($r in (SqlRighe $cn $q)) { [string]$r[0] + ' (' + (Accorcia $r[1] 40) + '): transazione lasciata aperta da ' + $r[2] + ' s (puo fermare le altre casse)' }
}
function SpegniProblemiSql($cn) {
    if ([int](SqlValore $cn ("SELECT COUNT(*) FROM sys.server_event_sessions WHERE name = N'" + $SESSIONE_SQL + "'")) -gt 0) { SqlEsegui $cn ('DROP EVENT SESSION [' + $SESSIONE_SQL + '] ON SERVER') 60; return $true }
    $false
}
# altri PC (le casse secondarie) collegati adesso a questo SQL
function CasseCollegate($cn) { foreach ($x in (SqlColonna $cn "SELECT DISTINCT host_name FROM sys.dm_exec_sessions WHERE is_user_process = 1 AND host_name IS NOT NULL AND host_name <> HOST_NAME()")) { if ($x) { $x } } }
# prima di fermare SQL: se altre casse sono collegate lo dico (li TS Retail va chiuso)
function AvvisaCasseCollegate {
    foreach ($i in @(Istanze)) {
        $cn = Connetti $i $false $true; if (-not $cn) { continue }
        $c = @(CasseCollegate $cn); $cn.Close()
        if ($c.Count) { Write-Host ('       ATTENZIONE: adesso sono collegate altre casse: ' + ($c -join ', ') + '. Chiudi TS Retail anche li: durante l aggiornamento il database si ferma.') }
    }
}

# Fotografia di SQL (solo lettura): impostazioni, database, velocita del disco, attese principali
# Hardware e Windows del PC, confrontati con i requisiti TeamSystem (i3 8a generazione, 8 GB, SSD, Windows Pro)
function InfoPC {
    $r = @()
    $breve = @()
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = @(Get-CimInstance Win32_Processor)[0]
    $ram = [math]::Round(((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory) / 1GB)
    $dv = [string](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion
    $note = @()
    # fine aggiornamenti di sicurezza per Windows Home e Pro (date Microsoft)
    $nomeV = 'Windows 11 ' + $dv
    if ([int]$os.BuildNumber -lt 22000) { $nomeV = 'Windows 10 ' + $dv }
    $fine = FineSupportoWindows
    $sup = ''
    if ($fine) { $sup = ' - aggiornamenti di sicurezza fino al ' + $fine.ToString('dd/MM/yyyy'); if ($fine -lt (Get-Date)) { $sup = ' - aggiornamenti di sicurezza FINITI il ' + $fine.ToString('dd/MM/yyyy') } }
    $r += ('Windows: ' + $os.Caption + ' ' + $dv + ' (build ' + $os.BuildNumber + ')' + $sup)
    if ($os.Caption -match 'Home') { $note += 'Windows Home: TeamSystem chiede Pro' }
    if ($fine -and $nomeV -like 'Windows 10*') { $note += 'Windows 10: supporto finito il 14/10/2025 (aggiornamenti solo con ESU fino al 12/10/2027): meglio passare a Windows 11' }
    elseif ($fine -and $fine -lt (Get-Date)) { $note += ($nomeV + ': aggiornamenti di sicurezza finiti il ' + $fine.ToString('dd/MM/yyyy') + ', va aggiornato all ultima versione (Windows Update o Assistente installazione)') }
    elseif ($fine -and $fine -lt (Get-Date).AddDays(90)) { $note += ($nomeV + ': aggiornamenti di sicurezza fino al ' + $fine.ToString('dd/MM/yyyy') + ', aggiornalo prima') }
    # ultimo aggiornamento cumulativo installato (dallo storico di Windows Update, le date sono sicure)
    $ucum = $null
    try {
        $ss = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
        $nh = $ss.GetTotalHistoryCount()
        if ($nh -gt 0) { $ucum = @($ss.QueryHistory(0, [math]::Min($nh, 300)) | Where-Object { $_.ResultCode -eq 2 -and $_.Title -match 'cumulativ' -and $_.Title -notmatch '\.NET' } | Sort-Object Date -Descending) | Select-Object -First 1 }
    } catch { }
    if ($ucum) {
        $gg = [int]((Get-Date).ToUniversalTime() - $ucum.Date).TotalDays
        $kb = ''; if ($ucum.Title -match '(KB\d+)') { $kb = $Matches[1] + ', ' }
        $r += ('Ultimo aggiornamento cumulativo di Windows: ' + $ucum.Date.ToLocalTime().ToString('dd/MM/yyyy') + ' (' + $kb + $gg + ' giorni fa)')
        if ($gg -gt 60) { $note += ('nessun aggiornamento cumulativo di Windows da ' + $gg + ' giorni') }
    } else { $r += 'Ultimo aggiornamento cumulativo di Windows: non trovato nello storico' }
    $breve += (($os.Caption -replace '^Microsoft ', '') + ' ' + $dv + $(if ($fine) { ' (fino al ' + $fine.ToString('MM/yyyy') + ')' } else { '' }))
    $r += ('Processore: ' + ([string]$cpu.Name).Trim() + ' (' + $cpu.NumberOfCores + ' core)')
    $r += ('RAM: ' + $ram + ' GB')
    $breve += ((([string]$cpu.Name).Trim() -replace '\(R\)|\(TM\)|CPU|@.*$', '' -replace '\s+', ' ').Trim() + ', ' + $ram + ' GB RAM')
    if ($ram -lt 8) { $note += ('RAM ' + $ram + ' GB: TeamSystem chiede almeno 8 (meglio 16)') }
    $nc = (Get-Partition -DriveLetter C).DiskNumber
    $dc = Get-PhysicalDisk | Where-Object { [string]$_.DeviceId -eq [string]$nc } | Select-Object -First 1
    if ($dc) {
        $r += ('Disco di C: ' + $dc.FriendlyName + ', ' + $dc.MediaType + ', ' + $dc.BusType + ', ' + [math]::Round($dc.Size / 1GB) + ' GB')
        $breve += ([string]$dc.MediaType + ' ' + [math]::Round($dc.Size / 1GB) + ' GB')
        if ([string]$dc.MediaType -eq 'HDD') { $note += 'disco meccanico (HDD): con un SSD il PC e SQL vanno molto piu veloci' }
    }
    $ip = @()
    foreach ($a in @(Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' })) {
        $tipo = 'fisso'; if ([string]$a.PrefixOrigin -eq 'Dhcp') { $tipo = 'DHCP' }
        $ip += ($a.IPAddress + ' (' + $tipo + ', ' + $a.InterfaceAlias + ')')
    }
    $r += ('Rete: ' + ($ip -join ', '))
    $breve += ('IP ' + ($ip -join ', '))
    $n35 = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v3.5').Install
    $n4 = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full').Release
    $r += ('.NET 3.5: ' + $(if ($n35 -eq 1) { 'si' } else { 'no' }) + ', .NET 4.8 o piu: ' + $(if ($n4 -ge 528040) { 'si' } else { 'no' }))
    $req = 'OK'
    if ($note.Count -gt 0) { $req = $note -join '; '; $r += ('Da sapere: ' + $req) } else { $r += 'Requisiti TeamSystem: OK' }
    [pscustomobject]@{ Righe = $r; Breve = ($breve -join ' | '); Requisiti = $req }
}
function DettagliPC { (InfoPC).Righe }
function DettagliSql {
    $r = @()
    foreach ($i in @(Istanze)) {
        $cn = Connetti $i $false $true
        if (-not $cn) { $r += ($i.Server + ': non raggiungibile'); continue }
        try {
            $v = @{}
            foreach ($x in (SqlRighe $cn "SELECT name, CAST(value_in_use AS int) FROM sys.configurations WHERE name IN ('cost threshold for parallelism', 'optimize for ad hoc workloads', 'max degree of parallelism', 'max server memory (MB)', 'priority boost')")) { $v[[string]$x[0]] = $x[1] }
            $ifi = '?'
            try { $ifi = [string](SqlValore $cn "SELECT TOP 1 instant_file_initialization_enabled FROM sys.dm_server_services WHERE filename LIKE '%sqlservr.exe%'") } catch { }
            $avvio = ''
            try { $avvio = ([datetime](SqlValore $cn 'SELECT sqlserver_start_time FROM sys.dm_os_sys_info')).ToString('dd/MM HH:mm') } catch { }
            $r += ($i.Server + ' - SQL ' + $i.Versione + ' ' + $i.Edizione + ' ' + $i.Patch + ' (acceso dal ' + $avvio + ')')
            $r += ('  soglia parallelismo ' + $v['cost threshold for parallelism'] + ', ad hoc ' + $v['optimize for ad hoc workloads'] + ', MAXDOP ' + $v['max degree of parallelism'] + ', memoria max ' + $v['max server memory (MB)'] + ' MB, inizializzazione veloce file ' + $ifi + ', priority boost ' + $v['priority boost'] + ' (giusto 0)')
            foreach ($x in (SqlRighe $cn ("SELECT d.name, d.compatibility_level, d.recovery_model_desc, d.page_verify_option_desc, d.is_read_committed_snapshot_on, " +
                "(SELECT SUM(CAST(size AS bigint)) * 8 / 1024 FROM sys.master_files WHERE database_id = d.database_id AND type = 0), " +
                "(SELECT SUM(CAST(size AS bigint)) * 8 / 1024 FROM sys.master_files WHERE database_id = d.database_id AND type = 1), d.collation_name, " +
                "d.is_auto_create_stats_on, d.is_auto_update_stats_on FROM sys.databases d WHERE d.database_id > 4 ORDER BY d.name"))) {
                $st = 'statistiche automatiche OK'
                if (-not [bool]$x[8] -or -not [bool]$x[9]) { $st = 'ATTENZIONE statistiche automatiche spente (crea ' + $x[8] + ', aggiorna ' + $x[9] + ')' }
                $r += ('  ' + $x[0] + ': livello ' + $x[1] + ', ' + $x[2] + ', verifica ' + $x[3] + ', RCSI ' + $x[4] + ', dati ' + $x[5] + ' MB, log ' + $x[6] + ' MB, ' + $x[7] + ', ' + $st)
            }
            try {
                $vl = @(); foreach ($x in (SqlRighe $cn $Q_VLF)) { $vl += ([string]$x[0] + ' ' + $x[1]) }
                $r += ('  pezzi del log (VLF, buono sotto 1000): ' + ($vl -join ', '))
            } catch { }
            $lat = @()
            foreach ($x in (SqlRighe $cn ("SELECT DB_NAME(s.database_id), SUM(s.num_of_reads), SUM(s.io_stall_read_ms), SUM(s.num_of_writes), SUM(s.io_stall_write_ms) " +
                "FROM sys.dm_io_virtual_file_stats(NULL, NULL) s WHERE s.database_id > 4 OR s.database_id = 2 GROUP BY s.database_id ORDER BY 1"))) {
                $ml = 0; if ([int64]$x[1] -gt 0) { $ml = [math]::Round([int64]$x[2] / [int64]$x[1]) }
                $ms = 0; if ([int64]$x[3] -gt 0) { $ms = [math]::Round([int64]$x[4] / [int64]$x[3]) }
                $lat += ([string]$x[0] + ' ' + $ml + '/' + $ms)
            }
            $r += ('  disco (ms lettura/scrittura, buono sotto 20): ' + ($lat -join ', '))
            $w = @()
            foreach ($x in (SqlRighe $cn ("SELECT TOP 5 wait_type, CAST(wait_time_ms / 1000 AS bigint) FROM sys.dm_os_wait_stats WHERE wait_time_ms > 0 " +
                "AND wait_type NOT LIKE 'SLEEP%' AND wait_type NOT LIKE '%QUEUE%' AND wait_type NOT LIKE 'XE%' AND wait_type NOT LIKE 'BROKER%' AND wait_type NOT LIKE 'QDS%' " +
                "AND wait_type NOT LIKE 'HADR%' AND wait_type NOT LIKE 'PARALLEL_REDO%' AND wait_type NOT LIKE 'FT_IFTS%' AND wait_type NOT LIKE 'PWAIT%' AND wait_type NOT LIKE 'CLR%' " +
                "AND wait_type NOT LIKE 'SQLTRACE%' AND wait_type NOT LIKE 'SP_SERVER%' AND wait_type NOT LIKE 'PREEMPTIVE_XE%' AND wait_type NOT LIKE 'PREEMPTIVE_HTTP%' " +
                "AND wait_type NOT IN ('WAITFOR', 'DIRTY_PAGE_POLL', 'SOS_WORK_DISPATCHER', 'MEMORY_ALLOCATION_EXT', 'PVS_PREALLOCATE', 'REQUEST_FOR_DEADLOCK_SEARCH', 'VDI_CLIENT_OTHER', 'WAIT_XTP_OFFLINE_CKPT_NEW_LOG', 'LAZYWRITER_SLEEP') " +
                "ORDER BY wait_time_ms DESC"))) { $w += ([string]$x[0] + ' ' + $x[1] + 's') }
            $r += ('  attese principali: ' + ($w -join ', '))
        } catch { $r += ('  dettagli non leggibili: ' + $_.Exception.Message) }
        $cn.Close()
    }
    $r
}
function BackupDatabase($cn, $etichetta) {
    $bdir = [string](SqlValore $cn "SELECT CAST(SERVERPROPERTY('InstanceDefaultBackupPath') AS nvarchar(400))")
    $ok = $true
    foreach ($db in (SqlColonna $cn "SELECT name FROM sys.databases WHERE database_id > 4 AND state_desc = 'ONLINE'")) {
        $f = Join-Path $bdir ($db + '_' + $etichetta + '_' + (Get-Date -Format 'yyyyMMdd_HHmm') + '.bak')
        try { SqlEsegui $cn ("BACKUP DATABASE " + (Q $db) + " TO DISK = N'" + $f.Replace("'", "''") + "' WITH COPY_ONLY, INIT, CHECKSUM"); Write-Host ('         OK ' + $db + ' -> ' + $f) }
        catch { Write-Host ('         ERRORE backup ' + $db + ': ' + $_.Exception.Message); $ok = $false }
    }
    return $ok
}

# --- Programmi che partono con Windows ---
function VociAvvio {
    $l = @()
    $run = @(
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'),
        @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'),
        @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32')
    )
    foreach ($m in $run) {
        $k = Get-Item -LiteralPath $m[0]
        if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) { if ($n) { $l += [pscustomobject]@{ Nome = $n; Comando = [string]$k.GetValue($n); Chiave = $m[1]; Attivo = $true } } }
    }
    $cart = @(
        @([Environment]::GetFolderPath('Startup'), 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'),
        @([Environment]::GetFolderPath('CommonStartup'), 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder')
    )
    foreach ($c in $cart) {
        if ($c[0] -and (Test-Path -LiteralPath $c[0])) {
            foreach ($f in Get-ChildItem -LiteralPath $c[0] -File) { if ($f.Name -ne 'desktop.ini') { $l += [pscustomobject]@{ Nome = $f.Name; Comando = $f.FullName; Chiave = $c[1]; Attivo = $true } } }
        }
    }
    foreach ($x in $l) {
        $v = (Get-ItemProperty -LiteralPath $x.Chiave).($x.Nome)
        if ($v -is [byte[]] -and $v.Length -gt 0 -and ($v[0] % 2) -eq 1) { $x.Attivo = $false }
    }
    $l
}
function ImpostaAvvio($x, $attivo) {
    if (-not (Test-Path -LiteralPath $x.Chiave)) { New-Item -Path $x.Chiave -Force | Out-Null }
    $val = $AVVIO_OFF
    if ($attivo) { $val = $AVVIO_ON }
    New-ItemProperty -LiteralPath $x.Chiave -Name $x.Nome -Value $val -PropertyType Binary -Force | Out-Null
}

# --- SQL Server Management Studio installati ---
function ElencoSSMS {
    $vsw = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path -LiteralPath $vsw)) { return }
    $j = (& $vsw -all -prerelease -products Microsoft.VisualStudio.Product.SSMS -format json) | Out-String
    if (-not $j.Trim()) { return }
    $a = $j | ConvertFrom-Json
    foreach ($x in $a) { $x }
}
function E22($s) { ($s.channelId -like '*.22.*') -or ([string]$s.catalog.productDisplayVersion -like '22.*') }
# Ottimizzazioni prese da AtlasOS e Chris Titus (solo quelle sicure per cassa, SQL e cartelle condivise): percorso, nome, valore, tipo (se manca: DWord)
# Windows resta sulla versione che ha adesso (niente salti tipo 24H2 -> 26H2) e Windows Update non cambia i driver.
# Gli aggiornamenti di sicurezza del mese e le definizioni dell antivirus continuano ad arrivare.
# Fine degli aggiornamenti di sicurezza della versione di Windows (Home e Pro, date Microsoft). $null = non lo so o non e Home/Pro
function FineSupportoWindows {
    $os = Get-CimInstance Win32_OperatingSystem
    if (-not $os -or [string]$os.Caption -notmatch 'Home|Pro') { return $null }
    if ([int]$os.BuildNumber -lt 22000) { return [datetime]'2025-10-14' }
    $dv = [string](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion
    $date11 = @{ '21H2' = '2023-10-10'; '22H2' = '2024-10-08'; '23H2' = '2025-11-11'; '24H2' = '2026-10-13'; '25H2' = '2027-10-12'; '26H1' = '2028-03-14' }
    if ($date11.ContainsKey($dv)) { return [datetime]$date11[$dv] }
    $null
}
# Windows 11 su una versione che non riceve piu aggiornamenti di sicurezza: NON la blocco (resterebbe senza protezione),
# Windows Update la porta alla versione nuova. Windows 10 resta bloccato (cosi non passa da solo a Windows 11).
function VersioneFinita {
    if ($env:FINE_SUPPORTO_FINTA -eq '1') { return $true }
    $f = FineSupportoWindows
    ($f -and $f -lt (Get-Date) -and [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').CurrentBuild -ge 22000)
}
function VociBloccoWU([switch]$tutte) {
    $wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $ver = [string]$cv.DisplayVersion
    if (-not $ver) { $ver = [string]$cv.ReleaseId }
    $l = @()
    if ($ver -match '^\d\d[Hh]\d$|^\d{4}$' -and ($tutte -or -not (VersioneFinita))) {
        $prod = 'Windows 10'
        if ([int]$cv.CurrentBuild -ge 22000) { $prod = 'Windows 11' }
        $l += ,@($wu, 'TargetReleaseVersion', 1)
        $l += ,@($wu, 'ProductVersion', $prod, 'String')
        $l += ,@($wu, 'TargetReleaseVersionInfo', $ver.ToUpper(), 'String')
    }
    $l += ,@($wu, 'ExcludeWUDriversInQualityUpdate', 1)
    # una coppia per volta (come VociVeloci): chi chiama fa @(VociBloccoWU)
    foreach ($x in $l) { , $x }
}
function VociVeloci {
    $pol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows'
    $us = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler'
    $edge = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    @(
        ,@('HKLM:\SOFTWARE\Microsoft\FTH', 'Enabled', 0)
        ,@("$pol\AppCompat", 'DisablePCA', 1)
        ,@("$pol\AppCompat", 'AITEnable', 0)
        ,@("$pol\AppCompat", 'DisableInventory', 1)
        ,@("$pol\AppCompat", 'DisableUAR', 1)
        ,@("$pol\Windows Error Reporting", 'Disabled', 1)
        ,@('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Serialize', 'StartupDelayInMSec', 0)
        ,@('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsStore\WindowsUpdate', 'AutoDownload', 2)
        ,@('HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore', 'AutoDownload', 2)
        ,@("$pol\Windows Search", 'AllowCloudSearch', 0)
        ,@("$pol\Windows Search", 'ConnectedSearchUseWeb', 0)
        ,@("$pol\Windows Search", 'DisableWebSearch', 1)
        ,@("$pol\Explorer", 'DisableSearchBoxSuggestions', 1)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Search', 'BingSearchEnabled', 0)
        ,@("$us\OutlookUpdate", 'workCompleted', 1)
        ,@("$us\DevHomeUpdate", 'workCompleted', 1)
        ,@('HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl', 'Win32PrioritySeparation', 38)
        ,@('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile', 'SystemResponsiveness', 10)
        ,@('HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem', 'NtfsDisableLastAccessUpdate', 1)
        # --- da Chris Titus WinUtil ---
        ,@("$pol\System", 'EnableActivityFeed', 0)
        ,@("$pol\System", 'PublishUserActivities', 0)
        ,@("$pol\System", 'UploadUserActivities', 0)
        ,@('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location', 'Value', 'Deny', 'String')
        ,@('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Sensor\Overrides\{BFA794E4-F964-4FDB-90F6-51056BFE4B44}', 'SensorPermissionState', 0)
        ,@('HKLM:\SYSTEM\Maps', 'AutoUpdateEnabled', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo', 'Enabled', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy', 'TailoredExperiencesWithDiagnosticDataEnabled', 0)
        ,@('HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy', 'HasAccepted', 0)
        ,@('HKCU:\Software\Microsoft\Input\TIPC', 'Enabled', 0)
        ,@('HKCU:\Software\Microsoft\InputPersonalization', 'RestrictImplicitInkCollection', 1)
        ,@('HKCU:\Software\Microsoft\InputPersonalization', 'RestrictImplicitTextCollection', 1)
        ,@('HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore', 'HarvestContacts', 0)
        ,@('HKCU:\Software\Microsoft\Personalization\Settings', 'AcceptedPrivacyPolicy', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'Start_TrackProgs', 0)
        ,@('HKCU:\Software\Microsoft\Siuf\Rules', 'NumberOfSIUFInPeriod', 0)
        ,@('HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell', 'FolderType', 'NotSpecified', 'String')
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings', 'TaskbarEndTask', 1)
        ,@('Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard', 'InitialKeyboardIndicators', '2', 'String')
        ,@('HKCU:\Control Panel\Keyboard', 'InitialKeyboardIndicators', '2', 'String')
        ,@('HKCU:\Control Panel\Accessibility\StickyKeys', 'Flags', '506', 'String')
        ,@("$pol\Device Metadata", 'PreventDeviceMetadataFromNetwork', 1)
        ,@('HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager', 'DisableWpbtExecution', 1)
        ,@('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy', '01', 0)
        ,@("$pol\Personalization", 'NoLockScreen', 1)
        ,@('HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl', 'DisplayParameters', 1)
        ,@('HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl', 'DisableEmoticon', 1)
        ,@('HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate', 'CreateDesktopShortcutDefault', 0)
        ,@($edge, 'PersonalizationReportingEnabled', 0)
        ,@($edge, 'ShowRecommendationsEnabled', 0)
        ,@($edge, 'HideFirstRunExperience', 1)
        ,@($edge, 'UserFeedbackAllowed', 0)
        ,@($edge, 'ConfigureDoNotTrack', 1)
        ,@($edge, 'AlternateErrorPagesEnabled', 0)
        ,@($edge, 'EdgeCollectionsEnabled', 0)
        ,@($edge, 'EdgeShoppingAssistantEnabled', 0)
        ,@($edge, 'MicrosoftEdgeInsiderPromotionEnabled', 0)
        ,@($edge, 'ShowMicrosoftRewards', 0)
        ,@($edge, 'WebWidgetAllowed', 0)
        ,@($edge, 'DiagnosticData', 0)
        ,@($edge, 'EdgeAssetDeliveryServiceEnabled', 0)
        ,@($edge, 'WalletDonationEnabled', 0)
        ,@($edge, 'DefaultBrowserSettingsCampaignEnabled', 0)
        ,@('HKLM:\SOFTWARE\Policies\WindowsNotepad', 'DisableAIFeatures', 1)
        # --- da Sophia Script, Win11Debloat e Winhance ---
        ,@('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows', 'LegacyDefaultPrinterMode', 1)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers', 'DisableAutoplay', 1)
        ,@('HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager', 'EnablePeriodicBackup', 1)
        ,@("$pol\WindowsAI", 'DisableAIDataAnalysis', 1)
        ,@("$pol\WindowsAI", 'AllowRecallEnablement', 0)
        ,@("$pol\WindowsAI", 'TurnOffSavingSnapshots', 1)
        ,@("$pol\WindowsAI", 'DisableClickToDo', 1)
        ,@('HKCU:\Software\Policies\Microsoft\Windows\WindowsAI', 'DisableAIDataAnalysis', 1)
        ,@('HKCU:\Software\Policies\Microsoft\Windows\WindowsAI', 'DisableClickToDo', 1)
        ,@("$pol\WindowsCopilot", 'TurnOffWindowsCopilot', 1)
        ,@('HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot', 'TurnOffWindowsCopilot', 1)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'ShowCopilotButton', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'Start_IrisRecommendations', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'Start_AccountNotifications', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'ShowSyncProviderNotifications', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-338393Enabled', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'SubscribedContent-353698Enabled', 0)
        ,@('HKCU:\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications', 'EnableAccountNotifications', 0)
        ,@("$pol\CloudContent", 'DisableConsumerAccountStateContent', 1)
        ,@($edge, 'NewTabPageContentEnabled', 0)
        ,@($edge, 'NewTabPageBingChatEnabled', 0)
        ,@($edge, 'HubsSidebarEnabled', 0)
        ,@($edge, 'CopilotPageContext', 0)
        ,@($edge, 'CopilotCDPPageContext', 0)
        ,@($edge, 'Microsoft365CopilotChatIconEnabled', 0)
        ,@($edge, 'EdgeHistoryAISearchEnabled', 0)
        ,@($edge, 'ComposeInlineEnabled', 0)
        ,@($edge, 'GenAILocalFoundationalModelSettings', 1)
        ,@($edge, 'SpotlightExperiencesAndRecommendationsEnabled', 0)
        ,@($edge, 'ShowAcrobatSubscriptionButton', 0)
    )
}
# Attivita pianificate di Windows che raccolgono dati per Microsoft (si spengono)
function AttivitaVeloci {
    @(
        '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
        '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
        '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
        '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
        '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
        '\Microsoft\Windows\Autochk\Proxy',
        '\Microsoft\Windows\Feedback\Siuf\DmClient',
        '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
    )
}
function DividiAttivita($t) { $i = $t.LastIndexOf('\'); @($t.Substring(0, $i + 1), $t.Substring($i + 1)) }
# Foto di valori del registro (per poterli rimettere come prima)
function FotoRegistro($voci) {
    foreach ($v in $voci) {
        $p = $v[0]; $n = $v[1]
        $ke = Test-Path -LiteralPath $p
        $ex = $false; $kind = $null; $data = $null
        if ($ke) {
            $key = Get-Item -LiteralPath $p
            if ($key.GetValueNames() -contains $n) { $ex = $true; $kind = $key.GetValueKind($n).ToString(); $data = $key.GetValue($n, $null, 'DoNotExpandEnvironmentNames') }
        }
        [pscustomobject]@{ Path = $p; Name = $n; KeyExists = $ke; Exists = $ex; Kind = $kind; Data = $data }
    }
}
function FotoAttivita {
    foreach ($t in @(AttivitaVeloci)) {
        $d = DividiAttivita $t
        $x = Get-ScheduledTask -TaskPath $d[0] -TaskName $d[1]
        if ($x) { [pscustomobject]@{ Percorso = $t; Stato = [string]$x.State } }
    }
}
# SSMS 18, 19 e 20 hanno un installatore diverso: si trovano tra i programmi installati
function SSMSVecchi {
    foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') {
        Get-ItemProperty $k | Where-Object { [string]$_.DisplayName -match 'SQL Server Management Studio' -and [string]$_.UninstallString -match 'SSMS-Setup' }
    }
}
#FINE_COMUNE

#INIZIO_DIFESA
$pf = $env:ProgramFiles
$pf86 = ${env:ProgramFiles(x86)}

Write-Host '      Cerco le cartelle dei programmi del negozio...'
$cartelle = @(CartelleCassa)
if ($cartelle.Count -eq 0) { Write-Host '       Nessuna cartella TeamSystem trovata - aggiungila in CARTELLE_EXTRA' } else { $cartelle | ForEach-Object { Write-Host ('       - ' + $_) } }

$istanze = @(Istanze)
$sqlServer = @($istanze | ForEach-Object { $_.Exe } | Where-Object { $_ })
$sqlBrowser = @(PercorsoServizio 'SQLBrowser' | Where-Object { $_ })
$sqlDati = @()
foreach ($i in $istanze) {
    if (-not $i.DataRoot) { continue }
    foreach ($d in @('DATA', 'Backup')) { $p = Join-Path $i.DataRoot $d; if (Test-Path -LiteralPath $p) { $sqlDati += $p } }
}
Write-Host ('       SQL Server trovati: ' + $sqlServer.Count)

Write-Host ''
Write-Host '      Antivirus...'
$altri = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct | Where-Object { $_.displayName -notlike '*Defender*' } | ForEach-Object { $_.displayName })
if ($altri.Count -gt 0) {
    Write-Host ('       Antivirus presente: ' + ($altri -join ', ') + ' - Defender non modificato')
} else {
    $pol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'
    Remove-ItemProperty -Path $pol -Name 'DisableAntiSpyware', 'DisableAntiVirus'
    Remove-ItemProperty -Path "$pol\Real-Time Protection" -Name 'DisableRealtimeMonitoring', 'DisableBehaviorMonitoring', 'DisableOnAccessProtection', 'DisableScanOnRealtimeEnable', 'DisableIOAVProtection'
    Start-Service -Name WinDefend
    Set-MpPreference -DisableRealtimeMonitoring $false
    Set-MpPreference -DisableBehaviorMonitoring $false
    Set-MpPreference -DisableIOAVProtection $false
    Set-MpPreference -ScanParameters 1
    Set-MpPreference -ScanScheduleDay 0
    Set-MpPreference -ScanScheduleTime '00:15:00'
    Set-MpPreference -ScanAvgCPULoadFactor 30
    Set-MpPreference -EnableLowCpuPriority $true
    Set-MpPreference -CheckForSignaturesBeforeRunningScan $true
    $escl = @(@($cartelle) + @($sqlDati) | Where-Object { $_ })
    if ($escl.Count -gt 0) { Add-MpPreference -ExclusionPath $escl }
    $proc = @(@($sqlServer) + @($sqlBrowser) | Where-Object { $_ })
    if ($proc.Count -gt 0) { Add-MpPreference -ExclusionProcess $proc }
    Add-MpPreference -ExclusionExtension @('mdf', 'ldf', 'ndf', 'bak', 'trn')
    Write-Host '       Aggiorno le definizioni antivirus...'
    Update-MpSignature
    $st = Get-MpComputerStatus
    Write-Host ('       Defender attivo: ' + $st.AntivirusEnabled + '   Tempo reale: ' + $st.RealTimeProtectionEnabled)
    Write-Host '       Scansione rapida ogni notte alle 00:15, dopo gli aggiornamenti'
    Write-Host ('       Esclusioni aggiunte: ' + $escl.Count + ' cartelle, ' + $proc.Count + ' programmi SQL, file .mdf .ldf .bak')
}

Write-Host ''
Write-Host '      Firewall...'
Get-NetConnectionProfile | Where-Object { $_.NetworkCategory -eq 'Public' } | Set-NetConnectionProfile -NetworkCategory Private
# prima creo le regole nuove e solo alla fine tolgo le vecchie: anche se il PC si spegne a meta, la porta SQL non resta mai chiusa
$vecchie = @(Get-NetFirewallRule -DisplayName 'Negozio - *' | ForEach-Object { $_.Name })
$avevaPing = [bool](Get-NetFirewallRule -DisplayName 'Negozio - Ping' -ErrorAction SilentlyContinue)
function Consenti($nome, $prog) {
    if ($prog -and (Test-Path $prog)) {
        New-NetFirewallRule -DisplayName ('Negozio - ' + $nome) -Direction Inbound -Program $prog -Action Allow -Profile Any | Out-Null
    }
}
foreach ($c in $cartelle) { Get-ChildItem -LiteralPath $c -Recurse -Filter '*.exe' | ForEach-Object { Consenti ('Programma ' + $_.Name) $_.FullName } }
foreach ($s in $sqlServer) { Consenti 'SQL Server' $s }
foreach ($s in $sqlBrowser) { Consenti 'SQL Browser' $s }
New-NetFirewallRule -DisplayName 'Negozio - SQL TCP 1433' -Direction Inbound -Protocol TCP -LocalPort 1433 -Action Allow -Profile Any | Out-Null
New-NetFirewallRule -DisplayName 'Negozio - SQL Browser UDP 1434' -Direction Inbound -Protocol UDP -LocalPort 1434 -Action Allow -Profile Any | Out-Null
foreach ($a in @("$pf86\AnyDesk\AnyDesk.exe", "$pf\AnyDesk\AnyDesk.exe")) { Consenti 'AnyDesk' $a }
New-NetFirewallRule -DisplayName 'Negozio - UltraVNC' -Direction Inbound -Protocol TCP -LocalPort @('5900', '5800') -Action Allow -Profile Any | Out-Null
# la regola del ping messa dall opzione 10 (PC nuovo) resta
if ($avevaPing) { New-NetFirewallRule -DisplayName 'Negozio - Ping' -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -Action Allow -Profile Any | Out-Null }
foreach ($n in $vecchie) { Remove-NetFirewallRule -Name $n -ErrorAction SilentlyContinue }
$nd = RegolaDispositivi
if ($nd -gt 0) { Write-Host ('       POS, stampante, Paypod: ' + $nd + ' dispositivi possono rispondere a questo PC') }
foreach ($x in @(TogliRegoleCheBloccano)) { Write-Host ('       Tolta una regola che BLOCCAVA ' + (Split-Path $x.Programma -Leaf)); Log ('Firewall: tolta la regola che bloccava ' + $x.Programma) }
Enable-NetFirewallRule -Group '@FirewallAPI.dll,-28502'
Enable-NetFirewallRule -Group '@FirewallAPI.dll,-32752'
Set-NetFirewallProfile -Profile Domain, Private, Public -Enabled True
$tot = @(Get-NetFirewallRule -DisplayName 'Negozio - *').Count
Write-Host ('       Firewall attivo - ' + $tot + ' regole per TeamSystem, SQL, AnyDesk, VNC')
Write-Host '       Rete locale, condivisione file e stampanti, ping: abilitati'
#FINE_DIFESA

#INIZIO_SQLSETUP
$sys = NomeSystem
$sqlBak = Join-Path $env:LOGDIR 'backup_originale\sql.xml'
$snap = @()
$istanze = @(Istanze)
if ($istanze.Count -eq 0) { Write-Host '       Nessun SQL Server trovato su questo PC' }
foreach ($i in $istanze) {
    $cn = Connetti $i $true $false
    if (-not $cn) { continue }
    try {
        if (-not (Test-Path -LiteralPath $sqlBak)) {
            $era = [int](SqlValore $cn ("SELECT ISNULL(IS_SRVROLEMEMBER('sysadmin', N'" + $sys + "'), 0)"))
            $lst = @()
            foreach ($r in (SqlRighe $cn 'SELECT name, is_auto_close_on, is_auto_shrink_on FROM sys.databases WHERE database_id > 4')) { $lst += [pscustomobject]@{ Name = [string]$r[0]; AutoClose = [bool]$r[1]; AutoShrink = [bool]$r[2] } }
            $snap += [pscustomobject]@{ Istanza = $i.Server; SystemSysadmin = $era; Db = $lst }
        }
        SqlEsegui $cn ("IF SUSER_ID(N'" + $sys + "') IS NULL CREATE LOGIN " + (Q $sys) + " FROM WINDOWS; ALTER SERVER ROLE sysadmin ADD MEMBER " + (Q $sys) + ";")
        Write-Host ('       ' + $i.Server + ' - database trovati: ' + ((SqlColonna $cn 'SELECT name FROM sys.databases WHERE database_id > 4 ORDER BY name') -join ', '))
        $fatti = DisattivaAutoClose $cn
        if ($fatti.Count -eq 0) { Write-Host '       AUTO_CLOSE e AUTO_SHRINK gia disattivati su tutti i database' }
        foreach ($x in $fatti) { Write-Host ('       ' + $x + ': AUTO_CLOSE e AUTO_SHRINK disattivati') }
        $ff = SistemaFileSql $cn $i.Server
        if ($ff.Count -eq 0) { Write-Host '       Crescita file e verifica pagine gia a posto' }
        foreach ($x in $ff) { Write-Host ('       ' + $x) }
        $fc = SistemaConfigSql $cn $i
        if ($fc.Count -eq 0) { Write-Host '       Impostazioni SQL consigliate gia a posto' }
        foreach ($x in $fc) { Write-Host ('       ' + $x) }
        Set-Content -LiteralPath (Join-Path $env:TEMP 'sql_ok.flag') -Value 'ok'
        try { $x = AccendiProblemiSql $cn; if ($x -eq 'OK') { Write-Host '       SQL registra da solo le casse che si bloccano a vicenda, le richieste lente e gli errori' } else { Write-Host ('       Registrazione dei problemi SQL non possibile: ' + $x) } }
        catch { Write-Host ('       Registrazione dei problemi SQL non accesa: ' + $_.Exception.Message); Log ('Registrazione dei problemi SQL non accesa: ' + $_.Exception.Message) }
    } catch { Write-Host ('       ERRORE permessi su ' + $i.Server + ': ' + $_.Exception.Message) }
    $cn.Close()
}
if ($snap.Count -gt 0 -and -not (Test-Path -LiteralPath $sqlBak)) { $snap | Export-Clixml -LiteralPath $sqlBak }
#FINE_SQLSETUP

#INIZIO_SQLJOB
# Manutenzione settimanale di tutti i database SQL di questo PC
# (creato automaticamente da manutenzione_negozi.bat)
$log = Join-Path $PSScriptRoot ('sql_' + $env:COMPUTERNAME + '.txt')
$script:problemi = 0
$script:righeSql = @()
$env:LOG = Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')
function Scrivi($t) { if ($t -match 'ERRORE|PROBLEMI') { $script:problemi++ }; $r = (Get-Date -Format 'dd/MM/yyyy HH:mm') + '  ' + $t; $script:righeSql += $r; Add-Content -LiteralPath $log -Value $r; Write-Host $r }
Scrivi '===== INIZIO manutenzione database ====='
# Se Windows sta ancora installando aggiornamenti (e poi riavviera), aspetto fino a 45 minuti
$t0 = Get-Date
while (@(Get-Process -Name TiWorker, wusa -ErrorAction SilentlyContinue).Count -gt 0 -and ((Get-Date) - $t0).TotalMinutes -lt 45) { Start-Sleep -Seconds 60 }
if (((Get-Date) - $t0).TotalMinutes -ge 1) { Scrivi ('Aspettato ' + [math]::Round(((Get-Date) - $t0).TotalMinutes) + ' minuti che Windows finisse gli aggiornamenti') }
$istanze = @(Istanze)
if ($istanze.Count -eq 0) { Scrivi 'Nessun SQL Server trovato' }
$qIndici = "SELECT QUOTENAME(s.name) + '.' + QUOTENAME(o.name), QUOTENAME(i.name), ps.avg_fragmentation_in_percent " +
    "FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ps " +
    "JOIN sys.indexes i ON i.object_id = ps.object_id AND i.index_id = ps.index_id " +
    "JOIN sys.objects o ON o.object_id = ps.object_id " +
    "JOIN sys.schemas s ON s.schema_id = o.schema_id " +
    "WHERE o.type = 'U' AND i.name IS NOT NULL AND i.is_disabled = 0 AND ps.alloc_unit_type_desc = 'IN_ROW_DATA' " +
    "AND ps.page_count >= 100 AND ps.avg_fragmentation_in_percent >= 5"
foreach ($i in $istanze) {
    $cn = Connetti $i $false $false
    if (-not $cn) { Scrivi ('ERRORE: non riesco a collegarmi a ' + $i.Server + ' (manca il permesso, rifai FAI TUTTO, opzione 1)'); continue }
    foreach ($x in (DisattivaAutoClose $cn)) { Scrivi ($i.Server + ' | ' + $x + ' | AUTO_CLOSE e AUTO_SHRINK disattivati') }
    foreach ($x in (SistemaFileSql $cn $i.Server)) { Scrivi ($i.Server + ' | ' + $x) }
    foreach ($x in (SistemaConfigSql $cn $i)) { Scrivi ($i.Server + ' | ' + $x) }
    try { $null = AccendiProblemiSql $cn } catch { }
    foreach ($db in (SqlColonna $cn "SELECT name FROM sys.databases WHERE database_id > 4 AND state_desc = 'ONLINE' AND is_read_only = 0 ORDER BY name")) {
        $t0 = Get-Date
        try {
            $cn.ChangeDatabase($db)
            $reb = 0; $reo = 0; $err = 0
            foreach ($x in (SqlRighe $cn $qIndici)) {
                $op = 'REORGANIZE'
                if ([double]$x[2] -ge 30) { $op = 'REBUILD' }
                try { SqlEsegui $cn ('ALTER INDEX ' + $x[1] + ' ON ' + $x[0] + ' ' + $op); if ($op -eq 'REBUILD') { $reb++ } else { $reo++ } } catch { $err++ }
            }
            SqlEsegui $cn 'EXEC sp_updatestats'
            $chk = 'OK'
            # controllo completo se il database e piccolo (sotto 20 GB, ci mette pochi minuti), altrimenti solo quello fisico
            $tipo = 'DBCC CHECKDB WITH NO_INFOMSGS, PHYSICAL_ONLY'
            if ([int64](SqlValore $cn 'SELECT SUM(CAST(size AS bigint)) * 8 / 1024 FROM sys.database_files WHERE type = 0') -lt 20480) { $tipo = 'DBCC CHECKDB WITH NO_INFOMSGS'; $chk = 'OK (completo)' }
            try { SqlEsegui $cn $tipo } catch { $chk = 'PROBLEMI - ' + $_.Exception.Message }
            $min = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1)
            Scrivi ($i.Server + ' | ' + $db + ' | indici ricostruiti ' + $reb + ', riordinati ' + $reo + ', errori ' + $err + ' | statistiche OK | integrita ' + $chk + ' | ' + $min + ' min')
        } catch { Scrivi ('ERRORE su ' + $db + ': ' + $_.Exception.Message) }
    }
    try { $cn.ChangeDatabase('master') } catch { }
    foreach ($x in (SistemaVlf $cn)) { Scrivi ($i.Server + ' | ' + $x) }
    $cn.Close()
}
Scrivi '===== FINE ====='
$esito = if ($script:problemi -gt 0) { 'ATTENZIONE, ' + $script:problemi + ' problemi: dettagli in ' + $log } else { 'tutto OK' }
Add-Content -LiteralPath (Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')) -Value ('[' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + '] Manutenzione SQL notturna finita: ' + $esito)
if ($script:problemi -gt 0) { Avviso 'Problemi nella manutenzione SQL' ('La manutenzione notturna dei database ha trovato ' + $script:problemi + ' problemi:' + "`r`n`r`n" + ($script:righeSql -join "`r`n")) }
#FINE_SQLJOB

#INIZIO_DIAGJOB
# Diagnosi rallentamenti: registra ogni minuto CPU, RAM, disco e programmi
# (creato automaticamente da manutenzione_negozi.bat)
$dir = $PSScriptRoot
$env:LOG = Join-Path $dir ('log_' + $env:COMPUTERNAME + '.txt')
# diagnosi_in_corso.txt: riga 1 = file csv, riga 2 = ora di fine, righe dopo = interruzioni (PC spento o riavviato)
$statoDiag = Join-Path $dir 'diagnosi_in_corso.txt'
$inv = [Globalization.CultureInfo]::InvariantCulture
if ($args -contains 'riprendi') {
    # avviata all accensione del PC: continua solo se c era una diagnosi interrotta
    if (-not (Test-Path -LiteralPath $statoDiag)) { exit }
    $sd = @(Get-Content -LiteralPath $statoDiag)
    $file = [string]$sd[0]
    $fine = [datetime]::ParseExact([string]$sd[1], 'yyyy-MM-dd HH:mm', $inv)
    if (-not (Test-Path -LiteralPath $file)) { Remove-Item -LiteralPath $statoDiag -Force; exit }
    Start-Sleep -Seconds 60
    $ultima = (Get-Item -LiteralPath $file).LastWriteTime
    $nota = 'il PC si e spento o riavviato verso le ' + $ultima.ToString('dd/MM HH:mm') + ', riacceso alle ' + (Get-Date -Format 'dd/MM HH:mm')
    Add-Content -LiteralPath $statoDiag -Value $nota
    if ((Get-Date) -lt $fine) { Log ('Diagnosi rallentamenti ripresa: ' + $nota) }
    else { Log ('Diagnosi rallentamenti interrotta: ' + $nota + ' (dopo la fine prevista), mando quello che ho') }
} else {
    # Registra fino alle 22:00 (prima di Windows Update), cosi il risultato arriva sempre
    $fine = (Get-Date).Date.AddHours(22)
    if ((Get-Date).Hour -ge 20) { $fine = (Get-Date).Date.AddDays(1).AddHours(3).AddMinutes(30) }
    if ($env:DIAGNOSI_MINUTI) { $fine = (Get-Date).AddMinutes([int]$env:DIAGNOSI_MINUTI) }
    Log ('Diagnosi rallentamenti iniziata, finisce alle ' + $fine.ToString('dd/MM HH:mm'))
    Get-ChildItem -LiteralPath $dir -Filter 'diagnosi_*.csv' | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } | Remove-Item
    $file = Join-Path $dir ('diagnosi_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HHmm') + '.csv')
    Set-Content -LiteralPath $file -Value 'Ora;CPU;RAMliberaMB;RAMliberaPerc;DiscoOccupato;DiscoMs;Critico;TopProcesso;TopCPU;TopRAM'
    Set-Content -LiteralPath $statoDiag -Value @($file, $fine.ToString('yyyy-MM-dd HH:mm', $inv))
}
$cont = RiparaContatori
if (-not $cont.Ok) { Log ('Diagnosi: i contatori delle prestazioni ' + $cont.Testo) }
$cores = [int](Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
if ($cores -lt 1) { $cores = 1 }
$ramTot = [double](Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize
while ((Get-Date) -lt $fine) {
    $c0 = Get-CimInstance Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
    $d0 = Get-CimInstance Win32_PerfRawData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
    $pr0 = @{}
    $pts0 = 0
    foreach ($x in @(Get-CimInstance Win32_PerfRawData_PerfProc_Process)) { if ($x.Name -eq '_Total') { $pts0 = [double]$x.Timestamp_Sys100NS }; $pr0[[string]$x.IDProcess + '|' + $x.Name] = [double]$x.PercentProcessorTime }
    Start-Sleep -Seconds 2
    $c1 = Get-CimInstance Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
    $d1 = Get-CimInstance Win32_PerfRawData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
    $prList = @(Get-CimInstance Win32_PerfRawData_PerfProc_Process)
    # CPU totale
    $tsd = [double]$c1.Timestamp_Sys100NS - [double]$c0.Timestamp_Sys100NS
    $cpu = 0
    if ($tsd -gt 0) { $cpu = [math]::Round((1 - (([double]$c1.PercentProcessorTime - [double]$c0.PercentProcessorTime) / $tsd)) * 100) }
    $cpu = [math]::Max(0, [math]::Min(100, $cpu))
    # RAM
    $os = Get-CimInstance Win32_OperatingSystem
    $ramFree = [math]::Round([double]$os.FreePhysicalMemory / 1KB)
    $ramPerc = [math]::Round([double]$os.FreePhysicalMemory / $ramTot * 100)
    # Disco: occupato % e tempo di risposta in ms
    $busy = 0
    $ib = [double]$d1.PercentIdleTime_Base - [double]$d0.PercentIdleTime_Base
    if ($ib -gt 0) { $busy = [math]::Round(100 - (([double]$d1.PercentIdleTime - [double]$d0.PercentIdleTime) / $ib * 100)) }
    $busy = [math]::Max(0, [math]::Min(100, $busy))
    $ms = 0
    $dt = [double]$d1.AvgDisksecPerTransfer - [double]$d0.AvgDisksecPerTransfer
    $dbase = [double]$d1.AvgDisksecPerTransfer_Base - [double]$d0.AvgDisksecPerTransfer_Base
    if ($dbase -gt 0 -and $dt -gt 0 -and [double]$d1.Frequency_PerfTime -gt 0) { $ms = [math]::Round(($dt / [double]$d1.Frequency_PerfTime) / $dbase * 1000) }
    # Programmi che usano piu CPU e piu RAM
    $procs = @()
    $ptsd = 0
    $pt1 = $prList | Where-Object { $_.Name -eq '_Total' } | Select-Object -First 1
    if ($pt1 -and $pts0 -gt 0) { $ptsd = [double]$pt1.Timestamp_Sys100NS - $pts0 }
    foreach ($x in $prList) {
        if ($x.Name -eq '_Total' -or $x.Name -eq 'Idle') { continue }
        $chiave = [string]$x.IDProcess + '|' + $x.Name
        $perc = 0
        if ($pr0.ContainsKey($chiave) -and $ptsd -gt 0) { $perc = [math]::Round((([double]$x.PercentProcessorTime - $pr0[$chiave]) / $ptsd) * 100 / $cores) }
        $procs += [pscustomobject]@{ Nome = $x.Name; Cpu = [math]::Max(0, $perc); Ram = [math]::Round([double]$x.WorkingSetPrivate / 1MB) }
    }
    $tc = @($procs | Sort-Object Cpu -Descending | Select-Object -First 3)
    $tr = @($procs | Sort-Object Ram -Descending | Select-Object -First 2)
    $topCpu = ($tc | ForEach-Object { $_.Nome + ' ' + $_.Cpu + '%' }) -join ', '
    $topRam = ($tr | ForEach-Object { $_.Nome + ' ' + $_.Ram + 'MB' }) -join ', '
    $top = ''
    if ($tc.Count -gt 0) { $top = $tc[0].Nome }
    $crit = @()
    if ($cpu -ge 90) { $crit += 'CPU' }
    if ($ramPerc -lt 10) { $crit += 'RAM' }
    if ($ms -ge 50 -or $busy -ge 90) { $crit += 'DISCO' }
    $riga = @((Get-Date -Format 'dd/MM/yyyy HH:mm'), $cpu, $ramFree, $ramPerc, $busy, $ms, ($crit -join '+'), $top, $topCpu, $topRam) -join ';'
    Add-Content -LiteralPath $file -Value $riga
    Start-Sleep -Seconds 55
}
# Fine: risultato nel log e per email
$interruzioni = @()
if (Test-Path -LiteralPath $statoDiag) { $interruzioni = @(Get-Content -LiteralPath $statoDiag | Select-Object -Skip 2 | Where-Object { $_ }) }
Remove-Item -LiteralPath $statoDiag -Force
$testo = (RapportoDiagnosi $true 6>&1 | Out-String).TrimEnd()
if ($interruzioni.Count -gt 0) {
    $testo = "ATTENZIONE: la diagnosi e stata interrotta " + $interruzioni.Count + " volta/e (i minuti a PC spento mancano):`r`n" + (($interruzioni | ForEach-Object { '  - ' + $_ }) -join "`r`n") + "`r`n" + "Se nessuno lo ha spento apposta: mancanza di corrente o blocco del PC (valuta un UPS).`r`n`r`n" + $testo
}
$breve = @()
if ($testo -match 'DISCO lento') { $breve += 'DISCO lento' }
if ($testo -match 'RAM insufficiente') { $breve += 'RAM insufficiente' }
if ($testo -match 'PROCESSORE al limite') { $breve += 'PROCESSORE al limite' }
if ($testo -match 'errori di lettura/scrittura del disco') { $breve += 'ERRORI DISCO' }
$esito = 'PC OK'
if ($breve.Count -gt 0) { $esito = $breve -join ', ' }
if ($interruzioni.Count -gt 0) { $esito += ', PC spento ' + $interruzioni.Count + ' volta/e durante la diagnosi' }
Log ('Diagnosi rallentamenti finita: ' + $esito)
Add-Content -LiteralPath $env:LOG -Value $testo
$cfg = LeggiEmail
if ($cfg) {
    $ogg = '[DIAGNOSI] ' + $cfg.Negozio + ' - ' + $env:COMPUTERNAME + ' - ' + $esito
    $extra = "`r`n`r`nPC in dettaglio:`r`n" + ((@(DettagliPC) | ForEach-Object { '  ' + $_ }) -join "`r`n") + "`r`n`r`nSQL in dettaglio:`r`n" + ((@(DettagliSql) | ForEach-Object { '  ' + $_ }) -join "`r`n")
    if (InviaEmail $cfg $cfg.Avvisi $ogg ('Diagnosi rallentamenti del PC ' + $env:COMPUTERNAME + ' (negozio ' + $cfg.Negozio + ')' + "`r`n" + $testo + $extra) $null 3) { Log 'Risultato della diagnosi inviato per email' }
    else { Log ('Risultato della diagnosi NON inviato: ' + $script:ErroreEmail) }
}
#FINE_DIAGJOB

#INIZIO_DIAGREPORT
RapportoDiagnosi $false
#FINE_DIAGREPORT

#INIZIO_BACKUP
$b = Join-Path $env:LOGDIR 'backup_originale'
New-Item -ItemType Directory -Path $b -Force | Out-Null
$wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$pol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows'
$def = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'
$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$voci = @(
    @("$wu\AU", 'NoAutoUpdate'), @("$wu\AU", 'AUOptions'), @("$wu\AU", 'ScheduledInstallDay'), @("$wu\AU", 'ScheduledInstallEveryWeek'),
    @("$wu\AU", 'ScheduledInstallTime'), @("$wu\AU", 'AlwaysAutoRebootAtScheduledTime'), @("$wu\AU", 'AlwaysAutoRebootAtScheduledTimeMinutes'),
    @("$wu\AU", 'NoAutoRebootWithLoggedOnUsers'), @($wu, 'SetActiveHours'), @($wu, 'ActiveHoursStart'), @($wu, 'ActiveHoursEnd'),
    @('HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters', 'DisabledComponents'),
    @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore', 'SystemRestorePointCreationFrequency'),
    @('HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters', 'NtpServer'),
    @('HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters', 'Type'),
    @('HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Config', 'AnnounceFlags'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects', 'VisualFXSetting'),
    @('HKCU:\Control Panel\Desktop', 'UserPreferencesMask'), @('HKCU:\Control Panel\Desktop', 'MenuShowDelay'),
    @('HKCU:\Control Panel\Desktop', 'FontSmoothing'), @('HKCU:\Control Panel\Desktop\WindowMetrics', 'MinAnimate'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', 'EnableTransparency'),
    @("$pol\DataCollection", 'AllowTelemetry'), @("$pol\AppPrivacy", 'LetAppsRunInBackground'), @("$pol\GameDVR", 'AllowGameDVR'),
    @("$pol\DeliveryOptimization", 'DODownloadMode'), @('HKLM:\SOFTWARE\Policies\Microsoft\Edge', 'StartupBoostEnabled'),
    @('HKLM:\SOFTWARE\Policies\Microsoft\Edge', 'BackgroundModeEnabled'), @("$pol\CloudContent", 'DisableWindowsConsumerFeatures'),
    @("$pol\CloudContent", 'DisableSoftLanding'),
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement', 'ScoobeSystemSettingEnabled'),
    @($def, 'DisableAntiSpyware'), @($def, 'DisableAntiVirus'),
    @("$def\Real-Time Protection", 'DisableRealtimeMonitoring'), @("$def\Real-Time Protection", 'DisableBehaviorMonitoring'),
    @("$def\Real-Time Protection", 'DisableOnAccessProtection'), @("$def\Real-Time Protection", 'DisableScanOnRealtimeEnable'),
    @("$def\Real-Time Protection", 'DisableIOAVProtection')
)
foreach ($n in @('SystemPaneSuggestionsEnabled', 'SilentInstalledAppsEnabled', 'SoftLandingEnabled', 'RotatingLockScreenEnabled', 'RotatingLockScreenOverlayEnabled', 'SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'SubscribedContent-310093Enabled')) { $voci += ,@($cdm, $n) }
foreach ($x in @(VociAvvio)) { $voci += ,@($x.Chiave, $x.Nome) }
$voci += ,@('HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\MSTeams_8wekyb3d8bbwe\TeamsTfwStartupTask', 'State')
foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}')) { if ($k.PSChildName -match '^\d{4}$') { $voci += ,@($k.PSPath, 'PnPCapabilities') } }
foreach ($v in @(VociVeloci)) { $voci += ,@($v[0], $v[1]) }
foreach ($v in @(VociBloccoWU -tutte)) { $voci += ,@($v[0], $v[1]) }
$reg = @(FotoRegistro $voci)
$reg | Export-Clixml -LiteralPath (Join-Path $b 'registro.xml')
@(FotoAttivita) | Export-Clixml -LiteralPath (Join-Path $b 'attivita_extra.xml')
$tc = Get-NetTeredoConfiguration
if ($tc) { Set-Content -LiteralPath (Join-Path $b 'teredo.txt') -Value ([string]$tc.Type) }

$svc = foreach ($n in @('DiagTrack', 'dmwappushservice', 'SysMain', 'WSearch', 'MapsBroker', 'RetailDemo', 'WerSvc', 'lfsvc', 'Fax', 'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc', 'XboxGipSvc', 'w32time', 'WinDefend', 'wuauserv', 'bits', 'WSAIFabricSvc')) {
    $s = Get-CimInstance Win32_Service -Filter ("Name='" + $n + "'")
    if ($s) { [pscustomobject]@{ Name = $n; StartMode = $s.StartMode; Delayed = [bool]$s.DelayedAutoStart; State = $s.State } }
}
$svc | Export-Clixml -LiteralPath (Join-Path $b 'servizi.xml')

$mp = Get-MpPreference
if ($mp) {
    [pscustomobject]@{
        DisableRealtimeMonitoring = $mp.DisableRealtimeMonitoring; DisableBehaviorMonitoring = $mp.DisableBehaviorMonitoring
        DisableIOAVProtection = $mp.DisableIOAVProtection; ScanParameters = $mp.ScanParameters; ScanScheduleDay = $mp.ScanScheduleDay
        ScanScheduleTime = [string]$mp.ScanScheduleTime; ScanAvgCPULoadFactor = $mp.ScanAvgCPULoadFactor; EnableLowCpuPriority = $mp.EnableLowCpuPriority
        CheckForSignaturesBeforeRunningScan = $mp.CheckForSignaturesBeforeRunningScan
        ExclusionPath = @($mp.ExclusionPath); ExclusionProcess = @($mp.ExclusionProcess); ExclusionExtension = @($mp.ExclusionExtension)
    } | Export-Clixml -LiteralPath (Join-Path $b 'defender.xml')
}

Get-NetAdapterBinding -ComponentID ms_tcpip6 | Select-Object Name, Enabled | Export-Clixml -LiteralPath (Join-Path $b 'ipv6.xml')
Get-NetConnectionProfile | Select-Object InterfaceAlias, @{ n = 'NetworkCategory'; e = { [string]$_.NetworkCategory } } | Export-Clixml -LiteralPath (Join-Path $b 'reti.xml')
Remove-Item -LiteralPath (Join-Path $b 'firewall.wfw')
& netsh advfirewall export (Join-Path $b 'firewall.wfw') | Out-Null

$guid = $null
$m = [regex]::Match((& powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
if ($m.Success) { $guid = $m.Value }
$hib = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Power').HibernateEnabled
[pscustomobject]@{ Guid = $guid; Hibernate = $hib; Fuso = (Get-TimeZone).Id } | Export-Clixml -LiteralPath (Join-Path $b 'energia_ora.xml')

$sd = $null
if (Get-ScheduledTask -TaskName $env:NOME_ATTIVITA -TaskPath '\') { $sd = Export-ScheduledTask -TaskName $env:NOME_ATTIVITA -TaskPath '\' }
[pscustomobject]@{
    ShutdownXml = $sd
    SqlEsisteva = [bool](Get-ScheduledTask -TaskName 'Manutenzione SQL')
    DiagEsisteva = [bool](Get-ScheduledTask -TaskName 'Diagnosi PC')
    PuliziaEsisteva = [bool](Get-ScheduledTask -TaskName 'Pulizia settimanale')
    ControlloEsisteva = [bool](Get-ScheduledTask -TaskName 'Controllo giornaliero')
} | Export-Clixml -LiteralPath (Join-Path $b 'attivita.xml')

@(Get-AppxPackage -AllUsers | ForEach-Object { $_.Name } | Sort-Object -Unique) | Export-Clixml -LiteralPath (Join-Path $b 'app.xml')

Set-Content -LiteralPath (Join-Path $b 'completato.txt') -Value ('Configurazione originale salvata il ' + (Get-Date -Format 'dd/MM/yyyy HH:mm'))
Write-Host '      OK - configurazione originale salvata in C:\Manutenzione\backup_originale'
#FINE_BACKUP

#INIZIO_RIPRISTINO
$b = Join-Path $env:LOGDIR 'backup_originale'
function F($n) { Join-Path $b $n }

Write-Host '      [1/9] Attivita pianificate...'
$a = Import-Clixml -LiteralPath (F 'attivita.xml')
if ($a) {
    if ($a.ShutdownXml) { Register-ScheduledTask -TaskName $env:NOME_ATTIVITA -TaskPath '\' -Xml $a.ShutdownXml -Force | Out-Null }
    else { Unregister-ScheduledTask -TaskName $env:NOME_ATTIVITA -TaskPath '\' -Confirm:$false }
    if (-not $a.SqlEsisteva) { Unregister-ScheduledTask -TaskName 'Manutenzione SQL' -Confirm:$false }
    if (-not $a.DiagEsisteva) { Stop-ScheduledTask -TaskName 'Diagnosi PC'; Unregister-ScheduledTask -TaskName 'Diagnosi PC' -Confirm:$false }
    Stop-ScheduledTask -TaskName 'Diagnosi PC riprendi'; Unregister-ScheduledTask -TaskName 'Diagnosi PC riprendi' -Confirm:$false
    Stop-ScheduledTask -TaskName 'Controllo dispositivi'; Unregister-ScheduledTask -TaskName 'Controllo dispositivi' -Confirm:$false
    Stop-ScheduledTask -TaskName 'Segnale accensione'; Unregister-ScheduledTask -TaskName 'Segnale accensione' -Confirm:$false
    Stop-ScheduledTask -TaskName 'Avvio PC'; Unregister-ScheduledTask -TaskName 'Avvio PC' -Confirm:$false
    Stop-ScheduledTask -TaskName 'File dall ufficio'; Unregister-ScheduledTask -TaskName 'File dall ufficio' -Confirm:$false
    Stop-ScheduledTask -TaskName 'File dall ufficio subito'; Unregister-ScheduledTask -TaskName 'File dall ufficio subito' -Confirm:$false
    Get-ChildItem -LiteralPath (Join-Path $env:LOGDIR 'file_ufficio') -Filter '*.part' | Remove-Item -Force
    Unregister-ScheduledTask -TaskName 'Aggiornamento manutenzione' -Confirm:$false
    Remove-Item -LiteralPath (Join-Path $env:LOGDIR 'diagnosi_in_corso.txt') -Force
    if (-not $a.PuliziaEsisteva) { Stop-ScheduledTask -TaskName 'Pulizia settimanale'; Unregister-ScheduledTask -TaskName 'Pulizia settimanale' -Confirm:$false }
    if (-not $a.ControlloEsisteva) { Stop-ScheduledTask -TaskName 'Controllo giornaliero'; Unregister-ScheduledTask -TaskName 'Controllo giornaliero' -Confirm:$false }
}
if (Test-Path -LiteralPath (F 'attivita_extra.xml')) {
    foreach ($x in @(Import-Clixml -LiteralPath (F 'attivita_extra.xml'))) {
        if ($x.Stato -ne 'Disabled') { $d = DividiAttivita $x.Percorso; Enable-ScheduledTask -TaskPath $d[0] -TaskName $d[1] | Out-Null }
    }
}

Write-Host '      [2/9] Registro di sistema...'
$reg = @(Import-Clixml -LiteralPath (F 'registro.xml'))
foreach ($r in $reg) {
    if ($r.Exists) {
        if (-not (Test-Path -LiteralPath $r.Path)) { New-Item -Path $r.Path -Force | Out-Null }
        New-ItemProperty -LiteralPath $r.Path -Name $r.Name -Value $r.Data -PropertyType $r.Kind -Force | Out-Null
    } else {
        Remove-ItemProperty -LiteralPath $r.Path -Name $r.Name
    }
}
$nuove = @($reg | Where-Object { -not $_.KeyExists } | ForEach-Object { $_.Path } | Sort-Object -Unique | Sort-Object { $_.Length } -Descending)
foreach ($p in $nuove) {
    $key = Get-Item -LiteralPath $p
    if ($key -and $key.ValueCount -eq 0 -and $key.SubKeyCount -eq 0) { Remove-Item -LiteralPath $p }
}

Write-Host '      [3/9] Servizi di Windows...'
foreach ($s in @(Import-Clixml -LiteralPath (F 'servizi.xml'))) {
    $modo = $null
    if ($s.StartMode -eq 'Auto') { if ($s.Delayed) { $modo = 'delayed-auto' } else { $modo = 'auto' } }
    elseif ($s.StartMode -eq 'Manual') { $modo = 'demand' }
    elseif ($s.StartMode -eq 'Disabled') { $modo = 'disabled' }
    if ($modo) { & sc.exe config $s.Name start= $modo | Out-Null }
    if ($s.Delayed -and $modo -ne 'delayed-auto') { Set-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $s.Name) -Name DelayedAutoStart -Value 1 -Type DWord }
    if ($s.State -eq 'Running') { Start-Service -Name $s.Name }
}

Write-Host '      [4/9] Antivirus Defender...'
$o = Import-Clixml -LiteralPath (F 'defender.xml')
$mp = Get-MpPreference
if ($o -and $mp) {
    foreach ($x in @($mp.ExclusionPath)) { if ($x -and (@($o.ExclusionPath) -notcontains $x)) { Remove-MpPreference -ExclusionPath $x } }
    foreach ($x in @($mp.ExclusionProcess)) { if ($x -and (@($o.ExclusionProcess) -notcontains $x)) { Remove-MpPreference -ExclusionProcess $x } }
    foreach ($x in @($mp.ExclusionExtension)) { if ($x -and (@($o.ExclusionExtension) -notcontains $x)) { Remove-MpPreference -ExclusionExtension $x } }
    if ($o.ScanParameters -ne $null) { Set-MpPreference -ScanParameters $o.ScanParameters }
    if ($o.ScanScheduleDay -ne $null) { Set-MpPreference -ScanScheduleDay $o.ScanScheduleDay }
    if ($o.ScanScheduleTime) { Set-MpPreference -ScanScheduleTime ([string]$o.ScanScheduleTime) }
    if ($o.ScanAvgCPULoadFactor -ne $null) { Set-MpPreference -ScanAvgCPULoadFactor $o.ScanAvgCPULoadFactor }
    if ($o.EnableLowCpuPriority -ne $null) { Set-MpPreference -EnableLowCpuPriority $o.EnableLowCpuPriority }
    if ($o.CheckForSignaturesBeforeRunningScan -ne $null) { Set-MpPreference -CheckForSignaturesBeforeRunningScan $o.CheckForSignaturesBeforeRunningScan }
    if ($o.DisableIOAVProtection -ne $null) { Set-MpPreference -DisableIOAVProtection $o.DisableIOAVProtection }
    if ($o.DisableBehaviorMonitoring -ne $null) { Set-MpPreference -DisableBehaviorMonitoring $o.DisableBehaviorMonitoring }
    if ($o.DisableRealtimeMonitoring -ne $null) { Set-MpPreference -DisableRealtimeMonitoring $o.DisableRealtimeMonitoring }
}

Write-Host '      [5/9] Firewall e tipo di rete...'
if (Test-Path -LiteralPath (F 'firewall.wfw')) { & netsh advfirewall import (F 'firewall.wfw') | Out-Null }
foreach ($r in @(Import-Clixml -LiteralPath (F 'reti.xml'))) {
    if ($r.NetworkCategory -ne 'DomainAuthenticated') { Set-NetConnectionProfile -InterfaceAlias $r.InterfaceAlias -NetworkCategory ([string]$r.NetworkCategory) }
}
if (Test-Path -LiteralPath (F 'teredo.txt')) { $tt = ([string](Get-Content -LiteralPath (F 'teredo.txt') | Select-Object -First 1)).Trim(); if ($tt) { Set-NetTeredoConfiguration -Type $tt } }

Write-Host '      [6/9] IPv6...'
foreach ($x in @(Import-Clixml -LiteralPath (F 'ipv6.xml'))) {
    if ($x.Enabled) { Enable-NetAdapterBinding -Name $x.Name -ComponentID ms_tcpip6 } else { Disable-NetAdapterBinding -Name $x.Name -ComponentID ms_tcpip6 }
}

Write-Host '      [7/9] Risparmio energia...'
$e = Import-Clixml -LiteralPath (F 'energia_ora.xml')
if ($e) {
    if ($e.Guid) { & powercfg /setactive $e.Guid 2>&1 | Out-Null }
    & powercfg /delete 6f1b2c3d-0000-4000-8000-000000000001 2>&1 | Out-Null
    if ($e.Hibernate -eq 1) { & powercfg /h on 2>&1 | Out-Null }
}

Write-Host '      [8/9] Fuso orario e sincronizzazione ora...'
if ($e -and $e.Fuso) { Set-TimeZone -Id $e.Fuso }
Restart-Service -Name w32time
& w32tm /config /update 2>&1 | Out-Null
Restart-Service -Name wuauserv

Write-Host '      [9/9] App rimosse...'
$prima = @(Import-Clixml -LiteralPath (F 'app.xml'))
$ora = @(Get-AppxPackage -AllUsers | ForEach-Object { $_.Name } | Sort-Object -Unique)
$mancano = @($prima | Where-Object { $ora -notcontains $_ })
if ($mancano.Count -gt 0) {
    Write-Host '       Queste app sono state rimosse e NON tornano da sole.'
    Write-Host '       Se servono, si reinstallano gratis dal Microsoft Store:'
    $mancano | ForEach-Object { Write-Host ('         - ' + $_) }
} else { Write-Host '       Nessuna app mancante' }
Write-Host ''
Write-Host '      RIPRISTINO COMPLETATO - serve un riavvio'
#FINE_RIPRISTINO

#INIZIO_SQLRIPR
# Ripristino impostazioni SQL originali (eseguito come SYSTEM)
$b = Join-Path $PSScriptRoot 'backup_originale'
$out = Join-Path $PSScriptRoot 'ripristino_sql_esito.txt'
Remove-Item -LiteralPath $out
function W($t) { Add-Content -LiteralPath $out -Value ('       ' + $t) }
$sys = NomeSystem
foreach ($i in @(Import-Clixml -LiteralPath (Join-Path $b 'sql.xml'))) {
    $cn = Connetti ([pscustomobject]@{ Server = $i.Istanza }) $false $false
    if (-not $cn) { W ('ERRORE: non riesco a collegarmi a ' + $i.Istanza); continue }
    foreach ($d in @($i.Db)) {
        $t = ''
        if ($d.AutoClose) { $t += 'ALTER DATABASE ' + (Q $d.Name) + ' SET AUTO_CLOSE ON; ' }
        if ($d.AutoShrink) { $t += 'ALTER DATABASE ' + (Q $d.Name) + ' SET AUTO_SHRINK ON; ' }
        if ($t) {
            try { SqlEsegui $cn $t 120; W ($i.Istanza + ' | ' + $d.Name + ': AUTO_CLOSE/AUTO_SHRINK rimessi come prima') } catch { W ('ERRORE su ' + $d.Name + ': ' + $_.Exception.Message) }
        }
    }
    $cn.Close()
}
$fb = Join-Path $b 'sql_file.xml'
if (Test-Path -LiteralPath $fb) {
    foreach ($g in @(@(Import-Clixml -LiteralPath $fb) | Group-Object Istanza)) {
        $cn = Connetti ([pscustomobject]@{ Server = $g.Name }) $false $false
        if (-not $cn) { W ('ERRORE: non riesco a collegarmi a ' + $g.Name); continue }
        $err = 0
        foreach ($x in $g.Group) {
            try {
                if ($x.File) {
                    $v = [string]([int64]$x.Crescita * 8) + 'KB'
                    if ($x.Percento) { $v = [string]$x.Crescita + '%' }
                    SqlEsegui $cn ('ALTER DATABASE ' + (Q $x.Db) + " MODIFY FILE (NAME = N'" + ([string]$x.File).Replace("'", "''") + "', FILEGROWTH = " + $v + ')') 120
                } elseif ($x.Verifica) { SqlEsegui $cn ('ALTER DATABASE ' + (Q $x.Db) + ' SET PAGE_VERIFY ' + $x.Verifica) 120 }
            } catch { $err++; W ('ERRORE su ' + $x.Db + ': ' + $_.Exception.Message) }
        }
        if ($err -eq 0) { W ($g.Name + ': crescita file e verifica pagine rimesse come prima') }
        $cn.Close()
    }
}
$fc = Join-Path $b 'sql_config.xml'
if (Test-Path -LiteralPath $fc) {
    foreach ($x in @(Import-Clixml -LiteralPath $fc)) {
        $cn = Connetti ([pscustomobject]@{ Server = $x.Istanza }) $false $false
        if (-not $cn) { W ('ERRORE: non riesco a collegarmi a ' + $x.Istanza) }
        else {
            try {
                SqlEsegui $cn ("EXEC sp_configure 'show advanced options', 1; RECONFIGURE; EXEC sp_configure 'cost threshold for parallelism', " + [int]$x.Soglia + "; EXEC sp_configure 'optimize for ad hoc workloads', " + [int]$x.AdHoc + '; RECONFIGURE;') 120
                if (SpegniProblemiSql $cn) { W ($x.Istanza + ': registrazione dei problemi SQL tolta') }
                if ($x.PSObject.Properties['Blocchi']) { SqlEsegui $cn ("EXEC sp_configure 'show advanced options', 1; RECONFIGURE; EXEC sp_configure 'blocked process threshold (s)', " + [int]$x.Blocchi + '; RECONFIGURE;') 120 }
                if ([int]$x.Avanzate -eq 0) { SqlEsegui $cn "EXEC sp_configure 'show advanced options', 0; RECONFIGURE;" 120 }
                try { Get-ChildItem -LiteralPath (Split-Path ([string](SqlValore $cn "SELECT CAST(SERVERPROPERTY('ErrorLogFileName') AS nvarchar(400))"))) -Filter 'negozio_problemi*.xel' | Remove-Item -Force } catch { }
                W ($x.Istanza + ': soglia parallelismo e ad hoc rimessi come prima')
            } catch { W ('ERRORE impostazioni ' + $x.Istanza + ': ' + $_.Exception.Message) }
            $cn.Close()
        }
        if ($x.Concesso -and $x.Account) {
            try { $e = DirittoVolume $x.Account $false; if ($e -eq 0 -or $e -eq 2) { W ('Inizializzazione veloce dei file tolta a ' + $x.Account + ' (come prima, dal prossimo avvio)') } else { W ('ERRORE togliendo il diritto: codice ' + $e) } }
            catch { W ('ERRORE togliendo il diritto: ' + $_.Exception.Message) }
        }
    }
}
# per ultimo: tolgo a SYSTEM i permessi su SQL se prima non li aveva (servono per i passi sopra)
foreach ($i in @(Import-Clixml -LiteralPath (Join-Path $b 'sql.xml'))) {
    if ([int]$i.SystemSysadmin -eq 1) { continue }
    $cn = Connetti ([pscustomobject]@{ Server = $i.Istanza }) $false $false
    if (-not $cn) { continue }
    try { SqlEsegui $cn ('ALTER SERVER ROLE sysadmin DROP MEMBER ' + (Q $sys)) 120; W ($i.Istanza + ': permessi di SYSTEM su SQL tolti (come prima)') } catch { W ('ERRORE permessi: ' + $_.Exception.Message) }
    $cn.Close()
}
W 'SQL: ripristino terminato'
#FINE_SQLRIPR

#INIZIO_AVVIO
$fatti = 0
foreach ($x in @(VociAvvio)) {
    if ($x.Attivo -and ($x.Nome -match 'OneDrive|Teams')) {
        ImpostaAvvio $x $false
        Write-Host ('       - ' + $x.Nome + ': non parte piu con Windows')
        $fatti++
    }
}
$nt = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\MSTeams_8wekyb3d8bbwe\TeamsTfwStartupTask'
if (Test-Path -LiteralPath $nt) {
    Set-ItemProperty -LiteralPath $nt -Name State -Value 1 -Type DWord
    Write-Host '       - Teams (nuovo): non parte piu con Windows'
    $fatti++
}
if ($fatti -eq 0) { Write-Host '       Nessun OneDrive o Teams all avvio' }
#FINE_AVVIO

#INIZIO_STATOEXTRA
Write-Host '--- Database SQL: spazio usato rispetto al limite Express ---'
$istanze = @(DatabaseSpazio)
if ($istanze.Count -eq 0) { Write-Host '   Nessun SQL Server su questo PC' }
foreach ($x in $istanze) {
    $i = $x.Istanza
    Write-Host ('   ' + $i.Nome + '  (SQL Server ' + $i.Versione + ' ' + $i.Edizione + ', ' + $i.Patch + ')')
    if (@($x.Database).Count -eq 0) { Write-Host '     Nessun database trovato' }
    foreach ($d in @($x.Database)) {
        $txt = '     ' + $d.Nome + ': ' + $d.MB + ' MB'
        if ($x.Limite -gt 0) {
            $txt += '  su ' + ($x.Limite / 1024) + ' GB  (' + $d.Perc + '%)'
            if ($d.Perc -ge 80) { $txt += '   <-- ATTENZIONE: vicino al limite!' }
        }
        Write-Host $txt
    }
    if ($x.Limite -eq 10240) { Write-Host '     Limite Express 10 GB per database: con SQL 2025 Express diventa 50 GB (opzione 6, poi 2)' }
}

Write-Host ''
Write-Host '--- SSMS (SQL Server Management Studio) ---'
$ssms = @(ElencoSSMS)
if ($ssms.Count -eq 0) { Write-Host '   Non installato' } else { foreach ($x in $ssms) { Write-Host ('   SSMS ' + $x.catalog.productDisplayVersion) } }

Write-Host ''
Write-Host '--- Programmi che partono con Windows ---'
$voci = @(VociAvvio)
foreach ($x in $voci) {
    $st = 'Disattivato'
    if ($x.Attivo) { $st = 'Attivo' }
    Write-Host ('   [' + $st + '] ' + $x.Nome)
}
if ($voci.Count -eq 0) { Write-Host '   Nessuno' } else { Write-Host '   Per scegliere cosa disattivare: opzione 7' }

Write-Host ''
Write-Host '--- Memoria virtuale (file di paging) ---'
$cs = Get-CimInstance Win32_ComputerSystem
$pfu = @(Get-CimInstance Win32_PageFileUsage)
if ($cs.AutomaticManagedPagefile) { Write-Host '   Gestita da Windows (OK)' }
elseif ($pfu.Count -gt 0) { Write-Host ('   Impostata a mano: ' + (($pfu | ForEach-Object { $_.Name + ' ' + $_.AllocatedBaseSize + ' MB' }) -join ', ')) }
else { Write-Host '   ATTENZIONE: memoria virtuale DISATTIVATA - il programma puo bloccarsi quando la RAM finisce' }

Write-Host ''
Write-Host '--- Programmi di controllo remoto in esecuzione ---'
$fam = [ordered]@{ 'AnyDesk' = '^AnyDesk'; 'TeamViewer' = '^TeamViewer'; 'VNC' = 'vnc'; 'RustDesk' = '^RustDesk'; 'ScreenConnect' = 'ScreenConnect' }
$proc = @(Get-Process | ForEach-Object { $_.ProcessName })
$trovati = @()
foreach ($f in $fam.Keys) { if (@($proc | Where-Object { $_ -match $fam[$f] }).Count -gt 0) { $trovati += $f } }
if ($trovati.Count -eq 0) { Write-Host '   Nessuno' } else { Write-Host ('   ' + ($trovati -join ', ')) }
if ($trovati.Count -gt 1) { Write-Host '   Consiglio: tienine uno solo (es. AnyDesk) e disinstalla gli altri: meno RAM usata e meno rischi' }
#FINE_STATOEXTRA

#INIZIO_SQLUPDATE
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$dl = Join-Path $env:LOGDIR 'download'
New-Item -ItemType Directory -Force -Path $dl | Out-Null
$URL_SQL = 'https://download.microsoft.com/download/7ab8f535-7eb8-4b16-82eb-eca0fa2d38f3/SQL2025-SSEI-Expr.exe'
$URL_SSMS = 'https://aka.ms/ssms/22/release/vs_SSMS.exe'
$riavvio = $false

$libero = LiberoC
Write-Host ('       Spazio libero su C: ' + $libero + ' GB')
if ($libero -lt 8) { Write-Host '       ATTENZIONE: servono almeno 8 GB liberi. Fai prima la pulizia (opzione 8, poi 1).'; return }

# ---------------- 1) SQL Server: passaggio a SQL Server 2025 ----------------
Write-Host ''
Write-Host '   --- 1) Versione di SQL Server ---'
$lista = @(Istanze)
if ($lista.Count -eq 0) { Write-Host '       Nessun SQL Server su questo PC' } else { AvvisaCasseCollegate }
foreach ($i in $lista) {
    Write-Host ('       ' + $i.Nome + ': SQL Server ' + $i.Versione + ' ' + $i.Edizione + ' (' + $i.Patch + ')')
    if ($i.Edizione -notlike '*Express*') { Write-Host '       Non e Express: aggiornamento automatico non previsto, va fatto a mano'; continue }
    if ($i.Mag -ge 17) { Write-Host '       Gia SQL Server 2025'; continue }
    if ($i.Mag -lt 12) { Write-Host '       Troppo vecchio per aggiornare direttamente a 2025: serve reinstallare'; continue }
    if (-not (Chiedi ('       Aggiorno ' + $i.Nome + ' da SQL ' + $i.Versione + ' a SQL 2025? Non si torna indietro con l opzione 9, poi 4.') $true)) { Write-Host '       Saltato'; continue }

    Write-Host '       Backup di sicurezza dei database prima di aggiornare...'
    $backupOk = $false
    $cn = Connetti $i $true $false
    if ($cn) { $backupOk = BackupDatabase $cn 'prima_di_SQL2025'; $cn.Close() }
    if (-not $backupOk) {
        Write-Host '       Backup NON riuscito.'
        if (-not (Chiedi '       Continuare SENZA backup? (sconsigliato)' $false)) { Write-Host '       Aggiornamento annullato'; continue }
    }

    # file di SQL 2025 nella stessa lingua dell installazione attuale
    $cul = 'en-US'
    try { $cul = [Globalization.CultureInfo]::GetCultureInfo($i.Lingua).Name } catch { }
    if (-not $cul) { $cul = 'en-US' }
    $ssei = Join-Path $dl 'SQL2025-SSEI-Expr.exe'
    if (-not (Scarica $URL_SQL $ssei)) { continue }
    $media = Join-Path $dl ('sql2025_' + $cul)
    Remove-Item -LiteralPath $media -Recurse -Force
    New-Item -ItemType Directory -Force -Path $media | Out-Null
    Write-Host ('       Scarico SQL Server 2025 Express in lingua ' + $cul + ' (circa 300 MB)...')
    $rc = Avvia $ssei @('/ACTION=Download', ('/MEDIAPATH=' + $media), '/MEDIATYPE=Core', ('/LANGUAGE=' + $cul), '/QUIET')
    $pkg = Get-ChildItem -LiteralPath $media -Recurse -File | Where-Object { $_.Name -like 'SQLEXPR*.exe' } | Select-Object -First 1
    if (-not $pkg) { Write-Host ('       ERRORE: download non riuscito (codice ' + $rc + '). Log: C:\Program Files\Microsoft SQL Server\170\SSEI\LogFiles'); continue }
    $estr = Join-Path $media 'estratto'
    Write-Host '       Estraggo i file di installazione...'
    $rc = Avvia $pkg.FullName @('/q', ('/x:' + $estr))
    $setup = Join-Path $estr 'setup.exe'
    if (-not (Test-Path -LiteralPath $setup)) { Write-Host ('       ERRORE estrazione (codice ' + $rc + ')'); continue }

    Write-Host ('       Aggiorno ' + $i.Nome + ' a SQL Server 2025 (10-20 minuti, NON spegnere)...')
    $rc = Avvia $setup @('/Q', '/ACTION=Upgrade', ('/INSTANCENAME=' + $i.Nome), '/IACCEPTSQLSERVERLICENSETERMS', '/UPDATEENABLED=False') $estr
    $sum = 'C:\Program Files\Microsoft SQL Server\170\Setup Bootstrap\Log\Summary.txt'
    if (Test-Path -LiteralPath $sum) { Get-Content -LiteralPath $sum | Where-Object { $_ -match 'Final result|Exit message|Requires restart' } | Select-Object -First 4 | ForEach-Object { Write-Host ('         ' + $_.Trim()) } }
    $dopo = @(Istanze) | Where-Object { $_.Nome -eq $i.Nome } | Select-Object -First 1
    if (($rc -eq 0 -or $rc -eq 3010) -and $dopo -and $dopo.Mag -ge 17) {
        Write-Host ('       OK - ' + $i.Nome + ' ora e SQL Server 2025 (' + $dopo.Patch + ')')
        Log ('SQL ' + $i.Nome + ' aggiornato da ' + $i.Versione + ' a 2025')
        Set-Content -LiteralPath (Join-Path $env:TEMP 'sql_aggiornato.flag') -Value 'ok'
        if ($rc -eq 3010) { $riavvio = $true }
    } else {
        $txtSum = ''; if (Test-Path -LiteralPath $sum) { $txtSum = [string](Get-Content -LiteralPath $sum -Raw) }
        if ($txtSum -match 'must restart|restart is required|riavviare|riavvio') {
            # Windows aspetta un riavvio (di solito da un aggiornamento appena fatto): SQL non ha cambiato niente
            Write-Host '       NON aggiornato: Windows aspetta un RIAVVIO (da un aggiornamento fatto prima).'
            Write-Host '       SQL e i database sono rimasti come prima. Riavvia il PC e rilancia questa opzione.'
            Log ('SQL ' + $i.Nome + ' non aggiornato a 2025: serve prima un riavvio del PC')
        } else {
            Write-Host ('       ERRORE aggiornamento (codice ' + $rc + '). Dettagli: ' + $sum)
            Log ('ERRORE aggiornamento SQL ' + $i.Nome + ' codice ' + $rc)
        }
    }
}

# ---------------- 2) SQL Server Management Studio ----------------
Write-Host ''
Write-Host '   --- 2) SQL Server Management Studio (SSMS) ---'
$ss = @(ElencoSSMS)
$sv = @(SSMSVecchi)
foreach ($s in $ss) { Write-Host ('       Installato: SSMS ' + $s.catalog.productDisplayVersion + '  (' + $s.installationPath + ')') }
foreach ($v in $sv) { Write-Host ('       Installato: ' + $v.DisplayName + '  (versione vecchia)') }
$s22 = $null
foreach ($s in $ss) { if (-not $s22 -and (E22 $s)) { $s22 = $s } }
$fare = $true
if (-not $s22) {
    if ($ss.Count -eq 0 -and $sv.Count -eq 0) { $fare = Chiedi '       SSMS non e installato. Installarlo? (serve solo se lo usi su questo PC)' $false }
    else { $fare = Chiedi '       Installo SSMS 22 (ultima versione)?' $true }
}
if ($fare) {
    $bs = Join-Path $dl 'vs_SSMS.exe'
    if (Scarica $URL_SSMS $bs) {
        if ($s22) {
            Write-Host '       Aggiorno SSMS 22 all ultima versione (qualche minuto)...'
            $rc = Avvia $bs @('update', '--installPath', ('"' + $s22.installationPath + '"'), '--quiet', '--wait', '--norestart')
        } else {
            Write-Host '       Installo SSMS 22 (10-20 minuti)...'
            $rc = Avvia $bs @('--quiet', '--wait', '--norestart')
        }
        if ($rc -eq 0 -or $rc -eq 3010) {
            $n22 = $null
            foreach ($s in @(ElencoSSMS)) { if (-not $n22 -and (E22 $s)) { $n22 = $s } }
            Write-Host ('       OK - SSMS ' + $n22.catalog.productDisplayVersion)
            Log ('SSMS aggiornato a ' + $n22.catalog.productDisplayVersion)
            if ($rc -eq 3010) { $riavvio = $true }
        } else { Write-Host ('       ERRORE SSMS (codice ' + $rc + '). Log in: ' + $env:TEMP + ' (file dd_*.log)') }
    }
}
foreach ($o in @(ElencoSSMS)) {
    if (E22 $o) { continue }
    Write-Host ('       C e ancora la versione vecchia SSMS ' + $o.catalog.productDisplayVersion)
    if (Chiedi '       Disinstallo la versione vecchia?' $false) {
        $vsi = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\setup.exe'
        $rc = Avvia $vsi @('uninstall', '--installPath', ('"' + $o.installationPath + '"'), '--quiet', '--norestart')
        Write-Host ('       Disinstallazione: codice ' + $rc)
    }
}

$ha22 = [bool](@(ElencoSSMS) | Where-Object { E22 $_ })
foreach ($v in @(SSMSVecchi)) {
    if (-not $ha22) { break }
    Write-Host ('       C e ancora la versione vecchia: ' + $v.DisplayName)
    if (Chiedi '       Disinstallo la versione vecchia? (prima controlla che SSMS 22 si colleghi)' $false) {
        $exe = ''
        if ([string]$v.UninstallString -match '"([^"]+)"') { $exe = $Matches[1] } else { $exe = ([string]$v.UninstallString -split ' /')[0].Trim() }
        $rc = Avvia $exe @('/uninstall', '/quiet', '/norestart')
        Write-Host ('       Disinstallazione: codice ' + $rc + $(if ($rc -eq 0 -or $rc -eq 3010) { ' (OK)' } else { '' }))
        Log ('Disinstallato ' + $v.DisplayName + ': codice ' + $rc)
    }
}

Remove-Item -LiteralPath $dl -Recurse -Force
Write-Host ''
Write-Host '   I file di installazione scaricati sono stati cancellati.'
if (@(Istanze).Count -gt 0) {
    Write-Host '   I backup dei database fatti prima di aggiornare restano nella cartella Backup di SQL:'
    Write-Host '   se tra qualche giorno tutto funziona, puoi cancellarli.'
}
if ($riavvio) { Write-Host '   FATTO - serve un RIAVVIO per completare' } else { Write-Host '   FATTO' }
#FINE_SQLUPDATE

#INIZIO_PROFILOSQL
# Opzione 6 > 4: salvo le impostazioni SQL di questo negozio come modello per i PC nuovi (su Google e in un file)
Write-Host ''
$p = LeggiProfiloSql
if (-not $p) { Write-Host '   Su questo PC non c e SQL Server: lancialo sul PC principale di un negozio che funziona.'; return }
if (-not $p.Collation) { Write-Host '   Non riesco a leggere SQL (serve la password di sa?). Riprova.'; return }
Write-Host '   Impostazioni SQL di questo negozio:'
foreach ($k in $p.Keys) { Write-Host ('     ' + $k.PadRight(10) + ': ' + $p[$k]) }
$j = $p | ConvertTo-Json -Compress
Set-Content -LiteralPath (Join-Path $env:LOGDIR 'profilo_sql.txt') -Value $j -Encoding ASCII
if (-not (LeggiGoogle) -and -not $AUTO) {
    # cosi il modello va subito su Google e i PC nuovi lo trovano da soli
    $lg = ([string](Read-Host '   Google non e collegato su questo PC. Incolla il link della web app (finisce con /exec) - INVIO = salta')).Trim()
    if ($lg -match '^https?://\S+/exec\S*$') { Set-Content -LiteralPath (Join-Path $env:LOGDIR 'google.txt') -Value $lg -Encoding ASCII; Log 'Collegamento con Google impostato (6 > 4)' }
    elseif ($lg) { Write-Host '   Link non valido (deve finire con /exec): lo metti dopo con impostazioni del negozio > 3' }
}
if (LeggiGoogle) {
    $r = ChiamaGoogle (@{ tipo = 'profilo'; dati = $j; pc = $env:COMPUTERNAME }) 60
    if ($r -and $r.Trim().StartsWith('OK')) { Write-Host '   OK - salvato su Google: i PC nuovi lo prendono da li (opzione 10)' }
    else { Write-Host ('   Google non risponde (' + $script:ErroreGoogle + '). Il modello e salvato in ' + (Join-Path $env:LOGDIR 'profilo_sql.txt') + ': copialo sul PC nuovo accanto a questo file.') }
} else { Write-Host ('   Google non e collegato. Il modello e salvato in ' + (Join-Path $env:LOGDIR 'profilo_sql.txt') + ': copialo sul PC nuovo accanto a questo file.') }
Log ('Modello SQL salvato: ' + $j)
#FINE_PROFILOSQL

#INIZIO_REGISTRATORE
# Registratore problemi cassa (attivita "Registratore blocchi cassa", parte all accesso di chi usa la cassa).
# Salva SOLO quando c e un problema: la cassa si blocca, viene chiusa a forza o va in errore, mostra un messaggio di errore,
# un apparecchio (POS, stampante, Paypod, principale) sparisce dalla rete. Ogni rapporto comincia con la CAUSA PROBABILE.
# Il resto (tocchi, collegamenti di rete degli ultimi 10 minuti) sta solo in memoria. Non chiude e non cambia niente.
$modo = [string]$args[0]
$dir = Join-Path (CartellaManutenzione) 'blocchi'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$log = Join-Path $dir ('registro_' + $env:COMPUTERNAME + '.txt')
# programma di cassa: TS Retail (cartella TeamSystem). Per i test si puo cambiare
$cassaRx = 'TeamSystem|TSRetail|TS Retail|TS_Retail|RunPortal|TSDesktopPortal|Gamma'
# altri programmi della cassa: solo messaggi di errore e blocchi
$altriRx = 'Epson|FpMate|Paypod|\\CPI|Ingenico|Nexi'
if ($env:REG_CASSA) { $cassaRx = $env:REG_CASSA; $altriRx = 'nessuno_nei_test' }
$sogliaSec = 5
if ($env:REG_SOGLIA) { $sogliaSec = [int]$env:REG_SOGLIA }
# appena aperto il programma carica: per questo tempo una finestra ferma (fino a 60 secondi) e normale
$avvioSec = 90
if ($env:REG_AVVIO -match '^\d+$') { $avvioSec = [int]$env:REG_AVVIO }
$flagSegnala = Join-Path $dir 'segnala.txt'
# parole di un messaggio di errore, e messaggi normali della vendita (articolo sconosciuto...) che non sono un problema del programma
$errRx = '(?i)(errore|\berror\b|exception|eccezione|impossibile|non riuscit|fallit|\bfailed|failure|time-?out|tempo scaduto|scadut|non risponde|non disponibil|non raggiungibil|non collegat|non conness|disconness|negat[ao]|rifiutat|interrott|non valid|violazione|violation|deadlock|memoria insufficiente|out of memory|offline|fuori linea|carta esaurita|fine carta|coperchio|inceppat|smesso di funzionare|stopped working|unhandled|non gestita)'
$forteRx = '(?i)(exception|eccezione|violazione|violation|deadlock|\bsql|database|time-?out|tempo scaduto|connession|connection|comunicazion|non risponde|non raggiungibil|non collegat|non conness|disconness|offline|stampante|fiscale|epson|\bpos\b|terminale|bancomat|paypod|cassa automatica|memoria|out of memory|smesso di funzionare|unhandled|non gestita|0x[0-9a-f]{6,})'
$normaleRx = '(?i)(articol|codic|barcode|\bean\b|prodott|tesser|client|fidel|promozion|buono|password|utente|operator|quantit|prezz|sconto)'
if (-not $env:LOG) { $env:LOG = Join-Path (CartellaManutenzione) ('log_' + $env:COMPUTERNAME + '.txt') }
function Ora { Get-Date -Format 'dd/MM/yyyy HH:mm:ss' }
function RegScrivi($t) { Add-Content -LiteralPath $log -Value ('[' + (Ora) + '] ' + $t) }

# $proposta: la apre il registratore, gia sulla domanda "lo sblocco?"
function Nota($soloNota, $proposta) {
    # una finestra sola, anche se toccano il "!" piu volte
    $mx = New-Object System.Threading.Mutex($false, 'Local\NotaCassa'); if (-not $mx.WaitOne(0)) { return }
    # dall icona: prima faccio fotografare la cassa adesso (anche se non e "Non risponde"), poi chiedo la nota
    if (-not $soloNota) { Set-Content -LiteralPath $flagSegnala -Value (Ora) -Encoding ASCII }
    # finestra a tocchi (gli schermi dei negozi sono touch, senza tastiera)
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $fn = New-Object System.Drawing.Font('Segoe UI', 14)
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Cassa bloccata: cosa e successo?'; $f.TopMost = $true; $f.StartPosition = 'CenterScreen'; $f.Font = $fn
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.AutoSize = $true; $f.AutoSizeMode = 'GrowAndShrink'
    $grande = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold); $rosso = [System.Drawing.Color]::FromArgb(200, 30, 30); $verde = [System.Drawing.Color]::LightGreen
    function Pagina { $x = New-Object System.Windows.Forms.FlowLayoutPanel; $x.FlowDirection = 'TopDown'; $x.WrapContents = $false; $x.AutoSize = $true; $x.Padding = '12,12,12,12'; $x }
    function Tasto($testo, $l, $a, $colore) { $x = New-Object System.Windows.Forms.Button; $x.Text = $testo; $x.Width = $l; $x.Height = $a; if ($colore) { $x.BackColor = $colore }; if ($colore -eq $rosso) { $x.ForeColor = 'White'; $x.Font = $grande }; $x }
    function Scritta($testo, $sopra) { $x = New-Object System.Windows.Forms.Label; $x.Text = $testo; $x.AutoSize = $true; $x.MaximumSize = '700,0'; $x.Margin = ('3,' + $sopra + ',3,6'); $x }
    # pagina 1: chiudi e riapri, oppure che cosa e successo
    $pan = Pagina
    $bc = Tasto "CHIUDI E RIAPRI TS RETAIL`n(prima salvo le prove del problema)" 700 70 $null; $bc.Enabled = $false; $pan.Controls.Add($bc)
    $pan.Controls.Add((Scritta 'Tocca quello che e successo (anche piu di uno), poi SALVA' 8))
    $scelte = New-Object System.Collections.Generic.List[object]
    foreach ($t in @('Pagamento con bancomat: POS ok, scontrino NON stampato', 'Il programma si e bloccato durante il pagamento', 'Il programma non risponde ai tocchi', 'Il programma si e sbloccato da solo', 'Chiuso con Task Manager', 'Riavviato il PC')) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $t; $b.Width = 700; $b.Height = 50; $b.TextAlign = 'MiddleLeft'; $b.Tag = $false; $b.BackColor = [System.Drawing.Color]::WhiteSmoke
        $b.Add_Click({ $this.Tag = -not $this.Tag; $this.BackColor = $(if ($this.Tag) { [System.Drawing.Color]::LightGreen } else { [System.Drawing.Color]::WhiteSmoke }) })
        $pan.Controls.Add($b); $scelte.Add($b)
    }
    $pan.Controls.Add((Scritta 'Altro (se vuoi scrivere):' 8))
    $tb = New-Object System.Windows.Forms.TextBox; $tb.Multiline = $true; $tb.Width = 700; $tb.Height = 46; $pan.Controls.Add($tb)
    $riga = New-Object System.Windows.Forms.FlowLayoutPanel; $riga.AutoSize = $true; $riga.Margin = '0,8,0,0'
    $bk = Tasto 'TASTIERA' 200 60 $null
    $bk.Add_Click({ $tb.Focus(); $tt = Join-Path $env:CommonProgramFiles 'microsoft shared\ink\TabTip.exe'; Start-Process osk.exe; if (-not $?) { Start-Process $tt } })
    $bs = Tasto 'SALVA' 260 60 $verde
    $ba = Tasto 'ANNULLA' 200 60 $null; $ba.DialogResult = 'Cancel'
    $riga.Controls.AddRange(@($bk, $bs, $ba)); $pan.Controls.Add($riga)
    # pagina 2: sei sicuro? Se la cassa sta aspettando il cliente che paga lo dico
    $pan2 = Pagina; $pan2.Visible = $false; $dom = Scritta '' 6; $pan2.Controls.Add($dom)
    $si = Tasto 'SI, CHIUDI E RIAPRI' 700 80 $rosso; $si.Margin = '3,16,3,10'; $pan2.Controls.Add($si)
    $non = Tasto 'NO, TORNA INDIETRO' 700 80 $verde; $pan2.Controls.Add($non)
    $alt = Tasto "PAGAMENTO ANNULLATO O POS SPENTO`nSBLOCCA LO STESSO" 700 60 $null; $alt.Margin = '3,16,3,3'; $alt.Visible = $false; $pan2.Controls.Add($alt)
    # pagina 3: come e andata
    $pan3 = Pagina; $pan3.Visible = $false; $esi = Scritta '' 6; $pan3.Controls.Add($esi)
    $fatto = Tasto 'OK' 700 80 $verde; $fatto.Margin = '3,16,3,3'; $fatto.Visible = $false; $fatto.DialogResult = 'OK'; $pan3.Controls.Add($fatto)
    $f.Controls.AddRange(@($pan, $pan2, $pan3)); $f.AcceptButton = $bs; $f.CancelButton = $ba
    $st = @{ Pagina = 1; Id = 0; Bloccata = $false; Da = $null; Nuovo = 0; Nata = (Get-Date) }
    $vai = { param($n) $st.Pagina = $n; $pan.Visible = $n -eq 1; $pan2.Visible = $n -eq 2; $pan3.Visible = $n -eq 3; if ($n -eq 2) { $f.ActiveControl = $non }; $f.CenterToScreen() }   # (INVIO del lettore dei codici a barre: cade sulla risposta che non fa niente)
    $chiedi = {
        $a = LeggiAdesso; if ($a) { $st.Ult = $a; $st.Quando = Get-Date } elseif ($st.Ult -and ((Get-Date) - $st.Quando).TotalSeconds -lt 15) { $a = $st.Ult }
        if (-not $a -or -not $a.Id) { if ($st.Salvata) { $f.DialogResult = 'Cancel'; $f.Close(); return }; if ($st.Pagina -eq 2) { & $vai 1 }; $bc.Enabled = $false; $bc.BackColor = [System.Drawing.SystemColors]::Control; if (((Get-Date) - $st.Nata).TotalSeconds -gt 12) { $bc.Text = "CHIUDI E RIAPRI TS RETAIL`n(TS Retail non e aperto, o il registratore e spento)" }; return }
        $bc.Enabled = $true; $bc.BackColor = $rosso; $bc.ForeColor = 'White'; $st.Id = $a.Id; $st.Bloccata = $a.Bloccata
        # aspetta il POS: chi e alla cassa vede se il POS ha gia finito, il PC no
        $st.Pos = $a.Aspetta -and $a.Tipo -in 'POS', 'RETE'; $alt.Visible = [bool]($st.Pos -and -not $a.Risposto)
        if ($proposta -and -not $a.Bloccata -and $st.Pagina -eq 2) { $st.Nuovo = $st.Id; $f.DialogResult = 'Cancel'; $f.Close(); return }   # intanto e ripartito: lo riporto davanti
        $bc.Text = $(if ($st.Pos) { "SBLOCCA TS RETAIL`n" + $(if ($a.Risposto) { '(il POS ha gia risposto)' } else { '(sta aspettando il POS)' }) } else { "CHIUDI E RIAPRI TS RETAIL`n(prima salvo le prove del problema)" })
        $x = $(if ($st.Pos -and $a.Risposto) { $a.Chi + ' e fermo: ' + $a.Aspetta + ' ha risposto, ma il programma non ha letto la risposta e non riparte da solo. Guarda la ricevuta del POS, poi tocca il pulsante rosso: provo a sbloccarlo senza chiuderlo. Se non basta lo chiudo e lo riapro.' }
            elseif ($st.Pos) { $a.Chi + ' aspetta ancora la risposta di ' + $a.Aspetta + '. Guarda il POS: ha gia finito e dato il suo scontrino? Se si provo a sbloccare TS Retail senza chiuderlo. Se non basta lo chiudo e lo riapro.' + $(if ($proposta) { "`n`nNON chiudere il programma dalla finestra di Windows: la vendita andrebbe persa." } else { '' }) }
            elseif ($a.Aspetta) { 'ATTENZIONE: ' + $a.Chi + ' sta aspettando ' + $a.Aspetta + '. Se il cliente sta ancora pagando ASPETTA che finisca: se lo chiudo adesso il pagamento puo andare a buon fine senza scontrino.' }
            elseif ($a.Bloccata) { $a.Chi + ' non risponde da ' + $a.Sec + ' secondi. Salvo le prove, lo chiudo e lo riapro: ci metto circa 20 secondi. La vendita aperta in questo momento si puo perdere.' }
            else { 'Per Windows ' + $a.Chi + ' risponde ancora. Se puoi, chiudilo dalla sua X. Se non ci riesci lo chiudo io e lo riapro: la vendita aperta in questo momento si puo perdere.' })
        if ($dom.Text -ne $x) { $dom.Text = $x; $dom.ForeColor = $(if ($a.Aspetta) { $rosso } else { [System.Drawing.SystemColors]::ControlText }); $si.Text = $(if ($st.Pos -and $a.Risposto) { 'SBLOCCA TS RETAIL' } elseif ($st.Pos) { "SI, IL POS HA FINITO`nSBLOCCA TS RETAIL" } elseif ($a.Aspetta) { 'CHIUDI LO STESSO' } else { 'SI, CHIUDI E RIAPRI' }); $non.Text = $(if ($st.Pos -and $a.Risposto) { 'NO, NON ADESSO' } elseif ($st.Pos) { "NO, IL CLIENTE STA ANCORA PAGANDO`nASPETTO" } elseif ($a.Aspetta) { 'ASPETTO' } else { 'NO, TORNA INDIETRO' }) }
    }
    $bc.Add_Click({ & $chiedi; if ($bc.Enabled) { & $vai 2 } })
    $testo = { $x = @($scelte | Where-Object { $_.Tag } | ForEach-Object { $_.Text }); if ($tb.Text.Trim()) { $x += $tb.Text.Trim() }; ($x -join '; ') -replace '[\r\n]+', ' ' }
    # l ultimo rapporto (il registratore lo ha appena aperto)
    $ultimo = { Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -like 'blocco_*' -and ((Get-Date) - $_.CreationTime).TotalMinutes -lt 60 } | Sort-Object CreationTime | Select-Object -Last 1 }
    # TS Retail e ancora fermo: salvo subito la nota e chiedo se sbloccarlo (o chiuderlo e riaprirlo)
    $bs.Add_Click({
        $u = & $ultimo
        if (-not $st.Salvata -and $u -and (($st.Pos -and $scelte[0].Tag) -or ($st.Bloccata -and -not $scelte[3].Tag -and -not $scelte[4].Tag -and -not $scelte[5].Tag -and (& $testo)))) { $st.Salvata = & $testo; RegScrivi ('NOTA di chi era alla cassa: ' + $st.Salvata); Set-Content -LiteralPath (Join-Path $u.FullName 'nota.txt') -Value ((Ora) + ' ' + $st.Salvata) -Encoding UTF8; & $vai 2 }
        else { $f.DialogResult = 'OK'; $f.Close() }
    })
    $non.Add_Click({ if ($proposta) { $f.DialogResult = 'Cancel'; $f.Close() } else { & $vai 1 } })
    # quello che hanno toccato o scritto va insieme alla richiesta: cosi entra nel rapporto prima che lo finisca
    $chiudi = { param($fin)
        $t = & $testo; if ($fin -and $t -notmatch 'POS ok') { $t = $(if ($t) { $t + '; ' } else { '' }) + 'Il POS ha finito ed e uscito il suo scontrino, TS Retail aspettava ancora' }
        Remove-Item -LiteralPath $fileEsito -Force; Set-Content -LiteralPath $fileChiudi -Value (@([string]$st.Id, [int]$st.Bloccata, [int][bool]$fin, $t) -join '|') -Encoding UTF8; $st.Da = Get-Date
        $esi.Text = $(if ($st.Pos) { 'Salvo le prove e sblocco TS Retail.' } else { 'Salvo le prove, chiudo TS Retail e lo riapro.' }) + ' Aspetta senza toccare niente...'; & $vai 3
    }
    $si.Add_Click({ & $chiudi $st.Pos }); $alt.Add_Click({ & $chiudi $false })
    # ogni secondo: TS Retail e aperto? sta aspettando qualcuno? ho finito?
    $og = New-Object System.Windows.Forms.Timer; $og.Interval = 1000
    $og.Add_Tick({
        if ($st.Pagina -lt 3) { if ([System.Windows.Forms.Form]::ActiveForm -ne $f) { $f.TopMost = $false; $f.TopMost = $true }; & $chiedi; return }   # (la finestra "Non risponde" di Windows puo finirle davanti)
        if ($fatto.Visible) { $f.TopMost = $true; if ($st.Chiudi -and (Get-Date) -gt $st.Chiudi) { $f.DialogResult = 'OK'; $f.Close() }; return }
        $x = @(); if (Test-Path -LiteralPath $fileEsito) { $x = @([string](Get-Content -LiteralPath $fileEsito -TotalCount 1 -Encoding UTF8) -split '\|', 3) }
        if ($x.Count -lt 3) { if (((Get-Date) - $st.Da).TotalSeconds -lt 120) { return }; $x = @('no', '0', 'Non ci sono riuscito: chiudi TS Retail da Task Manager, o riavvia il PC.') }
        $esi.Text = $x[2]; if ($x[0] -ne 'ok') { $esi.Font = $grande; if ($x[0] -ne 'ripartito') { $esi.ForeColor = $rosso } } else { $st.Chiudi = (Get-Date).AddSeconds(6) }
        $st.Nuovo = [int]$x[1]; $fatto.Visible = $true; $f.CenterToScreen(); $f.TopMost = $true   # davanti anche a TS Retail che si sta riaprendo
    }); $og.Start(); & $chiedi
    # la apre il registratore proprio mentre toccano lo schermo: per 2 secondi i pulsanti sono spenti, cosi un tocco dato alla cassa non sceglie per sbaglio
    $tf = New-Object System.Windows.Forms.Timer; $tf.Interval = 2000; $tf.Add_Tick({ $tf.Stop(); foreach ($x in $non, $si, $alt) { $x.Enabled = $true }; $f.ActiveControl = $non })
    if ($proposta) { if (-not $st.Pos) { return }; & $vai 2; foreach ($x in $si, $non, $alt) { $x.Enabled = $false }; $f.Add_Shown({ $tf.Start() }) }
    # se nessuno tocca niente per 5 minuti, salvo quello che c e
    $tm = New-Object System.Windows.Forms.Timer; $tm.Interval = 300000; $tm.Add_Tick({ $f.DialogResult = 'OK'; $f.Close() }); $tm.Start()
    $r = $f.ShowDialog(); $og.Stop(); $mx.ReleaseMutex()   # da adesso il "!" puo aprirne un altra
    Get-Process osk -ErrorAction SilentlyContinue | Stop-Process -Force
    # TS Retail riaperto: lo porto davanti, cosi il lettore dei codici a barre scrive li
    if ($st.Nuovo) { Add-Type -AssemblyName Microsoft.VisualBasic; for ($k = 0; $k -lt 40; $k++) { $p = Get-Process -Id $st.Nuovo; if (-not $p -or $p.MainWindowHandle -ne [IntPtr]::Zero) { break }; Start-Sleep -Milliseconds 500 }; if ($p) { try { [Microsoft.VisualBasic.Interaction]::AppActivate($st.Nuovo) } catch { } } }
    if ($r -ne 'OK' -and -not $st.Da) { return }
    if ($st.Da -and -not (Test-Path -LiteralPath $fileChiudi)) { return }   # la nota l ha gia salvata il registratore
    $t = & $testo; if (-not $t -or $t -eq $st.Salvata) { return }
    RegScrivi ('NOTA di chi era alla cassa: ' + $t)
    Start-Sleep -Seconds 2; $u = & $ultimo
    if ($u) {
        Set-Content -LiteralPath (Join-Path $u.FullName 'nota.txt') -Value ((Ora) + ' ' + $t) -Encoding UTF8
        # se il rapporto e gia finito la aggiungo adesso, se no la mette il registratore quando lo chiude (guardo per 12 secondi: puo finirlo proprio ora)
        $fr = Join-Path $u.FullName 'RAPPORTO.txt'
        for ($k = 0; $k -lt 5; $k++) {
            $r = @(Get-Content -LiteralPath $fr -Encoding UTF8)
            if ($r.Count -gt 2 -and @($r | Where-Object { $_ -like 'Come finisce:*' }).Count) { if ($r[2] -notlike 'Chi era alla cassa dice:*') { @($r[0], $r[1], ('Chi era alla cassa dice: ' + (Ora) + ' ' + $t)) + @($r | Select-Object -Skip 2) | Set-Content -LiteralPath $fr -Encoding UTF8 }; break }
            Start-Sleep -Seconds 3
        }
    } else { ScriviProblema (Get-Date) 'SEGNALATO' 0 'DA VEDERE' $t '' }
}

function PerAssistenza {
    $blocchi = @(Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -like 'blocco_*' -or $_.Name -like 'errore_*' } | Sort-Object Name)
    if ($blocchi.Count -eq 0) { Write-Host '   Nessun problema registrato finora.'; if (-not $env:REG_TEST) { Add-Type -AssemblyName PresentationFramework; [void][System.Windows.MessageBox]::Show('Nessun problema registrato finora.', 'Blocchi cassa') }; return }
    $desk = [Environment]::GetFolderPath('Desktop')
    foreach ($che in 'Blocchi_cassa_*.zip', 'Memoria_cassa_*.zip') { Get-ChildItem -LiteralPath $desk -Filter $che | Remove-Item -Force }
    $z = Join-Path $desk ('Blocchi_cassa_' + $env:COMPUTERNAME + '_' + (Get-Date -Format 'yyyy-MM-dd_HHmm') + '.zip'); $zm = $z -replace 'Blocchi_cassa_', 'Memoria_cassa_'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $tmp = Join-Path $env:TEMP ('blocchi_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    # le copie della memoria sono grandi: in un file a parte, cosi quello con i rapporti si puo mandare per email
    # le foto: prima quelle dei problemi segnalati o chiusi a mano, poi le piu recenti, fino a 15 MB in tutto
    $tm = $tmp + 'm'; $dmp = @(); $spazio = 15MB; $senzaFoto = 0
    foreach ($b in @($blocchi | Sort-Object @{ Expression = { Test-Path -LiteralPath (Join-Path $_.FullName 'importante.txt') }; Descending = $true }, @{ Expression = 'Name'; Descending = $true })) {
        $c = Join-Path $tmp $b.Name; New-Item -ItemType Directory -Force -Path $c | Out-Null
        $manca = 0
        foreach ($f in @(Get-ChildItem -LiteralPath $b.FullName -File)) {
            if ($f.Extension -eq '.dmp') { $dmp += $f; New-Item -ItemType Directory -Force -Path (Join-Path $tm $b.Name) | Out-Null; Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $tm $b.Name) }
            elseif ($f.Extension -eq '.jpg' -and $f.Length -gt $spazio) { $manca = 1 }
            else { if ($f.Extension -eq '.jpg') { $spazio -= $f.Length }; Copy-Item -LiteralPath $f.FullName -Destination $c }
        }
        $senzaFoto += $manca
    }
    Copy-Item -LiteralPath $log -Destination $tmp -Force
    $fp = FileProblemi; if (Test-Path -LiteralPath $fp) { Copy-Item -LiteralPath $fp -Destination $tmp -Force }
    # prima pagina: quanti problemi e la causa, negli ultimi 30 giorni
    $pr = @(LeggiProblemi (Get-Date).AddDays(-30))
    $ver = ''; foreach ($b in @($blocchi | Where-Object { $_.Name -like 'blocco_*' } | Select-Object -Last 5)) { $x = @(Get-Content -LiteralPath (Join-Path $b.FullName 'RAPPORTO.txt') -Encoding UTF8 | Where-Object { $_ -like 'Programma:*' }) | Select-Object -First 1; if ($x) { $ver = $x } }
    $perChi = @('', 'PER L ASSISTENZA TEAMSYSTEM', 'Questo PC registra da solo i problemi di TS Retail, con l ora esatta. Ogni cartella e un problema:',
        '  RAPPORTO.txt       prima riga la causa probabile, poi tutto in ordine di tempo: cosa e stato toccato, cosa e stato mandato e ricevuto da POS,',
        '                     stampante fiscale, Paypod e database (ora, numero di byte), stato del programma e del PC',
        '  schermo.jpg        lo schermo in quel momento',
        '  tocchi_prima.jpg   lo schermo a ogni tocco prima del problema (cerchio rosso = dove hanno toccato)',
        '  dove_era_fermo.txt le funzioni .NET di TS Retail aperte durante il blocco, thread per thread',
        '  log_programma.txt  le ultime righe dei registri di TS Retail in quel momento',
        $(if ($senzaFoto) { '  Per tenere piccolo questo file mancano le foto di ' + $senzaFoto + ' problemi piu vecchi: sono sul PC.' } else { '' }),
        $(if ($dmp.Count) { '  La copia della memoria di TS Retail durante il blocco (per chi lo programma) e in un file a parte: chiedetela, e grande.' } else { '' }), $ver) | Where-Object { $_ -ne $null }
    @('PROBLEMI DELLA CASSA - ' + (NomeNegozio) + ' - ' + $env:COMPUTERNAME + ' - ultimi 30 giorni, al ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')) + $perChi + @('') + @(RiassuntoProblemi $pr) + @(RigheAttese (Get-Date).AddDays(-30)) + @('', 'Elenco:') + @($pr | Sort-Object Quando -Descending | ForEach-Object { '  ' + (RigaProblema $_) + $(if ($_.Cartella) { '   (cartella ' + $_.Cartella + ')' } else { '' }) }) | Set-Content -LiteralPath (Join-Path $tmp '0_LEGGIMI.txt') -Encoding UTF8
    [IO.Compression.ZipFile]::CreateFromDirectory($tmp, $z, [IO.Compression.CompressionLevel]::Optimal, $false)
    Remove-Item -LiteralPath $tmp -Recurse -Force
    if ($dmp.Count) { [IO.Compression.ZipFile]::CreateFromDirectory($tm, $zm, [IO.Compression.CompressionLevel]::Optimal, $false); Remove-Item -LiteralPath $tm -Recurse -Force }
    RegScrivi ('Preparato il file per l assistenza: ' + $z + ' (' + $blocchi.Count + ' rapporti)')
    if (-not $env:REG_TEST) { & explorer.exe ('/select,"' + $z + '"') }
    Write-Host ('   File per l assistenza sul desktop: ' + (Split-Path $z -Leaf) + ' (' + [math]::Round((Get-Item -LiteralPath $z).Length / 1MB, 1) + ' MB)')
    if ($dmp.Count) { Write-Host ('   Se TeamSystem chiede la copia della memoria: ' + (Split-Path $zm -Leaf) + ' (' + [math]::Round((Get-Item -LiteralPath $zm).Length / 1MB) + ' MB, troppo grande per una email)') }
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
        if ($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch 'Microsoft') { Remove-Item -LiteralPath $p -Force; RegScrivi 'ProcDump scaricato ma non firmato da Microsoft: eliminato'; return $null }
        return $p
    } catch { RegScrivi ('ProcDump non scaricato (Internet?): ' + $_.Exception.Message); return $null }
}

# registro del firewall: pacchetti in entrata bloccati (lo accende il registratore, lo spegne "Togli")
function FileFirewall {
    if ($env:REG_FWLOG) { return $env:REG_FWLOG }
    $f = [string](Get-NetFirewallProfile -Name Private).LogFileName
    if (-not $f) { $f = '%systemroot%\system32\LogFiles\Firewall\pfirewall.log' }
    [Environment]::ExpandEnvironmentVariables($f)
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
# un apparecchio della cassa ha provato a collegarsi a questo PC (TCP) durante il problema e il firewall lo ha scartato
function FirewallAdesso($b) {
    $fl = FileFirewall
    if (-not $fl -or -not (Test-Path -LiteralPath $fl)) { return }
    $b.Fw = @(Bloccati $fl $b.Inizio.AddMinutes(-3) (Get-Date))
    $ora = @(Bloccati $fl $b.Inizio.AddSeconds($(if ($b.Tipo -in 'nr', 'ferma') { -15 } else { -90 })) (Get-Date) | Where-Object { $_ -match '\(TCP\)' }); $b.FwDisp = ''
    foreach ($k in @([RegNet]::Nomi.Keys)) { $z = @($ora | Where-Object { $_ -like ($k + ' ->*') }) | Select-Object -First 1; if ($z) { $b.FwDisp = '"' + [RegNet]::Nomi[$k] + '" (' + $z + ')'; break } }
}

# foto dello schermo; $tocco = ultimo tocco prima del problema, con un cerchio rosso
function Schermo($file, $tocco) {
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        $r = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $bmp = New-Object System.Drawing.Bitmap $r.Width, $r.Height
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($r.Left, $r.Top, 0, 0, $bmp.Size)
        if ($tocco) {
            $x = $tocco.X - $r.Left; $y = $tocco.Y - $r.Top; $g.SmoothingMode = 'AntiAlias'
            $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::Red, 5); $g.DrawEllipse($pen, ($x - 30), ($y - 30), 60, 60)
            $fn = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold); $te = 'ultimo tocco ' + $tocco.T.ToString('HH:mm:ss'); $m = $g.MeasureString($te, $fn)
            $tx = [math]::Max(0, [math]::Min($x - $m.Width / 2, $r.Width - $m.Width)); $ty = $(if ($y + 34 + $m.Height -lt $r.Height) { $y + 34 } else { $y - 36 - $m.Height })
            $g.FillRectangle([System.Drawing.Brushes]::Red, $tx, $ty, $m.Width, $m.Height); $g.DrawString($te, $fn, [System.Drawing.Brushes]::White, $tx, $ty)
        }
        $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Jpeg)
        $g.Dispose(); $bmp.Dispose(); return $true
    } catch { return $false }
}

# --- cosa fa chi e alla cassa: clic (con il nome del pulsante), tasti speciali, finestre che si aprono ---
# I tasti normali NON vengono registrati uno per uno: solo quanti caratteri (niente testi o codici scritti)
$attivita = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
function AvviaOcchio {
    # clic e tasti presi da Windows prima che arrivino al programma: funziona anche quando il programma e bloccato
    Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System; using System.Collections.Concurrent; using System.Collections.Generic; using System.Net; using System.Net.NetworkInformation; using System.Net.Sockets; using System.Reflection; using System.Runtime.InteropServices; using System.Text; using System.Threading;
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
  [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);
  // Ctrl+Alt+B alla cassa = "segnala adesso"
  public static volatile bool Segnala = false;
  public static volatile bool DaPulsante = false;
  // ultimi clic/tasti con il programma che era in primo piano
  static long[] inT = new long[128]; static uint[] inP = new uint[128]; static int inN = 0;
  static void Ingresso() { uint p = Pid(GetForegroundWindow()); lock (inT) { inT[inN % 128] = DateTime.Now.Ticks; inP[inN % 128] = p; inN++; } }
  // tocchi e tasti tra due momenti: quante volte (una lettura del codice a barre = una volta), ora del primo e dell ultimo
  public static long[] Tocchi(uint pid, long daTicks) { return Tocchi(pid, daTicks, long.MaxValue); }
  public static long[] Tocchi(uint pid, long daTicks, long aTicks) {
    long n = 0, primo = 0, ult = 0, volta = 0;   // stessa volta: a meno di 0,4 secondi dal precedente e di 1,5 dal primo della volta
    lock (inT) { for (int k = Math.Max(0, inN - 128); k < inN; k++) { int i = k % 128; if (inP[i] != pid || inT[i] < daTicks || inT[i] > aTicks) continue; if (n == 0) primo = inT[i]; if (n == 0 || inT[i] - ult > 4000000 || inT[i] - volta > 15000000) { n++; volta = inT[i]; } ult = inT[i]; } }
    return new long[] { n, primo, ult };
  }
  // Mentre la finestra davanti e bloccata i tocchi non passano dal gancio: Windows li da alla finestra, che non li legge. Guardo 4 volte al secondo se qualcuno ha usato schermo, mouse o tastiera: ne so solo l ora
  [StructLayout(LayoutKind.Sequential)] struct LII { public uint dim, quando; }
  [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LII l);
  static uint ultUso = 0; static int ultMossa = 0; static long ultSegno = 0; static List<long> usi = new List<long>();
  static void Usato() {
    var l = new LII(); l.dim = 8; if (!GetLastInputInfo(ref l) || l.quando == ultUso) return;
    bool primo = ultUso == 0; ultUso = l.quando; if (primo || Math.Abs(unchecked((int)l.quando - ultMossa)) <= 80) return;   // (il mouse che si muove e basta non conta)
    long q = DateTime.Now.Ticks; lock (usi) { if (q - ultSegno > 4000000) usi.Add(q); ultSegno = q; if (usi.Count > 300) usi.RemoveRange(0, 100); }
  }
  // i tocchi che nessuna finestra ha ricevuto: quelli senza un clic o un tasto visto dal gancio poco prima o subito dopo
  public static long[] Persi(long da, long a) {
    var r = new List<long>(); lock (usi) foreach (long q in usi) if (q >= da && q <= a) r.Add(q);
    lock (inT) r.RemoveAll(q => { for (int k = Math.Max(0, inN - 128); k < inN; k++) { long x = inT[k % 128]; if (x >= q - 25000000 && x <= q + 7000000) return true; } return false; });
    return r.ToArray();
  }
  // le finestre del programma divise in 80 x 60 quadretti: per ognuno un numero che cambia se cambia anche un solo punto
  static int[] punti = new int[0];
  public static int[] Impronta(uint pid) {
    try {
      RegFin.RECT r; if (!RegFin.Zona(pid, GetForegroundWindow(), out r)) return null;
      int w = r.R - r.L, ht = r.B - r.T;
      using (var b = new System.Drawing.Bitmap(w, ht, System.Drawing.Imaging.PixelFormat.Format32bppRgb)) {
        using (var g = System.Drawing.Graphics.FromImage(b)) g.CopyFromScreen(r.L, r.T, 0, 0, b.Size);
        var d = b.LockBits(new System.Drawing.Rectangle(0, 0, w, ht), System.Drawing.Imaging.ImageLockMode.ReadOnly, System.Drawing.Imaging.PixelFormat.Format32bppRgb);
        if (punti.Length < w * ht) punti = new int[w * ht];
        Marshal.Copy(d.Scan0, punti, 0, w * ht); b.UnlockBits(d);
        return Quadretti(punti, w, ht);
      }
    } catch { return null; }
  }
  public static int[] Quadretti(int[] p, int w, int ht) {
    var a = new int[4800]; var col = new int[w]; for (int x = 0; x < w; x++) col[x] = x * 80 / w;
    int i = 0; unchecked { for (int y = 0; y < ht; y++) { int o = y * 60 / ht * 80; for (int x = 0; x < w; x++, i++) { int c = o + col[x]; a[c] = a[c] * 31 + (p[i] & 0xFFFFFF); } } }
    return a;
  }
  public static bool Pronto = false;
  static HookProc mp, kp; static WinEvProc wp;
  static IntPtr hm, hk;
  public static void Avvia() { var t = new Thread(Giro); t.IsBackground = true; t.Priority = ThreadPriority.Highest; t.Start(); }
  static void Giro() {
    mp = Mouse; kp = Tasti; wp = Finestra;
    Aggancia();
    SetWinEventHook(3, 3, IntPtr.Zero, wp, 0, 0, 0);
    Pronto = hm != IntPtr.Zero;
    // Windows toglie un aggancio se una volta risponde tardi: lo rimetto ogni 30 secondi
    IntPtr t1 = new IntPtr((long)SetTimer(IntPtr.Zero, UIntPtr.Zero, 30000, IntPtr.Zero).ToUInt64()); SetTimer(IntPtr.Zero, UIntPtr.Zero, 250, IntPtr.Zero);
    MSG m; while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) { if (m.m == 0x113 && m.h == IntPtr.Zero) { if (m.w == t1) Aggancia(); else Usato(); continue; } TranslateMessage(ref m); DispatchMessage(ref m); }
  }
  static void Aggancia() {
    if (hm != IntPtr.Zero) UnhookWindowsHookEx(hm);
    if (hk != IntPtr.Zero) UnhookWindowsHookEx(hk);
    IntPtr mod = GetModuleHandle("user32.dll");
    hm = SetWindowsHookEx(14, mp, mod, 0);
    hk = SetWindowsHookEx(13, kp, mod, 0);
  }
  // 1 = clic sinistro, 2 = clic destro, 3 = tasto, 4 = finestra in primo piano, 5 = segnalazione, 6 = tocco sullo schermo
  static IntPtr Mouse(int n, IntPtr w, IntPtr l) {
    if (n >= 0) { int k = w.ToInt32(); if (k == 0x201 || k == 0x204) { var d = (MSLL)Marshal.PtrToStructure(l, typeof(MSLL)); bool tocco = ((d.extra.ToInt64() & 0xFFFFFF00L) == 0xFF515700L); long q = DateTime.Now.Ticks; if (!RegNome.Segreto(q)) { RegNome.Chiedi(q, d.pt); RegFilm.Chiedi(q, d.pt); } Coda.Enqueue(new long[] { q, k == 0x201 ? (tocco ? 6 : 1) : 2, d.pt.X, d.pt.Y }); Ingresso(); }
      else if (k == 0x200) { var d = (MSLL)Marshal.PtrToStructure(l, typeof(MSLL)); if ((d.extra.ToInt64() & 0xFFFFFF00L) != 0xFF515700L) ultMossa = Environment.TickCount; } }
    return CallNextHookEx(hm, n, w, l);
  }
  static IntPtr Tasti(int n, IntPtr w, IntPtr l) {
    if (n >= 0) { int k = w.ToInt32(); if (k == 0x100 || k == 0x104) { var d = (KBLL)Marshal.PtrToStructure(l, typeof(KBLL));
      if (d.vk == 0x42 && (GetAsyncKeyState(0x11) & 0x8000) != 0 && (GetAsyncKeyState(0x12) & 0x8000) != 0) { Segnala = true; Coda.Enqueue(new long[] { DateTime.Now.Ticks, 5, 0, 0 }); }
      else { Coda.Enqueue(new long[] { DateTime.Now.Ticks, 3, d.vk, 0 }); Ingresso(); } } }
    return CallNextHookEx(hk, n, w, l);
  }
  static void Finestra(IntPtr hook, uint ev, IntPtr hwnd, int obj, int child, uint thread, uint time) { Coda.Enqueue(new long[] { DateTime.Now.Ticks, 4, hwnd.ToInt64(), 0 }); }
}
// La finestra cambia quando la toccano? Serve per i blocchi che Windows non vede: toccano, ma sullo schermo non succede niente
public class RegVista {
  int[] rif, prec, v1 = new int[4800], v2 = new int[4800], v3 = new int[4800]; byte[] rumore = new byte[4800], nuovi = new byte[4800], fila = new byte[4800], fermo = new byte[4800];
  List<int> orologi = new List<int>(); int calma = 0;
  public DateTime Dal = DateTime.Now;   // ultima volta che e cambiato qualcosa
  public DateTime Forse = DateTime.MinValue;   // ultimo cambiamento dubbio: piccolo, appena scattato il minuto. Puo essere l orologio, o quello che hanno toccato
  public DateTime Pulito = DateTime.Now;
  public int Visti = 0;                 // cambiamenti visti mentre toccavano: finche non ne vedo qualcuno la foto potrebbe non funzionare su questo PC
  public string Cosa = "";              // quanti quadretti e dove (solo per i test)
  // Conta anche un solo quadretto, ma deve restare diverso per due foto di fila: se no il cerchio che Windows disegna sotto il dito sembrerebbe un cambiamento.
  // L orologio e il cursore cambiano anche quando nessuno tocca: li imparo e non li conto
  public bool Guarda(int[] ora, bool nessunoTocca) {
    if (ora == null) { Dal = DateTime.Now; return false; }   // niente foto: non posso dire che e ferma
    if (rif == null) { rif = (int[])ora.Clone(); prec = ora; Dal = DateTime.Now; return true; }
    int veri = 0, tutti = 0, adesso = 0, primo = -1; calma = nessunoTocca ? calma + 1 : 0;
    for (int i = 0; i < ora.Length; i++) {
      bool mosso = ora[i] != prec[i]; fila[i] = (byte)(nessunoTocca && mosso ? Math.Min(200, fila[i] + 1) : 0); fermo[i] = (byte)(mosso ? 0 : Math.Min(200, fermo[i] + 1));
      if (ora[i] == rif[i]) continue; bool noto = rumore[i] >= 2; if (!noto) adesso++; if (prec[i] != rif[i]) { tutti++; if (!noto) { veri++; if (primo < 0) primo = i; } } }
    // appena scatta il minuto un cambiamento piccolo e l orologio (i suoi minuti cambiano troppo di rado per impararli subito)
    bool minuto = veri <= 8 && DateTime.Now.Second <= 5;
    if (tutti > 0) for (int i = 0; i < ora.Length; i++) if (ora[i] != rif[i] && prec[i] != rif[i]) { if (nessunoTocca && veri <= 8) Impara(i, ora[i]); rif[i] = ora[i]; }
    prec = ora; if (calma >= 5 && (DateTime.Now - Pulito).TotalMinutes >= 10) Dimentica();
    bool cambia = (veri > 0 && !minuto) || adesso >= 150; if (veri > 0 && !cambia) Forse = DateTime.Now;
    if (cambia) { Dal = DateTime.Now; if (!nessunoTocca && Visti < 1000) Visti++; Cosa = veri + " quadretti, da colonna " + primo % 80 + " riga " + primo / 80 + ", adesso " + adesso; } return cambia;
  }
  // un quadretto che da solo cambia a ogni foto, per 15 secondi, e prende sempre valori nuovi sono i secondi di un orologio (il cursore ne ha solo due, i soldi nel Paypod non arrivano cosi regolari)
  void Impara(int i, int v) {
    if (rumore[i] < 200) rumore[i]++;
    if (v != v1[i] && v != v2[i] && v != v3[i]) { v3[i] = v2[i]; v2[i] = v1[i]; v1[i] = v; if (nuovi[i] < 200) nuovi[i]++; }
    if (nuovi[i] >= 4 && fila[i] >= 7 && !orologi.Contains(i)) { orologi.Add(i); Vicini(i); }
  }
  // vicino ai secondi, a sinistra, ci sono minuti e ore
  void Vicini(int i) { for (int r = Math.Max(0, i / 80 - 1); r <= Math.Min(59, i / 80 + 1); r++) for (int c = Math.Max(0, i % 80 - 8); c <= Math.Min(79, i % 80 + 2); c++) rumore[r * 80 + c] = 200; }
  // ogni 10 minuti, mentre nessuno tocca, ricomincio da capo: resta solo l orologio che va ancora (un numero che e cambiato da solo per un po, no). Un pezzo di cifra puo restare uguale per una foto o due: e fermo dopo 4
  void Dimentica() { Pulito = DateTime.Now; Array.Clear(rumore, 0, 4800); Array.Clear(nuovi, 0, 4800); orologi.RemoveAll(i => fermo[i] >= 4); foreach (int i in orologi) Vicini(i); }
  public void Riparti() { Dal = DateTime.Now; }
}
// pulsante rosso "!" sopra la cassa (schermi touch, senza tastiera): non prende il posto della cassa, si sposta trascinandolo
public class PulsanteBlocco : System.Windows.Forms.Form {
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
  string file; bool giu, trascinato; System.Drawing.Point da, start;
  System.Windows.Forms.Timer sopra = new System.Windows.Forms.Timer(), colore = new System.Windows.Forms.Timer();
  System.Drawing.Color rosso = System.Drawing.Color.FromArgb(200, 30, 30);
  public static void Avvia(string file) {
    var t = new Thread(() => { try { System.Windows.Forms.Application.Run(new PulsanteBlocco(file)); } catch { } });
    t.IsBackground = true; t.SetApartmentState(ApartmentState.STA); t.Start();
  }
  public PulsanteBlocco(string f) {
    file = f;
    FormBorderStyle = System.Windows.Forms.FormBorderStyle.None; ShowInTaskbar = false; TopMost = true;
    StartPosition = System.Windows.Forms.FormStartPosition.Manual; BackColor = rosso; Opacity = 0.85;
    Text = "Segnala blocco cassa"; AccessibleName = Text;
    float k = 1f; try { using (var g = CreateGraphics()) k = g.DpiX / 96f; } catch { }
    Size = new System.Drawing.Size((int)(46 * k), (int)(96 * k));
    var wa = System.Windows.Forms.Screen.PrimaryScreen.WorkingArea;
    Location = new System.Drawing.Point(wa.Left, wa.Top + wa.Height / 2 - Height / 2);
    try { var v = System.IO.File.ReadAllText(f).Split(','); var p = new System.Drawing.Point(int.Parse(v[0]), int.Parse(v[1])); if (System.Windows.Forms.SystemInformation.VirtualScreen.Contains(p)) Location = p; } catch { }
    var l = new System.Windows.Forms.Label();
    l.Text = "!"; l.Dock = System.Windows.Forms.DockStyle.Fill; l.ForeColor = System.Drawing.Color.White;
    l.Font = new System.Drawing.Font("Segoe UI", 26, System.Drawing.FontStyle.Bold); l.TextAlign = System.Drawing.ContentAlignment.MiddleCenter;
    l.AccessibleName = "Segnala blocco cassa"; l.AccessibleRole = System.Windows.Forms.AccessibleRole.PushButton;
    Controls.Add(l);
    l.MouseDown += (s, e) => { giu = true; trascinato = false; da = System.Windows.Forms.Cursor.Position; start = Location; };
    l.MouseMove += (s, e) => { if (!giu) return; var c = System.Windows.Forms.Cursor.Position; int dx = c.X - da.X, dy = c.Y - da.Y; if (Math.Abs(dx) + Math.Abs(dy) > 15) trascinato = true; if (trascinato) Location = new System.Drawing.Point(start.X + dx, start.Y + dy); };
    l.MouseUp += (s, e) => {
      giu = false;
      if (trascinato) { try { System.IO.File.WriteAllText(file, Location.X + "," + Location.Y); } catch { } return; }
      RegW.DaPulsante = true; RegW.Segnala = true; RegW.Coda.Enqueue(new long[] { DateTime.Now.Ticks, 5, 1, 0 });
      BackColor = System.Drawing.Color.Orange; colore.Start();
    };
    colore.Interval = 3000; colore.Tick += (s, e) => { BackColor = rosso; colore.Stop(); };
    // resta sopra anche se la cassa e a schermo intero
    sopra.Interval = 3000; sopra.Tick += (s, e) => SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x0013); sopra.Start();
  }
  protected override bool ShowWithoutActivation { get { return true; } }
  protected override System.Windows.Forms.CreateParams CreateParams { get { var cp = base.CreateParams; cp.ExStyle |= 0x08000000 | 0x80 | 0x8; return cp; } }
}
// Nome del pulsante toccato. Lo chiedo a Windows nello stesso istante del tocco: un attimo dopo il programma puo essere gia bloccato e non rispondere piu
public static class RegNome {
  [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(RegW.PT p);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int InternalGetWindowText(IntPtr h, StringBuilder s, int n);   // non chiede niente al programma: funziona anche se e bloccato
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  public static ConcurrentDictionary<long, string> Nomi = new ConcurrentDictionary<long, string>();
  static BlockingCollection<long[]> coda = new BlockingCollection<long[]>(30);
  static MethodInfo daPunto; static ConstructorInfo punto; static PropertyInfo attuale, nome, tipo; static bool pronto = false;
  public static void Avvia() {
    var t = new Thread(() => {
      try {
        const string v = ", Version=4.0.0.0, Culture=neutral, PublicKeyToken=31bf3856ad364e35";
        Type ae = Assembly.Load("UIAutomationClient" + v).GetType("System.Windows.Automation.AutomationElement"), pt = Assembly.Load("WindowsBase" + v).GetType("System.Windows.Point");
        punto = pt.GetConstructor(new Type[] { typeof(double), typeof(double) }); daPunto = ae.GetMethod("FromPoint", new Type[] { pt }); attuale = ae.GetProperty("Current");
        nome = attuale.PropertyType.GetProperty("Name"); tipo = attuale.PropertyType.GetProperty("LocalizedControlType");
        try { Leggi(5, 5); } catch { }   // la prima volta e lenta: la faccio adesso
        pronto = true;
      } catch { return; }
      for (int i = 0; i < 3; i++) { var l = new Thread(Lavora); l.IsBackground = true; l.Start(); }
    }); t.IsBackground = true; t.Start();
  }
  static string Leggi(double x, double y) {
    object c = attuale.GetValue(daPunto.Invoke(null, new object[] { punto.Invoke(new object[] { x, y }) }), null);
    string n = ((string)nome.GetValue(c, null) ?? "").Replace("\r", " ").Replace("\n", " ").Trim(), t = (string)tipo.GetValue(c, null) ?? ""; if (n.Length > 80) n = n.Substring(0, 80) + "...";
    return n.Length > 0 ? t + " \"" + n + "\"" : "";
  }
  static void Lavora() { foreach (var x in coda.GetConsumingEnumerable()) { try { string s = Leggi(x[1], x[2]); if (s.Length > 0) Nomi[x[0]] = s; } catch { } } }
  [StructLayout(LayoutKind.Sequential)] struct GTI { public int Dim; public uint F; public IntPtr Attiva, Fuoco, Cattura, Menu, Sposta, Cursore; public int L, T, R, B; }
  [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint t, ref GTI g);
  [DllImport("user32.dll", EntryPoint = "GetWindowLongW")] static extern int GetWindowLong(IntPtr h, int i);
  // stanno scrivendo in una casella password (codice dell operatore)? Allora non salvo ne il nome del tasto ne la foto
  public static bool Segreto(long quando) {
    try {
      var g = new GTI(); g.Dim = Marshal.SizeOf(typeof(GTI)); if (!GetGUIThreadInfo(0, ref g) || g.Fuoco == IntPtr.Zero || (GetWindowLong(g.Fuoco, -16) & 0x20) == 0) return false;
      var c = new StringBuilder(100); GetClassName(g.Fuoco, c, 100); if (!c.ToString().ToLower().Contains("edit")) return false;
      Nomi[quando] = "(stava scrivendo una password: non registro quale tasto)"; return true;
    } catch { return false; }
  }
  // chiamato dal tocco: deve essere velocissimo
  public static void Chiedi(long quando, RegW.PT p) {
    try {
      if (Nomi.Count > 800) Nomi.Clear();
      IntPtr h = WindowFromPoint(p); var c = new StringBuilder(100); GetClassName(h, c, 100);
      if (c.ToString().ToLower().Contains("button")) { var b = new StringBuilder(100); InternalGetWindowText(h, b, 100); string s = b.ToString().Replace("&", "").Trim(); if (s.Length > 0) Nomi[quando] = "pulsante \"" + s + "\""; }
      if (pronto) coda.TryAdd(new long[] { quando, p.X, p.Y });
    } catch { }
  }
}
// Finestre del programma di cassa: quali sono aperte, testo dei messaggi, se la finestra risponde
public static class RegFin {
  delegate bool Enu(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(Enu p, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, Enu p, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsHungAppWindow(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint c);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", EntryPoint = "GetWindowLongW")] static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "SendMessageTimeoutW")] static extern IntPtr ChiediTesto(IntPtr h, uint m, IntPtr w, StringBuilder l, uint f, uint ms, out IntPtr r);
  [DllImport("user32.dll", EntryPoint = "SendMessageTimeoutW")] static extern IntPtr Manda(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint ms, out IntPtr r);
  [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  public class Fin { public IntPtr H; public uint Pid, Thread; public string Titolo, Classe; public int X, Y, L, A; public bool Abilitata, Figlia; }
  public static bool InChiusura() { return GetSystemMetrics(0x2000) != 0; }   // Windows si sta spegnendo
  public static bool Touch() { int d = GetSystemMetrics(94); return (d & 0x80) != 0 && (d & 0x03) != 0; }
  public static bool NonRisponde(IntPtr h) { return IsHungAppWindow(h); }
  public static bool Risponde(IntPtr h, uint ms) { IntPtr r; return Manda(h, 0, IntPtr.Zero, IntPtr.Zero, 2, ms, out r) != IntPtr.Zero; }
  static string Cl(IntPtr h) { var b = new StringBuilder(200); GetClassName(h, b, 200); return b.ToString(); }
  static string Ti(IntPtr h) { var b = new StringBuilder(300); GetWindowText(h, b, 300); return b.ToString(); }
  static Fin Leggi(IntPtr h, uint pid) { RECT r; uint p; GetWindowRect(h, out r); return new Fin { H = h, Pid = pid, Thread = GetWindowThreadProcessId(h, out p), Titolo = Ti(h), Classe = Cl(h), X = r.L, Y = r.T, L = r.R - r.L, A = r.B - r.T, Abilitata = IsWindowEnabled(h), Figlia = GetWindow(h, 4) != IntPtr.Zero }; }
  // tutte le finestre visibili dei programmi indicati (un solo giro)
  public static Fin[] Elenco(HashSet<uint> pids) {
    var l = new List<Fin>();
    EnumWindows((h, x) => { uint p; GetWindowThreadProcessId(h, out p); if (pids.Contains(p) && IsWindowVisible(h)) { var f = Leggi(h, p); if (f.L > 0 && f.A > 0) l.Add(f); } return true; }, IntPtr.Zero);
    return l.ToArray();
  }
  public static Fin Una(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return Leggi(h, p); }
  // finestra principale di ogni programma: la piu grande senza proprietario. In certi programmi (Delphi, VB) quella senza proprietario e di 0 x 0 punti e possiede la finestra vera:
  // allora la piu grande tra le altre
  public static Dictionary<uint, IntPtr> Principali() {
    var d = new Dictionary<uint, IntPtr>(); var q = new Dictionary<uint, long>();
    EnumWindows((h, x) => {
      if (!IsWindowVisible(h)) return true;
      uint p; GetWindowThreadProcessId(h, out p); RECT r; GetWindowRect(h, out r); long l = r.R - r.L, a = r.B - r.T, v = GetWindow(h, 4) == IntPtr.Zero ? 1 : 0, c;
      if (l >= 100 && a >= 100) v = l * a + v * 1000000000; else if (v == 0) return true;
      if (!q.TryGetValue(p, out c) || v > c) { q[p] = v; d[p] = h; }
      return true; }, IntPtr.Zero);
    return d;
  }
  // le finestre da controllare per ogni programma: la piu grande di ogni thread (ogni thread puo bloccarsi per conto suo: es. la finestra di vendita e il display del cliente)
  public static Dictionary<uint, List<IntPtr>> PerThread(HashSet<uint> pids) {
    var d = new Dictionary<uint, List<IntPtr>>(); var q = new Dictionary<uint, long>(); var w = new Dictionary<uint, IntPtr>(); var di = new Dictionary<uint, uint>();
    EnumWindows((h, x) => {
      uint p, t = GetWindowThreadProcessId(h, out p); if (!pids.Contains(p) || !IsWindowVisible(h)) return true;
      RECT r; GetWindowRect(h, out r); long l = r.R - r.L, a = r.B - r.T, c; if (l < 100 || a < 100) return true;
      if (!q.TryGetValue(t, out c) || l * a > c) { q[t] = l * a; w[t] = h; di[t] = p; }
      return true; }, IntPtr.Zero);
    foreach (var e in w) { uint p = di[e.Key]; if (!d.ContainsKey(p)) d[p] = new List<IntPtr>(); d[p].Add(e.Value); }
    return d;
  }
  [StructLayout(LayoutKind.Sequential)] struct MONITOR { public int Dim; public RECT Tutto, Lavoro; public uint F; }
  [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
  [DllImport("user32.dll", EntryPoint = "GetMonitorInfoW")] static extern bool GetMonitorInfo(IntPtr m, ref MONITOR i);
  // il pezzo di schermo occupato da tutte le finestre del programma (vendita, tastierini, messaggi), sullo schermo dove stanno lavorando
  public static bool Zona(uint pid, IntPtr davanti, out RECT z) {
    int L = int.MaxValue, T = int.MaxValue, R = int.MinValue, B = int.MinValue; var m = new MONITOR(); m.Dim = Marshal.SizeOf(typeof(MONITOR)); z = m.Tutto;
    if (!GetMonitorInfo(MonitorFromWindow(davanti, 2), ref m)) return false; var s = m.Tutto;
    EnumWindows((h, x) => {
      uint p; GetWindowThreadProcessId(h, out p); if (p != pid || !IsWindowVisible(h)) return true;
      RECT r; GetWindowRect(h, out r); if (r.R - r.L < 20 || r.B - r.T < 20 || r.R <= s.L || r.L >= s.R || r.B <= s.T || r.T >= s.B) return true;
      L = Math.Min(L, Math.Max(r.L, s.L)); T = Math.Min(T, Math.Max(r.T, s.T)); R = Math.Max(R, Math.Min(r.R, s.R)); B = Math.Max(B, Math.Min(r.B, s.B));
      return true; }, IntPtr.Zero);
    if (R - L < 100 || B - T < 100) return false; z.L = L; z.T = T; z.R = R; z.B = B; return true;
  }
  // testo di un messaggio: scritte della finestra (mai le caselle password), poi i pulsanti tra [ ]
  public static string[] Testi(IntPtr h, int maxMs) {
    var testi = new List<string>(); var puls = new List<string>(); DateTime fine = DateTime.Now.AddMilliseconds(maxMs);
    EnumChildWindows(h, (c, x) => {
      if (DateTime.Now > fine || testi.Count > 60) return false;
      if (!IsWindowVisible(c)) return true;
      string cl = Cl(c).ToLower(); bool ed = cl.Contains("edit") || cl.Contains("memo");
      if (cl.Contains("edit") && (GetWindowLong(c, -16) & 0x20) != 0) return true;
      var b = new StringBuilder(4000); IntPtr r; ChiediTesto(c, 13, new IntPtr(4000), b, 2, 200, out r);
      string t = b.ToString().Replace("\r", " ").Replace("\n", " ").Trim(); if (t.Length == 0) return true;
      if (cl.Contains("button") && !cl.Contains("groupbox")) { if (puls.Count < 8 && t.Length < 40) puls.Add("[" + t.Replace("&", "") + "]"); }
      else if (!testi.Contains(t)) testi.Add(ed && t.Length > 1500 ? t.Substring(0, 1500) : t);
      return true;
    }, IntPtr.Zero);
    string s = string.Join(" | ", testi.ToArray()); if (s.Length > 2500) s = s.Substring(0, 2500);
    return new string[] { s, string.Join(" ", puls.ToArray()) };
  }
}
// Come sta il PC, ogni 2 secondi (ultimi 12 minuti, solo in memoria): processore, memoria libera, disco occupato
public static class RegPc {
  [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long fermo, out long sistema, out long utente);
  [StructLayout(LayoutKind.Sequential)] class Mem { public uint Dim = 64, Uso; public ulong Tot, Lib, PagTot, PagLib, VirTot, VirLib, Est; }
  [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx([In, Out] Mem m);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateFileW(string n, uint acc, uint cond, IntPtr s, uint c, uint f, IntPtr m);
  [DllImport("kernel32.dll")] static extern bool DeviceIoControl(IntPtr h, uint c, IntPtr i, int ni, byte[] o, int no, out int letti, IntPtr ov);
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint acc, bool er, uint pid);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("kernel32.dll")] static extern bool GetProcessTimes(IntPtr h, out long nato, out long fine, out long sistema, out long utente);
  [DllImport("kernel32.dll")] static extern bool SetProcessWorkingSetSize(IntPtr h, IntPtr min, IntPtr max);
  [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
  public class Dato { public DateTime T; public int Cpu, Disco, RamMB; }
  static List<Dato> dati = new List<Dato>(); public static int RamTot = 0;
  public static void Avvia() { var t = new Thread(Giro); t.IsBackground = true; t.Start(); }
  static void Giro() {
    long f0 = 0, l0 = 0, i0 = 0, q0 = 0; IntPtr d = CreateFileW(@"\\.\PhysicalDrive0", 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero); byte[] b = new byte[96];
    while (true) {
      try {
        var x = new Dato { T = DateTime.Now, Cpu = -1, Disco = -1 };
        long f, k, u; if (GetSystemTimes(out f, out k, out u)) { long l = k + u; if (l0 > 0 && l > l0) x.Cpu = (int)Math.Max(0, Math.Min(100, 100 - (f - f0) * 100 / (l - l0))); f0 = f; l0 = l; }
        var m = new Mem(); if (GlobalMemoryStatusEx(m)) { x.RamMB = (int)(m.Lib >> 20); RamTot = (int)(m.Tot >> 20); }
        int n; if (d != new IntPtr(-1) && DeviceIoControl(d, 0x70020, IntPtr.Zero, 0, b, 96, out n, IntPtr.Zero)) {
          long i = BitConverter.ToInt64(b, 32), q = BitConverter.ToInt64(b, 56); if (q0 > 0 && q > q0) x.Disco = (int)Math.Max(0, Math.Min(100, 100 - (i - i0) * 100 / (q - q0))); i0 = i; q0 = q; }
        lock (dati) { dati.Add(x); if (dati.Count > 400) dati.RemoveRange(0, 40); }
      } catch { }
      Thread.Sleep(2000);
    }
  }
  // [processore medio, massimo, disco medio, massimo, memoria libera minima, quanti dati]
  public static int[] Media(DateTime da, DateTime a) {
    long c = 0, d = 0; int nc = 0, nd = 0, mc = -1, md = -1, r = int.MaxValue, n = 0;
    lock (dati) foreach (var x in dati) { if (x.T < da || x.T > a.AddSeconds(2)) continue; n++; if (x.Cpu >= 0) { c += x.Cpu; nc++; if (x.Cpu > mc) mc = x.Cpu; } if (x.Disco >= 0) { d += x.Disco; nd++; if (x.Disco > md) md = x.Disco; } if (x.RamMB < r) r = x.RamMB; }
    return new int[] { nc > 0 ? (int)(c / nc) : -1, mc, nd > 0 ? (int)(d / nd) : -1, md, n > 0 ? r : -1, n };
  }
  // secondi di processore usati da un programma dall avvio
  public static double CpuSec(uint pid) {
    IntPtr h = OpenProcess(0x1000, false, pid); if (h == IntPtr.Zero) return -1;
    try { long n, f, k, u; return GetProcessTimes(h, out n, out f, out k, out u) ? (k + u) / 1e7 : -1; } finally { CloseHandle(h); }
  }
  public static void LiberaMemoria() { GC.Collect(); SetProcessWorkingSetSize(GetCurrentProcess(), new IntPtr(-1), new IntPtr(-1)); }
}
// La finestra del programma di cassa risponde? Lo chiedo ogni mezzo secondo, cosi l inizio e la fine di un blocco sono precisi
public static class RegVita {
  public class V { public uint Pid; public IntPtr H; public HashSet<IntPtr> Buone = new HashSet<IntPtr>(); public DateTime UltOk, BloccoDal; public bool Bloccata; public double CpuOk; public int Cpu() { double c = RegPc.CpuSec(Pid), s = (DateTime.Now - UltOk).TotalSeconds; return c < 0 || CpuOk < 0 || s < 1 ? -1 : (int)Math.Round((c - CpuOk) / s * 100); } }
  public class Blocco { public uint Pid; public DateTime Dal, Al; public int Cpu; }   // Cpu: quanto ha lavorato il programma durante il blocco, in % di un processore
  public static volatile HashSet<uint> Pids = new HashSet<uint>();
  public static volatile int Soglia = 5;
  public static ConcurrentQueue<Blocco> Finiti = new ConcurrentQueue<Blocco>();
  static Dictionary<uint, V> v = new Dictionary<uint, V>();
  public static void Avvia() { var t = new Thread(() => { while (true) { try { Giro(); } catch { } Thread.Sleep(500); } }); t.IsBackground = true; t.Start(); }
  static void Giro() {
    var pids = Pids; if (pids.Count == 0) { lock (v) v.Clear(); return; }
    var princ = RegFin.Principali(); var tutte = RegFin.PerThread(pids);
    foreach (uint p in pids) {
      IntPtr h; List<IntPtr> altre; if (!princ.TryGetValue(p, out h)) { lock (v) v.Remove(p); continue; }
      V x; lock (v) { if (!v.TryGetValue(p, out x)) { x = new V { Pid = p, UltOk = DateTime.Now, CpuOk = RegPc.CpuSec(p) }; v[p] = x; } }
      // le finestre degli altri thread contano solo se prima hanno risposto: alcune non rispondono mai, e va bene cosi
      bool ok = RegFin.Risponde(h, 400); x.H = h;
      if (ok && tutte.TryGetValue(p, out altre)) foreach (IntPtr w in altre) { if (w == h) continue; if (RegFin.Risponde(w, 400)) { if (x.Buone.Count > 200) x.Buone.Clear(); x.Buone.Add(w); } else if (x.Buone.Contains(w)) { ok = false; x.H = w; break; } }
      DateTime ora = DateTime.Now;
      if (ok) { if (x.Bloccata) { x.Bloccata = false; Finiti.Enqueue(new Blocco { Pid = p, Dal = x.BloccoDal, Al = ora, Cpu = x.Cpu() }); } x.CpuOk = RegPc.CpuSec(p); x.UltOk = ora; }
      else if (!x.Bloccata && (ora - x.UltOk).TotalSeconds >= Soglia) { x.BloccoDal = x.UltOk; x.Bloccata = true; }
    }
    lock (v) { var via = new List<uint>(); foreach (uint k in v.Keys) if (!pids.Contains(k)) via.Add(k); foreach (uint k in via) v.Remove(k); }
  }
  public static V Leggi(uint pid) { lock (v) { V x; return v.TryGetValue(pid, out x) ? x : null; } }
}
// Finestrelle aperte dal programma di cassa: ne legge il testo; se e un errore fa subito la foto dello schermo
public static class RegMsg {
  public class Msg { public DateTime Quando; public uint Pid; public string Titolo, Testo, Pulsanti; public int X, Y, L, A; public byte[] Foto; public bool DaLeggere; }
  public static ConcurrentQueue<Msg> Pronti = new ConcurrentQueue<Msg>();   // errori (o finestrelle da leggere dalla foto)
  public static ConcurrentQueue<Msg> Aperti = new ConcurrentQueue<Msg>();   // tutte le finestrelle, per la cronologia
  public static volatile HashSet<uint> Pids = new HashSet<uint>();
  public static volatile System.Text.RegularExpressions.Regex Errore;
  static Dictionary<long, string> viste = new Dictionary<long, string>(); static DateTime ultFoto = DateTime.MinValue;
  public static void Avvia() { var t = new Thread(() => { while (true) { try { Giro(); } catch { } Thread.Sleep(500); } }); t.IsBackground = true; t.Start(); }
  public static byte[] Scatta() {
    var r = System.Windows.Forms.SystemInformation.VirtualScreen;
    using (var b = new System.Drawing.Bitmap(r.Width, r.Height)) {
      using (var g = System.Drawing.Graphics.FromImage(b)) g.CopyFromScreen(r.Left, r.Top, 0, 0, b.Size);
      using (var ms = new System.IO.MemoryStream()) { b.Save(ms, System.Drawing.Imaging.ImageFormat.Jpeg); return ms.ToArray(); }
    }
  }
  static void Giro() {
    var pids = Pids; if (pids.Count == 0) { viste.Clear(); return; }
    var sch = System.Windows.Forms.Screen.PrimaryScreen.Bounds; long area = (long)sch.Width * sch.Height;
    var princ = RegFin.Principali(); var ora = new HashSet<long>();
    foreach (var f in RegFin.Elenco(pids)) {
      long h = f.H.ToInt64(); ora.Add(h); string v; if (viste.TryGetValue(h, out v) && v == f.Titolo) continue;
      viste[h] = f.Titolo;
      IntPtr p; bool eprinc = princ.TryGetValue(f.Pid, out p) && p == f.H; bool mb = f.Classe == "#32770"; long a = (long)f.L * f.A;
      if (f.L < 80 || f.A < 40 || (!mb && (eprinc || a > area * 6 / 10))) continue;
      Thread.Sleep(200);
      string[] t = RegFin.Testi(f.H, 1000);
      var m = new Msg { Quando = DateTime.Now, Pid = f.Pid, Titolo = f.Titolo, Testo = t[0], Pulsanti = t[1], X = f.X, Y = f.Y, L = f.L, A = f.A };
      var rx = Errore;
      if (t[0].Length >= 3) { Aperti.Enqueue(m); if (rx != null && rx.IsMatch(f.Titolo + " | " + t[0])) { m.Foto = Scatta(); Pronti.Enqueue(m); } }
      else if (a <= area * 35 / 100 && (DateTime.Now - ultFoto).TotalSeconds > 15) { ultFoto = DateTime.Now; m.DaLeggere = true; m.Foto = Scatta(); Pronti.Enqueue(m); }
      else Aperti.Enqueue(m);
    }
    var via = new List<long>(); foreach (long k in viste.Keys) if (!ora.Contains(k)) via.Add(k); foreach (long k in via) viste.Remove(k);
  }
}
// Rete della cassa: chi parla con chi (POS, stampante fiscale, Paypod, database), quando e quanti byte. NON legge il contenuto.
// Tiene in memoria solo gli ultimi 10 minuti: finisce in un rapporto solo se c e un problema.
public static class RegNet {
  [StructLayout(LayoutKind.Sequential)] struct Riga { public uint st, la, lp, ra, rp; }
  [DllImport("iphlpapi.dll")] static extern uint GetExtendedTcpTable(IntPtr t, ref int size, bool order, int af, int cls, uint res);
  [DllImport("iphlpapi.dll")] static extern uint SetPerTcpConnectionEStats(ref Riga r, int type, byte[] rw, uint ver, uint size, uint off);
  [DllImport("iphlpapi.dll")] static extern uint GetPerTcpConnectionEStats(ref Riga r, int type, IntPtr rw, uint rwv, uint rws, IntPtr ros, uint rosv, uint ross, byte[] rod, uint rodv, uint rods);
  [DllImport("iphlpapi.dll")] static extern int SendARP(uint ip, uint src, byte[] mac, ref int len);
  public class Coll { public uint Pid; public string Ip; public int Porta, Locale, Stato; public bool Entrata; public long Out, In; public DateTime Nato, UltOut, UltIn, Richiesta, Risposta, Chiusa, Grande, Prec, Prima, Aperta, Noi, Loro, Finita; internal bool Misura, Riprova, Vecchia, Detto; internal long MisOut, MisIn; internal int RispDim; internal Fatto Ult; internal uint Visto; public Coll Copia() { return (Coll)MemberwiseClone(); } }
  public class Fatto { public DateTime Da, A; public uint Pid; public string Ip; public int Porta, Locale, Max; public long Out, In; public string Testo; }
  public class Bers { public string Nome, Ip, Mac, MacPrima; public bool HaRisposto, Giu, Ping; public int Falliti, Ms; public DateTime Dal, UltOk; }
  public static volatile HashSet<uint> Pids = new HashSet<uint>();          // programmi di cassa
  public static volatile HashSet<uint> Browser = new HashSet<uint>();       // Chrome e simili: una pagina aperta sulla cassa automatica le parla ogni secondo, ma non e TS Retail
  static ConcurrentDictionary<string, DateTime> pagine = new ConcurrentDictionary<string, DateTime>();
  public static bool Pagina(string ip, DateTime da) { DateTime t; return pagine.TryGetValue(ip, out t) && t >= da; }
  public static volatile Dictionary<string, string> Nomi = new Dictionary<string, string>();  // IP -> nome del dispositivo
  static volatile HashSet<uint> dispU = new HashSet<uint>();   // gli stessi IP come numeri (confronto veloce)
  public static void Dispositivi(Dictionary<string, string> n) { var s = new HashSet<uint>(); foreach (string ip in n.Keys) s.Add(BitConverter.ToUInt32(IPAddress.Parse(ip).GetAddressBytes(), 0)); dispU = s; Nomi = n; }
  public static bool Esatto { get { return RegEtw.Attivo; } }   // true: vedo ogni invio con l ora esatta; false: guardo i contatori ogni 300 ms
  public static volatile Bers[] Bersagli = new Bers[0];
  public static volatile bool Veloce = false;
  public static volatile bool Negato = false, SoloTabella = false;   // SoloTabella: per i test, come un utente non amministratore
  public static ConcurrentQueue<string[]> Novita = new ConcurrentQueue<string[]>();  // tipo, nome, ip, secondi, testo
  // Pagamenti lasciati a meta: mandata a un apparecchio una richiesta grande (l importo al POS), il collegamento e finito prima di una risposta grande (l esito).
  // Grande: ora della richiesta. Prec: ora di quella precedente allo stesso apparecchio. Prima: primo segno dell apparecchio dopo la richiesta. Aperta: l ultima volta che l ho visto aperto. Noi, Loro: chi lo ha chiuso per primo, questo PC o l apparecchio, e quando me ne sono accorto.
  // (l evento "chiuso" di Windows arriva solo quando hanno chiuso tutti e due: anche dopo molti secondi)
  public static ConcurrentQueue<Coll> Lasciati = new ConcurrentQueue<Coll>(); static Dictionary<string, List<double>> pronti = new Dictionary<string, List<double>>(); static Dictionary<string, DateTime> ultime = new Dictionary<string, DateTime>();
  static void Finito(Coll c) {
    if (c.Detto || c.Grande == VIVA || !RegEtw.Attivo || RegEtw.Dal > c.Grande || !Nomi.ContainsKey(c.Ip)) return;
    c.Detto = true; if (c.Risposta < c.Grande) { Lasciati.Enqueue(c.Copia()); return; }
    List<double> l; if (!pronti.TryGetValue(c.Ip, out l)) pronti[c.Ip] = l = new List<double>(); if (c.Prima > VIVA) { l.Add((c.Prima - c.Grande).TotalSeconds); if (l.Count > 50) l.RemoveAt(0); }
  }
  // gli apparecchi da cui un esito e arrivato, e dopo quanti secondi avevano dato il primo segno ("ricevuto")
  public static string[] ConEsito() { lock (coll) { var l = new List<string>(pronti.Keys); return l.ToArray(); } }
  public static double[] Pronti(string ip) { lock (coll) { List<double> l; return pronti.TryGetValue(ip, out l) ? l.ToArray() : new double[0]; } }
  public static void Nota(Coll c, DateTime t, string testo) { Metti(new Fatto { Da = t, A = t, Pid = c.Pid, Ip = c.Ip, Porta = c.Porta, Locale = c.Locale, Testo = testo }); }
  static Dictionary<int, uint> ascolto = new Dictionary<int, uint>();
  static Dictionary<string, Coll> coll = new Dictionary<string, Coll>();
  static List<Fatto> fatti = new List<Fatto>(), altri = new List<Fatto>();   // apparecchi della cassa; tutto il resto (database, Internet, programmi locali)
  static byte[] acceso = new byte[] { 1 };
  static int dim = 65536; static IntPtr buf = Marshal.AllocHGlobal(65536); static uint giro = 0;
  static int Pt(int v) { return ((v & 255) << 8) | ((v >> 8) & 255); }
  static string Ipt(uint a) { return (a & 255) + "." + ((a >> 8) & 255) + "." + ((a >> 16) & 255) + "." + (a >> 24); }
  static DateTime partito = DateTime.Now;
  public static void Avvia() {
    partito = DateTime.Now; var a = new Thread(() => { while (true) { try { Passo(); } catch { } Thread.Sleep(Esatto && !Veloce ? 700 : 300); } }); a.IsBackground = true; a.Start();
    var b = new Thread(Battito); b.IsBackground = true; b.Start();
  }
  static readonly DateTime VIVA = DateTime.MinValue;
  static void Metti(Fatto f) { var l = Nomi.ContainsKey(f.Ip) || f.Porta == 0 ? fatti : altri; lock (fatti) { l.Add(f); if (l.Count > 12000 || (l.Count > 50 && l[0].A < DateTime.Now.AddMinutes(-12))) l.RemoveRange(0, l.Count > 12000 ? 1000 : 25); } }
  static void Stato(Coll c, DateTime ora, string t) { c.Ult = null; Metti(new Fatto { Da = ora, A = ora, Pid = c.Pid, Ip = c.Ip, Porta = c.Porta, Locale = c.Locale, Testo = t }); }
  static string Chiave(uint la, int lp, uint ra, int rp) { return la + ":" + lp + ":" + ra + ":" + rp; }
  // un evento di rete di Windows (arriva da RegEtw, 1-3 secondi dopo ma con l ora esatta): 10 mandati, 11 ricevuti, 12 collegato, 15 ha chiamato l apparecchio, 13 chiuso, 14 ripetuto, 16 riprova a collegarsi
  public static void Evento(int id, uint pid, uint dim, uint ra, int rp, uint la, int lp, DateTime t) {
    bool disp = dispU.Contains(ra); if ((!disp && !Pids.Contains(pid)) || Browser.Contains(pid) || (id <= 11 && dim == 0)) return;
    string k = Chiave(la, lp, ra, rp);
    lock (coll) {
      Coll c; if (!coll.TryGetValue(k, out c)) { c = new Coll { Pid = pid, Ip = Ipt(ra), Porta = rp, Locale = lp, Stato = 5, Nato = t, Chiusa = DateTime.Now, Visto = giro }; coll[k] = c; }
      if (id == 10) Scambio(c, t, dim, 0, disp, 0.1); else if (id == 11) Scambio(c, t, 0, dim, disp, 0.1);
      else if (id == 12) Stato(c, t, "collegato"); else if (id == 15) { c.Entrata = true; Stato(c, t, "collegato (chiama lui questo PC)"); }
      else if (id == 13) { c.Finita = t; Stato(c, t, c.Riprova && c.In == 0 ? "collegamento NON riuscito" : "collegamento chiuso"); }
      else if (id == 16) { if (!c.Riprova) Stato(c, t, "rifiuta il collegamento, il programma riprova"); c.Riprova = true; }
      else if (id == 14 && disp) { var u = c.Ult; if (u != null && u.Testo != null && (t - u.A).TotalSeconds < 30) u.A = t; else { u = new Fatto { Da = t, A = t, Pid = c.Pid, Ip = c.Ip, Porta = c.Porta, Locale = c.Locale, Testo = "dati persi per strada e rimandati (rete disturbata: cavo, switch, Wi-Fi?)" }; c.Ult = u; Metti(u); } }
    }
  }
  // POS italiani (protocollo 17): "ricevuto" sono 3 byte, un messaggio di avanzamento 22, l esito di piu (74, 95 o 120). Due o tre avanzamenti arrivati insieme (44, 47, 66...) non sono l esito
  static HashSet<string> avanza = new HashSet<string>();
  static bool SoloAvanza(string ip, long n) { if (n < 22 || n > 400 || (n % 22 != 0 && n % 22 != 3)) return false; lock (avanza) return avanza.Contains(ip); }
  public static bool Esito(Fatto f) { return f.Testo == null && f.Max >= 40 && !SoloAvanza(f.Ip, f.Max); }
  public static bool Avanza(Fatto f) { return f.Testo == null && f.Out == 0 && SoloAvanza(f.Ip, f.In); }
  static void Scambio(Coll c, DateTime t, long o, long i, bool disp, double unisci) {
    c.Out += o; c.In += i; if (o <= 1 && i <= 1) return;   // un byte = solo controllo che il collegamento sia vivo
    DateTime ti = o > 0 ? t.AddMilliseconds(1) : t;
    if (o > 0 && t > c.UltOut) c.UltOut = t; if (i > 0 && ti > c.UltIn) c.UltIn = ti;
    if (!disp) unisci = 1.5;
    var u = c.Ult; bool stesso = u != null && u.Testo == null && Math.Abs((t - u.A).TotalSeconds) <= unisci && (!disp || ((t - u.Da).TotalSeconds <= 5 && (o > 0) == (u.Out > 0) && (i > 0) == (u.In > 0)));
    if (stesso) { if (t > u.A) u.A = t; u.Out += o; u.In += i; } else { u = new Fatto { Da = t, A = t, Pid = c.Pid, Ip = c.Ip, Porta = c.Porta, Locale = c.Locale, Out = o, In = i }; c.Ult = u; Metti(u); }
    if (i > u.Max) u.Max = (int)Math.Min(i, 1000000000);
    if (o >= 10 && t > c.Richiesta) c.Richiesta = t; if (o >= 100 && t > c.Grande) { c.Grande = t; c.Prima = VIVA; if (disp) { DateTime pre; c.Prec = ultime.TryGetValue(c.Ip, out pre) ? pre : VIVA; ultime[c.Ip] = t; } } else if (i > 0 && c.Grande > VIVA && t >= c.Grande && (c.Prima == VIVA || t < c.Prima)) c.Prima = t;
    if (i == 22 || i == 25) { bool primo; lock (avanza) primo = avanza.Add(c.Ip); if (primo && SoloAvanza(c.Ip, c.RispDim)) c.Risposta = DateTime.MinValue; }
    if (i >= 40 && ti > c.Risposta && !SoloAvanza(c.Ip, i)) { c.Risposta = ti; c.RispDim = (int)Math.Min(i, 1000000); }
  }
  static void Passo() {
    DateTime ora = DateTime.Now; int size = dim;
    uint e = GetExtendedTcpTable(buf, ref size, false, 2, 5, 0);
    if (e == 122) { Marshal.FreeHGlobal(buf); dim = size + 16384; buf = Marshal.AllocHGlobal(dim); return; }
    if (e != 0) return;
    giro++;
    int n = Marshal.ReadInt32(buf); long b0 = buf.ToInt64() + 4;
    var asc = new Dictionary<int, uint>();
    for (int i = 0; i < n; i++) { var p = new IntPtr(b0 + 24L * i); if (Marshal.ReadInt32(p) == 2) asc[Pt(Marshal.ReadInt32(p, 8))] = (uint)Marshal.ReadInt32(p, 20); }
    ascolto = asc;
    var pids = Pids; var nomi = Nomi; bool esatto = Esatto;
    lock (coll) {
      for (int i = 0; i < n; i++) {
        var p = new IntPtr(b0 + 24L * i); int st = Marshal.ReadInt32(p); if (st == 2) continue;
        var r = (Riga)Marshal.PtrToStructure(p, typeof(Riga)); uint pid = (uint)Marshal.ReadInt32(p, 20);
        bool mio = pids.Contains(pid) || dispU.Contains(r.ra); if (mio && Browser.Contains(pid)) { if (st == 5) pagine[Ipt(r.ra)] = ora; continue; } if (!mio && (pid != 0 || coll.Count == 0)) continue;
        string k = Chiave(r.la, Pt((int)r.lp), r.ra, Pt((int)r.rp)); Coll c; bool finita = st == 11 || st == 12 || st == 1;
        if (!coll.TryGetValue(k, out c)) {
          if (!mio || finita) continue;
          c = new Coll { Pid = pid, Ip = Ipt(r.ra), Porta = Pt((int)r.rp), Locale = Pt((int)r.lp), Stato = st, Nato = ora, Vecchia = (ora - partito).TotalSeconds < 5 };
          c.Entrata = asc.ContainsKey(c.Locale); coll[k] = c;
          if (st == 3) Stato(c, ora, "prova a collegarsi"); else if (!esatto) Stato(c, ora, c.Entrata ? "collegato (chiama lui questo PC)" : "collegato");
        } else if (c.Stato != st && c.Chiusa == VIVA) {
          string t = null;
          if (st == 5) t = esatto ? null : "collegato"; else if (st == 8) t = "l apparecchio ha chiuso il collegamento, il programma non ancora"; else if (st >= 6 && c.Stato < 6 && !esatto) t = "collegamento chiuso";
          c.Stato = st; if (t != null) Stato(c, ora, t);
        }
        if (st == 5) c.Aperta = ora; else if (c.Noi == VIVA && c.Loro == VIVA) { if (st == 8 || st == 10) c.Loro = ora; else if (st == 6 || st == 7 || st == 9 || st == 11) c.Noi = ora; }
        if (c.Noi > VIVA && (ora - c.Noi).TotalSeconds > 15) Finito(c);   // (l apparecchio lo tiene ancora aperto: non aspetto lui)
        if (finita) { if (c.Chiusa == VIVA) c.Chiusa = ora; continue; }
        c.Stato = st; c.Chiusa = VIVA; c.Visto = giro;
        if (!esatto && st >= 5 && st <= 8) Dati(c, ref r, ora, dispU.Contains(r.ra));
      }
      List<string> via = null;
      foreach (var kv in coll) {
        var c = kv.Value; if (c.Visto == giro) continue;
        if (c.Chiusa == VIVA) { c.Chiusa = ora; if (c.Stato == 3) { if (!c.Riprova) Stato(c, ora, "collegamento NON riuscito (nessuna risposta)"); } else if (!esatto && (c.Stato == 5 || c.Stato == 8)) Stato(c, ora, "collegamento chiuso"); }
        else if ((ora - c.Chiusa).TotalSeconds > 10) { if (via == null) via = new List<string>(); via.Add(kv.Key); }   // resta 10 secondi: gli ultimi eventi arrivano dopo
      }
      if (via != null) foreach (var k in via) { Finito(coll[k]); coll.Remove(k); }
    }
  }
  static void Dati(Coll c, ref Riga r, DateTime ora, bool disp) {
    if (SoloTabella) { Negato = true; return; }
    if (!c.Misura) { uint e = SetPerTcpConnectionEStats(ref r, 1, acceso, 0, 1, 0); if (e == 5) Negato = true; if (e != 0) return; c.Misura = true; }
    byte[] d = new byte[96]; if (GetPerTcpConnectionEStats(ref r, 1, IntPtr.Zero, 0, 0, IntPtr.Zero, 0, 0, d, 0, 96) != 0) return;
    long o = BitConverter.ToInt64(d, 0) - c.MisOut, i = BitConverter.ToInt64(d, 16) - c.MisIn;
    if (c.Vecchia) { c.Vecchia = false; c.MisOut += o; c.MisIn += i; return; }   // era gia aperto (e gia misurato) prima che partissi: questi byte sono di prima
    if (o <= 0 && i <= 0) return;
    c.MisOut += o; c.MisIn += i; Scambio(c, ora, o, i, disp, 1.5);
  }
  // stacca un solo collegamento, come se il cavo dell apparecchio si togliesse per un attimo: il programma che lo aspettava riceve un errore di rete e va avanti. 0 = fatto (serve essere amministratore)
  [DllImport("iphlpapi.dll")] static extern uint SetTcpEntry(ref Riga r);
  public static int Stacca(string ip, int porta, int locale) {
    int size = 0; GetExtendedTcpTable(IntPtr.Zero, ref size, false, 2, 5, 0); size += 8192; IntPtr m = Marshal.AllocHGlobal(size);
    try {
      if (GetExtendedTcpTable(m, ref size, false, 2, 5, 0) != 0) return -1;
      uint ra = BitConverter.ToUInt32(IPAddress.Parse(ip).GetAddressBytes(), 0); int n = Marshal.ReadInt32(m);
      for (int i = 0; i < n; i++) {
        var r = (Riga)Marshal.PtrToStructure(new IntPtr(m.ToInt64() + 4 + 24L * i), typeof(Riga));
        if (r.ra == ra && Pt((int)r.rp) == porta && Pt((int)r.lp) == locale && r.st > 2) { r.st = 12; return (int)SetTcpEntry(ref r); }
      }
      return -2;   // non c e piu
    } finally { Marshal.FreeHGlobal(m); }
  }
  public static Coll[] Situazione() { lock (coll) { var l = new List<Coll>(); foreach (var c in coll.Values) if (c.Chiusa == VIVA) l.Add(c.Copia()); return l.ToArray(); } }
  public static uint ChiAscolta(int porta) { uint p; return ascolto.TryGetValue(porta, out p) ? p : 0; }
  public static Fatto[] Fatti(DateTime da, DateTime a) {
    var l = new List<Fatto>(); lock (fatti) { foreach (var e in new[] { fatti, altri }) foreach (var f in e) if (f.A >= da && f.Da <= a) l.Add(f); }
    l.Sort((x, y) => x.Da.CompareTo(y.Da)); return l.ToArray();
  }
  // come TS Retail parla di solito con un apparecchio (porta 0 = tutte): quanti scambi, byte in media, in quanti quarti di minuto e in quanti pezzi da 5 secondi, misura tipica di domande e risposte, ora del primo
  public class Abitudine { public int Volte, Domande, Grandi, Quarti, Cinque; public double Byte, Sec; public long Out, Out1, In, MaxOut; public DateTime Primo; public bool Corta; }
  public static Abitudine Abitudini(string ip, int porta, DateTime da, DateTime a) {
    var r = new Abitudine(); var q = new HashSet<int>(); var k = new HashSet<int>(); var o = new List<long>(); var n = new List<long>(); double b = 0;
    foreach (var f in Fatti(da, a)) { if (f.Testo != null || f.Ip != ip || f.Da < da || (porta != 0 && f.Porta != porta)) continue; if (r.Volte++ == 0) r.Primo = f.Da; b += f.Out + f.In; q.Add((int)((a - f.Da).TotalSeconds / 15)); k.Add((int)((a - f.Da).TotalSeconds / 5)); if (f.Out > 0) o.Add(f.Out); if (f.Out >= 10) r.Grandi++; if (f.In > 0) n.Add(f.In); }
    o.Sort(); n.Sort(); r.Quarti = q.Count; r.Cinque = k.Count; r.Domande = o.Count; if (r.Volte > 0) r.Byte = b / r.Volte; if (o.Count > 0) { r.Out = o[(o.Count - 1) * 3 / 4]; r.Out1 = o[(o.Count - 1) / 4]; r.MaxOut = o[o.Count - 1]; } if (n.Count > 0) r.In = n[(n.Count - 1) * 3 / 4]; return r;
  }
  // domande tutte uguali mandate a intervalli regolari, almeno 8 volte e al secondo (lo stato chiesto ogni 20 o 30 secondi): le loro misure. Gli scontrini non sono mai cosi regolari
  public static HashSet<long> Regolari(string ip, int porta, DateTime da, DateTime a) {
    var t = new Dictionary<long, List<DateTime>>(); var r = new HashSet<long>(); List<DateTime> l;
    foreach (var f in Fatti(da, a)) { if (f.Testo != null || f.Ip != ip || f.Porta != porta || f.Out == 0 || f.Da < da) continue; if (!t.TryGetValue(f.Out, out l)) { l = new List<DateTime>(); t[f.Out] = l; } l.Add(f.Da); }
    foreach (var e in t) {
      l = e.Value; if (l.Count < 8) continue; var g = new List<double>(); for (int i = 1; i < l.Count; i++) g.Add((l[i] - l[i - 1]).TotalSeconds);
      g.Sort(); double m = g[g.Count / 2]; int ok = 0; foreach (double x in g) if (Math.Abs(x - m) <= 1) ok++; if (m >= 5 && ok >= g.Count * 0.85) r.Add(e.Key);
    }
    return r;
  }
  // da quando una domanda a un apparecchio e rimasta senza risposta (guardo l ultimo scambio di ogni collegamento). Nessuna: una data lontanissima
  public static DateTime Sospesa(string ip, DateTime da, DateTime a) {
    var u = new Dictionary<int, Fatto>(); foreach (var f in Fatti(da, a)) if (f.Ip == ip) u[f.Locale] = f;
    DateTime t = DateTime.MaxValue; foreach (var f in u.Values) if (f.Testo == null && f.Out > 0 && f.In == 0 && f.A < t) t = f.A; return t;
  }
  static void Battito() {
    var pg = new Ping(); int g = 0;
    while (true) {
      bool dubbio = false; g++; string rm = "";
      foreach (var b in Bersagli) if (b.Nome == "router") { if (b.Mac == null) { rm = ChiediMac(b.Ip); if (rm.Length > 0) b.Mac = rm; } else rm = b.Mac; }
      foreach (var b in Bersagli) {
        // molti POS non rispondono al ping per impostazione: chiedo alla rete se qualcuno ha quell indirizzo (ARP). Non vale se risponde il router al posto suo.
        // A questi il ping lo riprovo solo ogni tanto; un apparecchio mai visto lo cerco ogni tanto (chi non c e fa perdere 4 secondi)
        int ms = -1; bool senza = b.HaRisposto && !b.Ping, tanto = g % 6 == 1;
        if (!senza || tanto) try { var r = pg.Send(b.Ip, 1000); if (r.Status == IPStatus.Success) ms = (int)r.RoundtripTime; } catch { }
        if (ms >= 0) b.Ping = true; else if (senza || (!b.Ping && tanto)) { string m = ChiediMac(b.Ip); if (m.Length > 0 && (m != rm || b.Nome == "router")) ms = 0; }
        DateTime ora = DateTime.Now;
        if (ms >= 0) {
          if (b.Giu) { int s = (int)(ora - b.Dal).TotalSeconds; b.Giu = false; Metti(new Fatto { Da = ora, A = ora, Ip = b.Ip, Testo = "risponde di nuovo in rete (fermo da " + s + " secondi)" }); Novita.Enqueue(new string[] { "torna", b.Nome, b.Ip, s.ToString(), b.Dal.ToString("yyyy-MM-dd HH:mm:ss") }); }
          b.HaRisposto = true; b.Falliti = 0; b.Ms = ms; b.UltOk = ora;
          if (g % 6 == 1) Mac(b, ora);
        } else if (b.HaRisposto) {
          b.Falliti++; if (b.Falliti == 1) b.Dal = ora;
          if (b.Falliti == 3 && !b.Giu) { b.Giu = true; Metti(new Fatto { Da = b.Dal, A = b.Dal, Ip = b.Ip, Testo = "NON RISPONDE piu in rete" + (b.Ping ? " (ping)" : "") }); Novita.Enqueue(new string[] { "giu", b.Nome, b.Ip, "0", b.Dal.ToString("yyyy-MM-dd HH:mm:ss") }); }
          if (!b.Giu) dubbio = true;
        }
      }
      Thread.Sleep(Veloce || dubbio ? 1000 : 10000);
    }
  }
  public static string ChiediMac(string ip) {
    IPAddress a; if (!IPAddress.TryParse(ip, out a)) return "";
    byte[] m = new byte[8]; int len = 6; if (SendARP(BitConverter.ToUInt32(a.GetAddressBytes(), 0), 0, m, ref len) != 0 || len < 6) return "";
    string s = BitConverter.ToString(m, 0, 6); return s == "00-00-00-00-00-00" ? "" : s;
  }
  static void Mac(Bers b, DateTime ora) {
    string s = ChiediMac(b.Ip); if (s.Length == 0) return;
    if (b.Mac != null && b.Mac != s) { b.MacPrima = b.Mac; Metti(new Fatto { Da = ora, A = ora, Ip = b.Ip, Testo = "a questo indirizzo adesso risponde un ALTRO apparecchio (scheda " + s + ", prima " + b.Mac + ")" }); Novita.Enqueue(new string[] { "mac", b.Nome, b.Ip, "0", b.Mac + " -> " + s }); }
    b.Mac = s;
  }
}
// Ogni invio e ogni ricezione dei programmi di cassa con l ora esatta: sono gli eventi di rete di Windows, gli stessi che usa "Monitoraggio risorse".
// Non dicono il contenuto, solo chi, quando e quanti byte. Se non si puo (utente non amministratore) RegNet guarda i contatori dei collegamenti.
public static class RegEtw {
  [StructLayout(LayoutKind.Sequential)] struct Prop {
    public uint Dim, Prov; public ulong Storia; public long Ora; public Guid Id; public uint Orologio, Flag;
    public uint DimBuf, MinBuf, MaxBuf, MaxFile, Modo, Svuota, Attiva; public int Eta; public uint Num, Liberi, Persi, Scritti, PersiLog, PersiRt; public IntPtr Thread; public uint OffFile, OffNome; }
  [DllImport("advapi32.dll", CharSet = CharSet.Unicode)] static extern uint StartTraceW(out ulong h, string nome, IntPtr p);
  [DllImport("advapi32.dll", CharSet = CharSet.Unicode)] static extern uint ControlTraceW(ulong h, string nome, IntPtr p, uint cosa);
  [DllImport("advapi32.dll")] static extern uint EnableTraceEx2(ulong h, ref Guid prov, uint cosa, byte livello, ulong uno, ulong tutti, uint attesa, IntPtr par);
  [DllImport("advapi32.dll")] static extern ulong OpenTraceW(IntPtr f);
  [DllImport("advapi32.dll")] static extern uint ProcessTrace(ulong[] h, uint n, IntPtr da, IntPtr a);
  [UnmanagedFunctionPointer(CallingConvention.Winapi)] delegate void Richiamo(IntPtr r);
  public const string Nome = "Negozio rete cassa";
  public static volatile bool Attivo = false; public static uint Errore = 0; public static DateTime Dal = DateTime.MaxValue;   // Dal: da quando vedo tutto senza buchi
  static Richiamo richiamo = new Richiamo(Evento); static volatile bool aperta = false; static volatile int visti = 0;
  static readonly uint io = (uint)System.Diagnostics.Process.GetCurrentProcess().Id;
  // sta sempre attento che gli eventi arrivino davvero; se la sessione si ferma la riaccende
  public static void Avvia() {
    var t = new Thread(() => {
      int no = 0;
      while (true) {
        try { bool era = Attivo && aperta; if (!aperta) Accendi(); Attivo = aperta && Aspetta(8000); if (Attivo && !era) Dal = DateTime.Now; if (!Attivo) { no++; Ferma(); } else no = 0; } catch { Attivo = false; }
        if (Errore == 5) return;   // non amministratore
        Thread.Sleep(Attivo ? 300000 : Math.Min(300000, 5000 + no * 20000));
      }
    }); t.IsBackground = true; t.Start();
  }
  static IntPtr Prepara() {
    int n = Marshal.SizeOf(typeof(Prop)), tot = n + 2048; IntPtr p = Marshal.AllocHGlobal(tot); for (int i = 0; i < tot; i++) Marshal.WriteByte(p, i, 0);
    var x = new Prop(); x.Dim = (uint)tot; x.Flag = 0x20000; x.Orologio = 1; x.DimBuf = 64; x.MinBuf = 4; x.MaxBuf = 32; x.Modo = 0x100; x.Svuota = 1; x.OffNome = (uint)n; x.OffFile = (uint)n + 1024;
    Marshal.StructureToPtr(x, p, false); return p;
  }
  static uint Comando(uint cosa) { IntPtr p = Prepara(); uint e = ControlTraceW(0, Nome, p, cosa); Marshal.FreeHGlobal(p); return e; }
  public static void Ferma() { Attivo = false; Comando(1); }
  static void Accendi() {
    if (IntPtr.Size != 8) { Errore = 5; return; }
    Comando(1); ulong s;
    IntPtr p = Prepara(); Errore = StartTraceW(out s, Nome, p); Marshal.FreeHGlobal(p); if (Errore != 0) return;
    var g = new Guid("7dd42a49-5329-4832-8dfd-43d979153a88");
    Errore = EnableTraceEx2(s, ref g, 1, 4, 0x30, 0, 0, IntPtr.Zero); if (Errore != 0) { Comando(1); return; }
    // EVENT_TRACE_LOGFILEW a 64 bit: nome della sessione a 8, modo a 28, funzione da chiamare a 424
    IntPtr f = Marshal.AllocHGlobal(448); for (int i = 0; i < 448; i++) Marshal.WriteByte(f, i, 0);
    Marshal.WriteIntPtr(f, 8, Marshal.StringToHGlobalUni(Nome)); Marshal.WriteInt32(f, 28, 0x10000100); Marshal.WriteIntPtr(f, 424, Marshal.GetFunctionPointerForDelegate(richiamo));
    ulong h = OpenTraceW(f); if (h == ulong.MaxValue) { Errore = 1; Comando(1); return; }
    aperta = true;
    var t = new Thread(() => { ProcessTrace(new ulong[] { h }, 1, IntPtr.Zero, IntPtr.Zero); aperta = false; Attivo = false; }); t.IsBackground = true; t.Start();
  }
  // gli eventi arrivano con 1-3 secondi di ritardo: mi collego con me stesso, e quando vedo il mio evento tutto quello che e successo prima e gia arrivato
  public static bool Aspetta(int maxMs) {
    if (!aperta) return false; int prima = visti;
    try { var l = new TcpListener(IPAddress.Loopback, 0); l.Start(); using (var c = new TcpClient()) { c.Connect((IPEndPoint)l.LocalEndpoint); c.GetStream().Write(new byte[7], 0, 7); } l.Stop(); } catch { return false; }
    Comando(3);
    for (int i = 0; i < maxMs / 50; i++) { if (visti != prima) { Thread.Sleep(200); return true; } Thread.Sleep(50); }
    return false;
  }
  static int Pt(IntPtr d, int o) { return (Marshal.ReadByte(d, o) << 8) | Marshal.ReadByte(d, o + 1); }
  static void Evento(IntPtr r) {
    try {
      int id = (ushort)Marshal.ReadInt16(r, 40); if (id < 10 || id > 16) return;
      if ((ushort)Marshal.ReadInt16(r, 86) < 20) return; IntPtr d = Marshal.ReadIntPtr(r, 96);
      uint pid = (uint)Marshal.ReadInt32(d); if (pid == io) { visti++; return; }
      RegNet.Evento(id, pid, (uint)Marshal.ReadInt32(d, 4), (uint)Marshal.ReadInt32(d, 8), Pt(d, 16), (uint)Marshal.ReadInt32(d, 12), Pt(d, 18), DateTime.FromFileTime(Marshal.ReadInt64(r, 16)));
    } catch { }
  }
}
// Scontrini che passano da EpsonFpMate: TS Retail lascia un file in una cartella, lui lo stampa e puo scrivere l esito in un altra.
// Segno solo nomi, orari e grandezze: i file non li apro (TS Retail ed EpsonFpMate li devono trovare sempre liberi).
public static class RegPasso {
  public class Fatto { public DateTime T; public bool Esito; public string Cosa, File; public long Byte; }   // Cosa: nuovo, scritto, via
  static List<Fatto> fatti = new List<Fatto>(); static List<System.IO.FileSystemWatcher> occhi = new List<System.IO.FileSystemWatcher>();
  public static volatile bool Rotto = false;
  static void Metti(bool esito, string cosa, string file, string intero) {
    try {
      if (file == null || System.IO.Directory.Exists(intero)) return;
      string n = file.ToLowerInvariant(); if (n.Contains("logfpmate") || n.EndsWith(".log")) return;
      DateTime ora = DateTime.Now; long b = -1; if (cosa != "via") { var i = new System.IO.FileInfo(intero); if (i.Exists) b = i.Length; }
      lock (fatti) {
        if (cosa == "scritto") for (int k = fatti.Count - 1; k >= 0 && (ora - fatti[k].T).TotalSeconds < 3; k--) if (fatti[k].File == file && fatti[k].Esito == esito) { if (fatti[k].Cosa == "via") break; if (b >= 0) fatti[k].Byte = b; return; }
        fatti.Add(new Fatto { T = ora, Esito = esito, Cosa = cosa, File = file, Byte = b }); if (fatti.Count > 3000) fatti.RemoveRange(0, 1000);
      }
    } catch { }
  }
  public static void Ferma() { foreach (var o in occhi) { try { o.Dispose(); } catch { } } occhi.Clear(); Rotto = false; }
  public static bool Aggiungi(string cart, bool esito) {
    try {
      var o = new System.IO.FileSystemWatcher(cart); o.InternalBufferSize = 65536; o.NotifyFilter = System.IO.NotifyFilters.FileName | System.IO.NotifyFilters.LastWrite | System.IO.NotifyFilters.Size;
      o.Created += (s, e) => Metti(esito, "nuovo", e.Name, e.FullPath); o.Changed += (s, e) => Metti(esito, "scritto", e.Name, e.FullPath); o.Deleted += (s, e) => Metti(esito, "via", e.Name, e.FullPath);
      o.Renamed += (s, e) => { Metti(esito, "via", e.OldName, e.OldFullPath); Metti(esito, "nuovo", e.Name, e.FullPath); };
      o.Error += (s, e) => { Rotto = true; }; o.EnableRaisingEvents = true; occhi.Add(o); return true;
    } catch { return false; }
  }
  public static Fatto[] Fatti(DateTime da, DateTime a) { lock (fatti) { var l = new List<Fatto>(); foreach (var f in fatti) if (f.T >= da && f.T <= a) l.Add(f); return l.ToArray(); } }
}
// Una foto dello schermo a ogni tocco sulla cassa, un attimo prima che il programma risponda: le ultime 40, piccole, solo in memoria. Se c e un problema diventano tocchi_prima.jpg
public static class RegFilm {
  [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
  [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
  [DllImport("gdi32.dll")] static extern int SetStretchBltMode(IntPtr dc, int m);
  [DllImport("gdi32.dll")] static extern bool StretchBlt(IntPtr d, int x, int y, int w, int h, IntPtr s, int sx, int sy, int sw, int sh, uint op);
  [DllImport("kernel32.dll")] static extern bool IsWow64Process(IntPtr h, out bool w);
  public static bool A32(IntPtr processo) { bool w; return IsWow64Process(processo, out w) && w; }   // il programma e a 32 bit?
  [DllImport("advapi32.dll")] static extern bool OpenProcessToken(IntPtr h, uint a, out IntPtr t);
  [DllImport("advapi32.dll")] static extern bool GetTokenInformation(IntPtr t, int c, out int v, int n, out int r);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  public static bool Elevato(IntPtr processo) { IntPtr t; int v = 0, r; if (!OpenProcessToken(processo, 8, out t)) return false; bool ok = GetTokenInformation(t, 20, out v, 4, out r); CloseHandle(t); return ok && v != 0; }   // gira da amministratore?
  // toglie a un altro programma una sua presa di rete, come fa Handle di Microsoft: chi la stava usando riceve un errore e puo andare avanti. 0 = fatto, -1 = quel numero non e il collegamento con l apparecchio
  [DllImport("kernel32.dll", SetLastError = true)] static extern bool DuplicateHandle(IntPtr da, IntPtr h, IntPtr a, out IntPtr nuovo, uint accesso, bool eredita, uint come);
  [DllImport("kernel32.dll", SetLastError = true)] static extern bool DuplicateHandle(IntPtr da, IntPtr h, IntPtr a, IntPtr nuovo, uint accesso, bool eredita, uint come);
  [DllImport("ws2_32.dll")] static extern int getpeername(IntPtr s, byte[] a, ref int n);
  [DllImport("ws2_32.dll")] static extern int getsockname(IntPtr s, byte[] a, ref int n);
  [DllImport("ws2_32.dll")] static extern int closesocket(IntPtr s);
  static ManualResetEvent vuoto = new ManualResetEvent(false);
  static bool Quella(IntPtr p, IntPtr h, string ip, int porta, int locale) {
    IntPtr n; if (!DuplicateHandle(p, h, System.Diagnostics.Process.GetCurrentProcess().Handle, out n, 0, false, 2)) return false;
    var a = new byte[128]; int l = 128; bool di = getsockname(n, a, ref l) == 0 && l >= 8; if (!di) { CloseHandle(n); return false; }
    bool ok = a[2] * 256 + a[3] == locale; l = 128; ok = ok && getpeername(n, a, ref l) == 0 && l >= 8 && a[2] * 256 + a[3] == porta && a[4] + "." + a[5] + "." + a[6] + "." + a[7] == ip; closesocket(n); return ok;
  }
  public static int ChiudiPresa(IntPtr p, long presa, string ip, int porta, int locale) {
    IntPtr h = new IntPtr(presa), io = System.Diagnostics.Process.GetCurrentProcess().Handle, v = vuoto.SafeWaitHandle.DangerousGetHandle(), n; var altri = new List<IntPtr>();
    using (new System.Net.Sockets.Socket(System.Net.Sockets.AddressFamily.InterNetwork, System.Net.Sockets.SocketType.Stream, System.Net.Sockets.ProtocolType.Tcp)) { if (!Quella(p, h, ip, porta, locale)) return -1; }
    if (DuplicateHandle(io, v, io, out n, 0, false, 2)) DuplicateHandle(io, n, IntPtr.Zero, IntPtr.Zero, 0, false, 1);   // un giro a vuoto su di me: la prima volta e lenta
    if (!DuplicateHandle(p, h, IntPtr.Zero, IntPtr.Zero, 0, false, 1)) return Marshal.GetLastWin32Error();
    // al suo posto, con lo stesso numero, un oggetto vuoto: quando il programma chiudera la sua presa chiudera quello, non una cosa di un altro suo lavoro che intanto ha preso quel numero (provato: riesce 599 volte su 600)
    for (int i = 0; i < 400 && DuplicateHandle(io, v, p, out n, 0, false, 2) && n != h; i++) altri.Add(n);
    foreach (var e in altri) DuplicateHandle(p, e, IntPtr.Zero, IntPtr.Zero, 0, false, 1); return 0;
  }
  class Foto { public long Id; public int L, A; public byte[] Jpg; }
  static List<Foto> foto = new List<Foto>(); static ConcurrentQueue<long[]> chieste = new ConcurrentQueue<long[]>(); static AutoResetEvent via = new AutoResetEvent(false);
  public static HashSet<uint> Pids = new HashSet<uint>(); static DateTime ultima = DateTime.MinValue; static System.Drawing.Imaging.ImageCodecInfo jpg;
  // dal gancio del mouse: deve tornare subito
  public static void Chiedi(long id, RegW.PT p) { if (chieste.Count < 3) { chieste.Enqueue(new long[] { id, p.X, p.Y }); via.Set(); } }
  public static void Avvia() {
    foreach (var c in System.Drawing.Imaging.ImageCodecInfo.GetImageEncoders()) if (c.MimeType == "image/jpeg") jpg = c;
    var t = new Thread(() => { while (true) { via.WaitOne(); long[] x; while (chieste.TryDequeue(out x)) { try { Scatta(x); } catch { } } } }); t.IsBackground = true; t.Start();
  }
  static void Salva(System.Drawing.Bitmap b, System.IO.Stream s, long q) { var p = new System.Drawing.Imaging.EncoderParameters(1); p.Param[0] = new System.Drawing.Imaging.EncoderParameter(System.Drawing.Imaging.Encoder.Quality, q); b.Save(s, jpg, p); }
  static void Scatta(long[] x) {
    var ora = DateTime.Now; if ((ora - ultima).TotalMilliseconds < 120 || (ora.Ticks - x[0]) / 10000 > 600) return;   // tocchi troppo vicini, o la foto arriverebbe tardi
    RegW.PT q; q.X = (int)x[1]; q.Y = (int)x[2]; if (!Pids.Contains(RegW.Pid(RegW.WindowFromPoint(q)))) return;   // solo i programmi della cassa
    ultima = ora; var s = System.Windows.Forms.Screen.FromPoint(new System.Drawing.Point(q.X, q.Y)).Bounds; int w = Math.Min(720, s.Width), h = s.Height * w / s.Width;
    using (var b = new System.Drawing.Bitmap(w, h, System.Drawing.Imaging.PixelFormat.Format24bppRgb)) {
      using (var g = System.Drawing.Graphics.FromImage(b)) {
        IntPtr d = g.GetHdc(), sc = GetDC(IntPtr.Zero); SetStretchBltMode(d, 4); bool ok = StretchBlt(d, 0, 0, w, h, sc, s.X, s.Y, s.Width, s.Height, 0x00CC0020); ReleaseDC(IntPtr.Zero, sc); g.ReleaseHdc(d); if (!ok) return;
        g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias; float fx = (q.X - s.X) * (float)w / s.Width, fy = (q.Y - s.Y) * (float)h / s.Height;
        using (var p = new System.Drawing.Pen(System.Drawing.Color.Red, 3)) g.DrawEllipse(p, fx - 16, fy - 16, 32, 32);
      }
      using (var m = new System.IO.MemoryStream()) { Salva(b, m, 60L); lock (foto) { foto.Add(new Foto { Id = x[0], L = w, A = h, Jpg = m.ToArray() }); if (foto.Count > 40) foto.RemoveAt(0); } }
    }
  }
  // gli ultimi tocchi fotografati tra due momenti (il numero di un tocco e la sua ora)
  public static long[] Scegli(DateTime da, DateTime a, int quanti) { var l = new List<long>(); lock (foto) foreach (var f in foto) if (f.Id >= da.Ticks && f.Id <= a.Ticks) l.Add(f.Id); if (l.Count > quanti) l.RemoveRange(0, l.Count - quanti); return l.ToArray(); }
  // tutte in una sola immagine, 3 per riga, con sotto l ora e il nome del pulsante
  public static bool Componi(string file, long[] id, string[] scritte) {
    var l = new List<Foto>(); lock (foto) foreach (long i in id) { var f = foto.Find(y => y.Id == i); if (f != null) l.Add(f); } if (l.Count == 0) return false;
    int w = 0, h = 0; foreach (var f in l) { w = Math.Max(w, f.L); h = Math.Max(h, f.A); } int col = Math.Min(3, l.Count), righe = (l.Count + col - 1) / col, alto = h + 30;
    using (var b = new System.Drawing.Bitmap(col * (w + 6), righe * alto, System.Drawing.Imaging.PixelFormat.Format24bppRgb)) {
      using (var g = System.Drawing.Graphics.FromImage(b)) using (var fn = new System.Drawing.Font("Segoe UI", 11, System.Drawing.FontStyle.Bold)) {
        g.Clear(System.Drawing.Color.FromArgb(40, 40, 40));
        for (int k = 0; k < l.Count; k++) {
          int x = k % col * (w + 6), y = k / col * alto; using (var m = new System.IO.MemoryStream(l[k].Jpg)) using (var i = System.Drawing.Image.FromStream(m)) g.DrawImage(i, x, y + 26, l[k].L, l[k].A);
          int n = Array.IndexOf(id, l[k].Id); g.DrawString((k + 1) + ")  " + (n >= 0 && n < scritte.Length ? scritte[n] : ""), fn, System.Drawing.Brushes.White, new System.Drawing.RectangleF(x + 4, y + 3, w - 8, 21));
        }
      }
      using (var s = System.IO.File.Create(file)) Salva(b, s, 60L);
    }
    return true;
  }
}
'@
    [void][RegW]::SetProcessDPIAware()
    [RegNome]::Avvia(); [RegFilm]::Avvia(); [RegW]::Avvia()
    # pulsante "!" sullo schermo (per toglierlo: file pulsante_no.txt nella cartella blocchi)
    if (-not (Test-Path -LiteralPath (Join-Path $dir 'pulsante_no.txt'))) { [PulsanteBlocco]::Avvia((Join-Path $dir 'pulsante_posizione.txt')) }
    $nomi = @{ 13 = 'INVIO'; 27 = 'ESC'; 9 = 'TAB'; 8 = 'CANCELLA'; 46 = 'CANC'; 32 = 'SPAZIO'; 37 = 'SINISTRA'; 38 = 'SU'; 39 = 'DESTRA'; 40 = 'GIU'; 33 = 'PAG SU'; 34 = 'PAG GIU'; 107 = '+ (tastierino)'; 109 = '- (tastierino)'; 106 = '* (tastierino)'; 111 = '/ (tastierino)'; 18 = 'ALT'; 164 = 'ALT'; 165 = 'ALT GR'; 91 = 'WINDOWS' }
    for ($f = 1; $f -le 12; $f++) { $nomi[111 + $f] = 'F' + $f }
    $occhio = {
        param($att, $nomi)
        function Nome($procId) { try { (Get-Process -Id $procId).ProcessName } catch { '?' } }
        function Metti($quando, $testo) { $e = [pscustomobject]@{ T = $quando; Testo = $testo; Elem = ''; X = -1; Y = -1; Id = 0 }; [void]$att.Add($e); while ($att.Count -gt 400) { $att.RemoveAt(0) }; $e }
        $car = 0; $carInizio = $null; $carUltimo = $null; $titolo = ''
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
                } elseif ($tipo -le 2 -or $tipo -eq 6) {
                    Caratteri $quando $false
                    $pt = New-Object RegW+PT; $pt.X = [int]$x[2]; $pt.Y = [int]$x[3]
                    $w = [RegW]::GetAncestor([RegW]::WindowFromPoint($pt), 2)
                    $e = Metti $quando ($(if ($tipo -eq 6) { 'tocco sullo schermo' } elseif ($tipo -eq 1) { 'clic sinistro' } else { 'clic destro' }) + ' su ' + (Nome ([RegW]::Pid($w))) + ' "' + [RegW]::Titolo($w) + '" (' + $pt.X + ',' + $pt.Y + ')')
                    $e.X = $pt.X; $e.Y = $pt.Y; $e.Id = [long]$x[0]   # il nome del pulsante lo cerca RegNome
                } elseif ($tipo -eq 5) {
                    Caratteri $quando $false
                    $null = Metti $quando $(if ([int]$x[2] -eq 1) { 'SEGNALAZIONE: toccato il pulsante "!" sullo schermo (cassa bloccata)' } else { 'SEGNALAZIONE: premuto Ctrl+Alt+B (cassa bloccata)' })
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
    if (-not [RegW]::Pronto) { RegScrivi 'ATTENZIONE: Windows non permette di registrare clic e tasti (antivirus?): registro solo i blocchi' }
}

function Attivita($da, $a) { @($attivita.ToArray() | Where-Object { $_.T -ge $da -and $_.T -le $a }) }

# --- rete della cassa: chi c e dietro un indirizzo ---
$posTs = $null; $stFp = ''; $stFpDopo = [datetime]::MinValue   # POS e stampante scritti nelle impostazioni di TS Retail e di EpsonFpMate
$ioSono = @(); $princ = $null; $sqlQui = $false; $bersagli = @{}; $visti = @{}; $giu = @{}; $ricon = @{}
$apparecchi = Join-Path $dir 'apparecchi.txt'   # IP|porta|quando|che cosa sembra
foreach ($x in @(Get-Content -LiteralPath $apparecchi)) { $y = @($x -split '\|'); if ($y.Count -ge 4 -and $y[3]) { $ricon[$y[0]] = $y[3] } }
function AggiornaRete {
    $script:ioSono = @(IpMiei)
    $script:sqlQui = @(Istanze).Count -gt 0
    $script:princ = Principale
    $nomi = New-Object 'System.Collections.Generic.Dictionary[string,string]'
    $el = New-Object System.Collections.ArrayList
    foreach ($d in @(LeggiDispositivi)) {
        $x = $null
        if (-not [System.Net.IPAddress]::TryParse($d.Ip, [ref]$x)) { continue }
        $nomi[$d.Ip] = $d.Nome; [void]$el.Add(@($d.Nome, $d.Ip))
    }
    # scritti nelle impostazioni dei programmi: li conosco anche se nessuno li ha messi in elenco
    $script:posTs = PosTsRetail
    if ((Get-Date) -ge $stFpDopo) { $script:stFp = [string](StampanteFpMate); $script:stFpDopo = (Get-Date).AddMinutes($(if ($stFp) { 240 } else { 30 })) }
    foreach ($x in @(@($(if ($posTs) { $posTs.Ip }), 'POS carte (dalle impostazioni di TS Retail)'), @($stFp, 'Stampante fiscale (dalle impostazioni di EpsonFpMate)'))) { if ($x[0] -and -not $nomi.ContainsKey($x[0])) { $nomi[$x[0]] = $x[1]; [void]$el.Add(@($x[1], $x[0])) } }
    # riconosciuti dal registratore: li uso solo qui, in elenco li mette chi gestisce il negozio (opzione 3 > 2)
    foreach ($ip in @($ricon.Keys)) { if (-not $nomi.ContainsKey($ip)) { $nomi[$ip] = $ricon[$ip] + ' (riconosciuto da solo)'; [void]$el.Add(@($nomi[$ip], $ip)) } }
    if ($princ -and $princ.Ip) { [void]$el.Add(@(('PC principale ' + $princ.Nome), $princ.Ip)) }
    $gw = [string](Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object RouteMetric | Select-Object -First 1).NextHop
    if ($gw -and $gw -ne '0.0.0.0') { [void]$el.Add(@('router', $gw)) }
    $l = New-Object System.Collections.ArrayList
    foreach ($e in $el) {
        if (-not $bersagli.ContainsKey($e[1])) { $b = New-Object RegNet+Bers; $b.Ip = $e[1]; $bersagli[$e[1]] = $b }
        $bersagli[$e[1]].Nome = $e[0]; if (-not $l.Contains($bersagli[$e[1]])) { [void]$l.Add($bersagli[$e[1]]) }
    }
    [RegNet]::Dispositivi($nomi)
    [RegNet]::Bersagli = [RegNet+Bers[]]@($l.ToArray())
}
function ChiE($ip, $porta) {
    $ip = [string]$ip
    if ([RegNet]::Nomi.ContainsKey($ip)) { $n = [RegNet]::Nomi[$ip]; return @{ Tipo = (TipoDispositivo $n); Nome = $n } }
    if ($ip -like '127.*' -or $ioSono -contains $ip) {
        $q = [RegNet]::ChiAscolta($porta); $pn = ''; if ($q) { $pn = [string](Get-Process -Id $q).ProcessName }
        if ($pn -eq 'sqlservr' -or $porta -eq 1433) { return @{ Tipo = 'SQL'; Nome = 'database (questo PC)' } }
        $t = TipoDispositivo $pn; if ($t -eq 'ALTRO') { $t = 'LOCALE' }
        return @{ Tipo = $t; Nome = ('programma ' + $(if ($pn) { $pn } else { 'sulla porta ' + $porta }) + ' di questo PC') }
    }
    if ($princ -and $ip -eq $princ.Ip) { return @{ Tipo = 'SQL'; Nome = ('database sul PC principale ' + $princ.Nome) } }
    if ($porta -eq 1433) { return @{ Tipo = 'SQL'; Nome = ('database su ' + $ip) } }
    if (IpLocale $ip) { return @{ Tipo = 'RETE'; Nome = ('apparecchio ' + $ip + ' non in elenco') } }
    @{ Tipo = 'INTERNET'; Nome = ('server su Internet ' + $ip) }
}
function ScriviApparecchio($ip, $porta, $tipo) {
    $v = @(Get-Content -LiteralPath $apparecchi | Where-Object { $_ -and $_ -notlike ($ip + '|' + $porta + '|*') } | Select-Object -Last 19) + @(@($ip, $porta, (Get-Date -Format 'dd/MM/yyyy HH:mm'), $tipo) -join '|')
    Set-Content -LiteralPath $apparecchi -Value $v -Encoding ASCII
}
# che cosa e un apparecchio non in elenco? Stampante: scheda di rete Epson o porta delle stampanti.
# POS: risponde subito con pochi byte ("ricevuto") e solo dopo, quando il cliente ha pagato, manda l esito
$schede = @{}
function Riconosci($ip, $porta) {
    if (-not $schede.ContainsKey($ip)) { $schede[$ip] = [RegNet]::ChiediMac($ip) }
    if ($porta -in 9100, 515, 631 -or (MacEpson $schede[$ip])) { return 'Stampante fiscale' }
    if (MacPos $schede[$ip]) { return 'POS carte' } elseif (MacPaypod $schede[$ip]) { return 'Cassa automatica Paypod' }
    $f = @([RegNet]::Fatti((Get-Date).AddMinutes(-12), (Get-Date)) | Where-Object { $_.Ip -eq $ip -and $_.Porta -eq $porta -and -not $_.Testo })
    for ($i = 0; $i -lt $f.Count; $i++) { if ($f[$i].Out -ge 20 -and $f[$i].In -ge 1 -and $f[$i].In -le 6 -and @($f | Select-Object -Skip ($i + 1) | Where-Object { [RegNet]::Esito($_) -and $_.Da -gt $f[$i].A.AddSeconds(1) }).Count) { return 'POS carte' } }
    ''
}
# indirizzi con cui parla TS Retail e che non conosco: il PC principale (SQL) oppure un apparecchio (da mettere in elenco)
function ImparaRete {
    # anche i collegamenti che durano un attimo (la stampante): li trovo negli ultimi scambi. Non quelli in cui e l altro a chiamare questo PC
    foreach ($c in @([RegNet]::Situazione() | Where-Object { $_.Stato -eq 5 }) + @([RegNet]::Fatti((Get-Date).AddSeconds(-60), (Get-Date)) | Where-Object { -not $_.Testo -and $_.Porta })) {
        $k = $c.Ip + '|' + $c.Porta
        if ($visti.ContainsKey($k) -or -not (IpLocale $c.Ip) -or [RegNet]::Nomi.ContainsKey($c.Ip) -or $ioSono -contains $c.Ip -or [RegNet]::ChiAscolta($c.Locale)) { continue }
        $visti[$k] = ''
        if ($princ -and $c.Ip -eq $princ.Ip) { $visti[$k] = 'no'; continue }
        if (-not $sqlQui) {
            $s = @(CercaSql $c.Ip | Where-Object { $_.Porta -eq [string]$c.Porta }) | Select-Object -First 1
            if ($s) { $visti[$k] = 'no'; SalvaPrincipale $s.Pc $c.Ip $c.Porta; AggiornaRete; continue }
            if ($c.Porta -eq 1433) { $visti[$k] = 'no'; SalvaPrincipale $c.Ip $c.Ip 1433; AggiornaRete; continue }
        }
        ScriviApparecchio $c.Ip $c.Porta ''
    }
    foreach ($k in @($visti.Keys)) {
        if ($visti[$k]) { continue }
        $ip, $porta = $k -split '\|'; if ([RegNet]::Nomi.ContainsKey($ip)) { $visti[$k] = 'no'; continue }
        $che = Riconosci $ip ([int]$porta); if (-not $che) { continue }
        $visti[$k] = $che; $ricon[$ip] = $che; ScriviApparecchio $ip $porta $che; RegScrivi ('riconosciuto: ' + $ip + ' porta ' + $porta + ' e "' + $che + '"'); AggiornaRete
    }
}
# collegamenti che in questo momento aspettano una risposta
function Attese {
    foreach ($c in [RegNet]::Situazione()) {
        $dal = $null; $cosa = 'risposta'; $q = $null; $min = 1
        if ($c.Stato -eq 3) { $dal = $c.Nato; $cosa = 'collegamento'; $q = ChiE $c.Ip $c.Porta }
        elseif ($c.Stato -eq 5 -and [RegNet]::Negato -and -not [RegNet]::Esatto) {
            # utente non amministratore: vedo solo che il collegamento e aperto
            $q = ChiE $c.Ip $c.Porta; if ($q.Tipo -in 'POS', 'PAYPOD') { $dal = $c.Nato }
        }
        elseif ($c.Stato -eq 5 -and $c.Out -gt 0) {
            $q = ChiE $c.Ip $c.Porta
            # il POS risponde subito "ricevuto" (pochi byte) e solo dopo manda l esito: conta l esito. Un apparecchio non in elenco puo essere il POS
            if ($q.Tipo -eq 'POS' -or ($q.Tipo -eq 'RETE' -and $c.Porta -notin 80, 443, 8080, 9100, 515, 631)) { $min = 40; if ($c.Richiesta -gt $c.Risposta) { $dal = $c.Richiesta } }
            elseif ($c.UltOut -gt $c.UltIn) { $dal = $c.UltOut }
        }
        if ($dal) { [pscustomobject]@{ Tipo = $q.Tipo; Nome = $q.Nome; Ip = $c.Ip; Porta = $c.Porta; Locale = $c.Locale; Pid = $c.Pid; Dal = $dal; Cosa = $cosa; Min = $min; Risposta = $null; Byte = 0; Chiuso = $null } }
    }
}
$ORDINE = @{ POS = 1; SQL = 2; STAMPANTE = 3; PAYPOD = 3; ALTRO = 4; RETE = 4; LOCALE = 5; INTERNET = 6 }
# quale attesa ha a che fare con il blocco cominciato alle $t0 (la richiesta parte poco prima che la finestra si fermi).
# $largo: quando l inizio vero non si sa (segnalato, Task Manager) guardo piu indietro
function AttesaDelBlocco($lista, $t0, $largo) {
    @($lista | Where-Object { $_ -and $_.Dal -le $t0.AddSeconds(8) -and $_.Dal -ge $t0.AddSeconds($(if ($_.Tipo -in 'POS', 'PAYPOD') { -120 } elseif ($largo -and $_.Tipo -notin 'INTERNET', 'LOCALE') { -90 } else { -10 })) } |
        Sort-Object { $ORDINE[$_.Tipo] }, { [math]::Abs(($_.Dal - $t0).TotalSeconds) }) | Select-Object -First 1
}
# il collegamento non lo ha chiuso l apparecchio: lo abbiamo staccato con il pulsante, o si e chiuso insieme al programma
function ChiusoDaNoi($b, $a) { [bool]($a.Chiuso -and (($b.Staccato -and $a.Chiuso -ge $b.Staccato.AddSeconds(-1)) -or ($b.Esito -eq 'chiuso' -and $b.Fine -and $a.Chiuso -ge $b.Fine.AddSeconds(-1.5)))) }
# un blocco corto (un pagamento di 6 o 7 secondi) puo finire prima che io guardi chi sta aspettando: la domanda al POS la ritrovo tra gli ultimi scambi
function AttesaPassata($t0, $fine) {
    $x = @([RegNet]::Fatti($t0.AddSeconds(-1.5), $fine) | Where-Object { -not $_.Testo -and (ChiE $_.Ip $_.Porta).Tipo -eq 'POS' })
    $u = @($x | Where-Object { $_.Out -ge 10 -and $_.Da -ge $t0.AddSeconds(-1.5) -and $_.Da -le $t0.AddSeconds(2) }) | Select-Object -Last 1
    if (-not $u -or @($x | Where-Object { [RegNet]::Esito($_) -and $_.Da -gt $u.Da -and $_.Da -lt $t0 }).Count) { return }
    [pscustomobject]@{ Tipo = 'POS'; Nome = (ChiE $u.Ip $u.Porta).Nome; Ip = $u.Ip; Porta = $u.Porta; Locale = $u.Locale; Pid = $u.Pid; Dal = $u.Da; Cosa = 'risposta'; Min = 40; Risposta = $null; Byte = 0; Chiuso = $null }
}
# le attese che contano per il blocco: quelle aperte, e il pagamento con il POS di quel momento anche se ha gia risposto (se risponde in 3 o 4 secondi arriva prima che io guardi: vale piu di una domanda al Paypod ancora aperta).
# Se invece in questo momento aspetta davvero il database o la stampante, conta quello
function AtteseDel($b, $t0, $lista) {
    $l = @(TogliSfondo $lista $t0 $b.Nato); $l
    if ($b.Tipo -eq 'nr' -and ($b.Fine -or -not @($l | Where-Object { $_.Tipo -in 'SQL', 'STAMPANTE' -and ((Get-Date) - $_.Dal).TotalSeconds -gt 1.5 }).Count)) { TogliSfondo @(AttesaPassata $t0 $(if ($b.Fine) { $b.Fine } else { Get-Date })) $t0 $b.Nato }
}
# ha risposto, intanto? Per POS, stampante e Paypod conta l ULTIMA risposta (possono mandare piu messaggi), per il resto la prima
function AggiornaAttesa($b) {
    # (NrDal: segnalato prima, e solo dopo la finestra ha smesso di rispondere)
    if (-not $b.Attesa) { $dal = $(if ($b.NrDal -and $b.NrDal -gt $b.Inizio) { $b.NrDal } else { $b.Inizio }); $b.Attesa = AttesaDelBlocco @(AtteseDel $b $dal @(Attese)) $dal ($b.Tipo -ne 'nr') }
    $a = $b.Attesa
    if (-not $a) { return }
    $fine = $(if ($b.Fine) { $b.Fine.AddSeconds(1) } else { Get-Date })
    # dopo la risposta ha mandato un altra domanda sullo stesso collegamento: non stava aspettando questa (es. lo stato chiesto ogni secondo in sottofondo). La tolgo e riguardo
    if ($a.Cosa -eq 'risposta' -and $a.Tipo -in 'STAMPANTE', 'PAYPOD', 'ALTRO', 'RETE' -and $a.Min -le 1) {
        $ris = $false
        foreach ($f in [RegNet]::Fatti($a.Dal, $fine)) {
            if ($f.Testo -or $f.Ip -ne $a.Ip -or $f.Locale -ne $a.Locale) { continue }
            if ($ris -and $f.Out -gt 0 -and $f.Da -gt $a.Dal.AddSeconds(0.3)) { $b.Attesa = $null; return }
            if ($f.In -gt 0 -and $f.A -gt $a.Dal) { $ris = $true }
        }
    }
    if ([RegNet]::Nomi.ContainsKey($a.Ip) -or $a.Min -gt 1) {
        $min = $a.Min; if ($a.Tipo -eq 'POS') { $min = 40 }
        # stampante: le risposte allo stato, chiesto di continuo su un altro collegamento, non sono la risposta allo scontrino
        $sp = $null; if ($a.Tipo -eq 'STAMPANTE') { $sp = @{}; foreach ($f in @(Stampe $a.Dal.AddSeconds(-2) $fine $b.Nato)) { $sp[[string]$f.Locale + '|' + $f.Da.Ticks] = 1 } }
        $chiesto = $a.Dal
        foreach ($f in [RegNet]::Fatti($a.Dal, $fine)) {
            if ($f.Ip -ne $a.Ip -or ($f.Porta -and $f.Porta -ne $a.Porta)) { continue }
            if ($f.Out -ge 10) { $chiesto = $f.Da }
            if ($f.Testo) {
                if ($a.Cosa -eq 'collegamento' -and $f.Testo -like 'collegato*' -and $f.Da -ge $a.Dal) { $a.Cosa = 'risposta' }
                if ($f.Testo -like 'collegamento*' -and $f.Locale -eq $a.Locale -and $f.Da -gt $a.Dal -and -not $a.Chiuso) { $a.Chiuso = $f.Da }
            } elseif ($sp -and $f.Locale -ne $a.Locale -and -not $sp[[string]$f.Locale + '|' + $f.Da.Ticks]) { continue }
            elseif ($(if ($min -ge 40) { [RegNet]::Esito($f) } else { $f.Max -ge $min }) -and $f.A -gt $a.Dal -and ($min -eq 1 -or $f.Da -gt $a.Dal)) {
                if ($a.Tipo -eq 'POS' -and $a.Risposta -and (StessoEsito $f $a.Byte) -and $chiesto -le $a.Risposta) { continue }   # lo stesso esito ripetuto: vale il primo
                if (-not $a.Risposta -or $f.A -gt $a.Risposta) { $a.Risposta = $f.A; $a.Byte = $f.In }
            }
        }
    } elseif (-not $a.Risposta) {
        $c = @([RegNet]::Situazione() | Where-Object { $_.Ip -eq $a.Ip -and $_.Porta -eq $a.Porta -and $_.Locale -eq $a.Locale }) | Select-Object -First 1
        if ($c) { if ($c.UltIn -gt $a.Dal) { $a.Risposta = $c.UltIn; $a.Byte = $c.In } elseif ($c.Stato -eq 5 -and $a.Cosa -eq 'collegamento') { $a.Cosa = 'risposta' } }
        elseif (-not $a.Chiuso) {
            $x = @([RegNet]::Fatti($a.Dal, $fine) | Where-Object { -not $_.Testo -and $_.Ip -eq $a.Ip -and $_.Porta -eq $a.Porta -and $_.Locale -eq $a.Locale -and $_.In -gt 0 -and $_.A -gt $a.Dal }) | Select-Object -Last 1
            if ($x) { $a.Risposta = $x.A; $a.Byte = $x.In } else { $a.Chiuso = $(if ($fine -lt (Get-Date)) { $fine } else { Get-Date }) }
        }
    }
    # senza gli eventi esatti l esito puo sfuggire: TS Retail chiude il collegamento subito dopo averlo ricevuto
    if (-not [RegNet]::Esatto -and $a.Tipo -eq 'POS' -and $a.Chiuso -and -not $a.Risposta -and -not (ChiusoDaNoi $b $a)) { $a.Risposta = $a.Chiuso; $a.Byte = -1 }
}
# TS Retail puo chiedere lo stato a un apparecchio (stampante, Paypod) di continuo, anche quando va tutto bene. Guardo i 3 minuti prima di $t0; se il programma o il
# registratore sono partiti dopo, da quando sono partiti. Di continuo = in ogni quarto di minuto. Se non e cosi non da niente
$reteDal = Get-Date
function Abitudine($ip, $porta, $t0, $nato) {
    $i = $t0.AddSeconds(-180); $corta = $false; foreach ($x in $nato, $reteDal) { if ($x -and $x -gt $i) { $i = $x; $corta = $true } }
    if ($i -ge $t0) { return }
    $h = [RegNet]::Abitudini($ip, $porta, $i, $t0); if (-not $h.Volte -or ($corta -and ($h.Primo - $i).TotalSeconds -gt 40)) { return }
    $h.Sec = ($t0 - $(if ($corta) { $h.Primo } else { $i })).TotalSeconds; $h.Corta = $corta
    # POS (o un apparecchio non in elenco, che puo essere il POS): ogni pagamento comincia con una domanda della stessa misura, ma due pagamenti vicini non sono uno stato chiesto di continuo
    if ((TipoDispositivo ([RegNet]::Nomi[$ip])) -notin 'STAMPANTE', 'PAYPOD' -and ($h.Grandi -lt 4 -or $h.Sec / $h.Grandi -gt 12)) { return }
    if ($corta -and $h.Domande -lt $h.Sec / 15 + 1) { return }   # (due scontrini uguali appena aperto)
    # programma o registratore partiti da poco: bastano 4 domande tutte uguali e senza pause da quando e partito
    if ($corta -and $h.Sec -ge 6 -and $h.Domande -ge 4 -and $h.Out1 -eq $h.MaxOut -and $h.Cinque -ge [math]::Floor($h.Sec / 5)) { return $h }
    if ($h.Sec -lt 30 -or $h.Quarti -lt [math]::Floor($h.Sec / 15) - $(if ($corta) { 0 } else { 1 })) { return }
    # e senza pause (ogni 5 secondi), o con domande tutte della stessa misura: tanti scontrini uno dietro l altro non sono uno stato chiesto di continuo
    if ($h.Cinque -ge 0.85 * [math]::Floor($h.Sec / 5) -or $h.Out -le 1.3 * $h.Out1) { $h }
}
# Se durante il blocco ha fatto solo quello (stesso ritmo, stessi byte) e l apparecchio ha sempre risposto, non c entra: il programma non lo stava aspettando
function SoloSfondo($ip, $da, $a, $nato, $pos = $false) {
    $h = Abitudine $ip 0 $da.AddSeconds(-5) $nato; if (-not $h) { return $false }
    if (($a - [RegNet]::Sospesa($ip, $da.AddSeconds(-5), $a)).TotalSeconds -ge 4) { return $false }   # una domanda rimasta senza risposta: questa volta puo essere proprio lui
    # POS: se gli ha mandato qualcosa di piu grande del solito e un pagamento
    if ($pos -and [RegNet]::Abitudini($ip, 0, $da.AddSeconds(-5), $a).MaxOut -gt 1.5 * $h.Out) { return $false }
    $q = [RegNet]::Abitudini($ip, 0, $da, $a); if (-not $q.Volte) { return $true }
    $sec = [math]::Max(3, ($a - $da).TotalSeconds)
    if ($q.Volte / $sec -lt 2 * $h.Volte / $h.Sec -and $q.Byte -lt 1.3 * $h.Byte -and $q.Byte -gt 0.7 * $h.Byte) { return $true }
    # registratore partito da poco: nei primi secondi piu domande e risposte stavano in una riga sola. Allora confronto i byte al secondo
    if (-not $h.Corta) { return $false }
    $v0 = $h.Byte * $h.Volte / $h.Sec; $v1 = $q.Byte * $q.Volte / $sec
    $v1 -lt 1.5 * $v0 -and $v1 -gt 0.6 * $v0 -and $q.MaxOut -le 1.5 * $h.MaxOut
}
function TogliSfondo($lista, $t0, $nato) { foreach ($x in $lista) { if ($x -and -not ($x.Cosa -eq 'risposta' -and $x.Tipo -in 'POS', 'STAMPANTE', 'PAYPOD', 'ALTRO', 'RETE' -and (SoloSfondo $x.Ip $t0 (Get-Date) $nato ($x.Tipo -eq 'POS')))) { $x } } }
# domande e risposte continue con un apparecchio per tutto il tempo (es. Paypod interrogato ogni mezzo secondo mentre il cliente mette i soldi, stampante che stampa riga per riga)
function Dialogo($da, $a, $nato) {
    $x = @([RegNet]::Fatti($da.AddSeconds(-2), $a.AddSeconds(1)) | Where-Object { -not $_.Testo -and [RegNet]::Nomi.ContainsKey($_.Ip) })
    foreach ($g in @($x | Group-Object Ip | Sort-Object Count -Descending)) {
        $f = @($g.Group); $volte = 0; $risp = 0   # senza gli eventi esatti piu scambi vicini sono uno solo, lungo: vale per quanto dura
        foreach ($y in $f) { $n = 1 + [math]::Floor(($y.A - $y.Da).TotalSeconds * 2); $volte += $n; if ($y.In -gt 0) { $risp += $n } }
        if ($volte -lt 6 -or $risp -lt 3 -or (SoloSfondo $g.Name $da $a $nato ((TipoDispositivo ([RegNet]::Nomi[$g.Name])) -eq 'POS'))) { continue }
        $buco = 0; $u = $da; foreach ($y in $f) { $buco = [math]::Max($buco, ($y.Da - $u).TotalSeconds); if ($y.A -gt $u) { $u = $y.A } }
        $buco = [math]::Max($buco, ($a - $u).TotalSeconds)
        if ($buco -le 6) { $n = [RegNet]::Nomi[$g.Name]; return @{ Tipo = (TipoDispositivo $n); Nome = $n; Ip = $g.Name; Volte = $volte } }
    }
}
# TS Retail aspetta il POS o la cassa automatica e nessuno ha ancora risposto: di solito e il cliente che paga
function AttesaCliente($b) {
    $a = $b.Attesa
    if ($a) { return ($a.Cosa -eq 'risposta' -and -not $a.Risposta -and -not $a.Chiuso -and ($a.Tipo -in 'POS', 'PAYPOD' -or $a.Min -gt 1)) }
    $d = Dialogo $b.Inizio (Get-Date).AddSeconds(-2) $b.Nato; [bool]($d -and $d.Tipo -in 'POS', 'PAYPOD')
}

# scambi con la stampante tra due momenti. Se TS Retail le chiede lo stato di continuo anche quando non stampa, tengo solo le domande piu grandi del solito e le loro risposte;
# $scontrini: se lo chiede ogni tanto (es. ogni 30 secondi) tolgo anche quelle domande, sempre uguali e regolari
function Stampe($da, $a, $nato, $scontrini = $false) {
    $chi = @{}; $solito = @{}; $tieni = @{}; $reg = @{}
    foreach ($f in [RegNet]::Fatti($da, $a)) {
        if ($f.Testo -or $f.Da -lt $da) { continue }
        $k = $f.Ip + '|' + $f.Porta
        if (-not $chi.ContainsKey($k)) { $chi[$k] = (ChiE $f.Ip $f.Porta).Tipo; if ($chi[$k] -eq 'STAMPANTE') { $h = Abitudine $f.Ip $f.Porta $da $nato; if ($h) { $solito[$k] = 1.5 * $h.Out } elseif ($scontrini) { $reg[$k] = [RegNet]::Regolari($f.Ip, $f.Porta, $da.AddSeconds(-600), $da) } } }
        if ($chi[$k] -ne 'STAMPANTE') { continue }
        if (-not $solito.ContainsKey($k)) { if ($reg[$k] -and $f.Out -gt 0) { $tieni[$f.Locale] = -not $reg[$k].Contains($f.Out) }; if ($tieni[$f.Locale] -ne $false) { $f }; continue }
        if ($f.Out -gt 0) { $tieni[$f.Locale] = $f.Out -gt $solito[$k] }; if ($tieni[$f.Locale]) { $f }
    }
}
# programma o registratore partiti da meno di un minuto: non so ancora che cosa chiede di solito alla stampante. Mentre aspettava il POS non stampava: le domande di quella misura sono lo stato, anche dopo
function SenzaStato($lista, $b) {
    $a = $b.Attesa; $dal = $reteDal; if ($b.Nato -and $b.Nato -gt $dal) { $dal = $b.Nato }
    if (-not $a -or $a.Tipo -notin 'POS', 'PAYPOD' -or -not $a.Risposta -or ($b.Inizio - $dal).TotalSeconds -ge 60) { return $lista }
    $n = @{}; $tieni = @{}
    foreach ($f in [RegNet]::Fatti($dal, $a.Risposta)) { if (-not $f.Testo -and $f.Out -gt 0) { $k = $f.Ip + '|' + $f.Porta + '|' + $f.Out; $n[$k] = 1 + [int]$n[$k] } }
    foreach ($f in $lista) { if ($f.Out -gt 0) { $tieni[$f.Locale] = [int]$n[$f.Ip + '|' + $f.Porta + '|' + $f.Out] -lt 3 }; if ($tieni[$f.Locale] -ne $false) { $f } }
}
# il blocco finisce con la stampa dello scontrino (la stampante ha risposto fino alla fine)? Da che ora a che ora
function UltimaStampa($b, $fine) {
    $sp = @(SenzaStato (Stampe $b.Inizio.AddSeconds(-2) $fine.AddSeconds(1) $b.Nato) $b)
    $ul = @($sp | Where-Object { $_.In -gt 0 } | ForEach-Object { $_.A } | Sort-Object)[-1]
    if (-not $ul -or ($fine - $ul).TotalSeconds -gt 6) { return }
    # indietro fino a dove comincia: dopo una risposta la richiesta seguente parte subito, se passano piu di 3 secondi era un altra cosa
    $i0 = $null; for ($k = $sp.Count - 1; $k -ge 0; $k--) { if ($null -ne $i0 -and $sp[$k].In -gt 0 -and ($i0 - $sp[$k].A).TotalSeconds -gt 3) { break }; $i0 = $sp[$k].Da }
    @{ Da = $i0; A = $ul }
}
# sta stampando adesso? (uno scambio con la stampante negli ultimi 4 secondi, o una richiesta che aspetta da meno di 25)
function StaStampando($b) {
    $x = @(Stampe $b.Inizio.AddSeconds(-2) (Get-Date) $b.Nato) | Select-Object -Last 1
    if (-not $x) { return $false }
    $da = ((Get-Date) - $x.A).TotalSeconds; [bool]($da -lt 4 -or ($x.In -eq 0 -and $da -lt 25))
}
# il programma si sta aprendo: la finestra resta ferma mentre carica, e normale (fino a 60 secondi)
function SiApre($s, $b) { [bool]($s.Nato -and ($b.Inizio - $s.Nato).TotalSeconds -lt $avvioSec -and ($(if ($b.Fine) { $b.Fine } else { Get-Date }) - $b.Inizio).TotalSeconds -le 60) }

# --- CAUSA PROBABILE: una riga che dice dove guardare, e perche ---
function OraDi($t) { ([datetime]$t).ToString('HH:mm:ss') }
# come sta un apparecchio in rete
function StatoBers($x) { $(if ($x.Giu) { 'NON RISPONDE dalle ' + (OraDi $x.Dal) } elseif ($x.HaRisposto -and $x.Ping) { 'risponde (' + $x.Ms + ' ms)' } elseif ($x.HaRisposto) { 'in rete c e (al ping non risponde)' } else { 'non ha mai risposto' }) }
# il tempo massimo per il POS scritto nelle impostazioni di TS Retail (STOPWATCH_TIMER) c entra?
function OltreIlTempo($a, $sec) {
    if ($a.Tipo -ne 'POS' -or -not $posTs -or $posTs.Attesa -lt 10 -or $posTs.Ip -ne $a.Ip -or $sec -lt $posTs.Attesa) { return '' }
    ' Nelle impostazioni di TS Retail il tempo per il POS e ' + $posTs.Attesa + ' secondi (STOPWATCH_TIMER): era gia passato e il programma aspettava ancora.'
}
# SQL su questo PC: QUESTA cassa stava aspettando il database? (le altre casse che aspettano non c entrano con questo blocco)
function SqlDiQui($b) { @($b.Sql | Where-Object { $_ -match ('^(\S+ BLOCCO TRA CASSE .*: )?' + [regex]::Escape($env:COMPUTERNAME) + ' \(.*(aspetta da|ad aspettare|richiesta in corso da)') }) | Select-Object -First 1 }
# il PC era al limite durante il blocco? Processore, disco e memoria sono misurati ogni 2 secondi
function PcLento($b, $fine) {
    # solo fino a quando ho cominciato a raccogliere le prove: la copia della memoria occupa il disco, ma non e lei la causa
    if ($b.ProveDal -and $b.ProveDal -lt $fine -and ($b.ProveDal - $b.Inizio).TotalSeconds -ge 4) { $fine = $b.ProveDal }
    $m = [RegPc]::Media($b.Inizio, $fine); $l = @()
    if ($m[5] -eq 0) { return '' }
    if ($m[0] -ge 90 -and $b.Cpu -lt 50) { $l += 'processore al ' + $m[0] + '%' + $(if ($b.TopCpu) { ', lo usava di piu ' + $b.TopCpu } else { '' }) }
    if ($m[2] -ge 90) { $l += 'disco occupato al ' + $m[2] + '%' + $(if ($b.TopDisco) { ', lo usava di piu ' + $b.TopDisco } else { '' }) }
    if ($m[4] -ge 0 -and ($m[4] -lt 250 -or $m[4] / [math]::Max(1, [RegPc]::RamTot) -lt 0.03)) { $l += 'memoria quasi finita (liberi ' + $m[4] + ' MB su ' + [RegPc]::RamTot + ')' }
    if ($l.Count) { 'il PC era al limite: ' + ($l -join '; ') + '.' } else { '' }
}
$nomiPid = @{}   # i programmi che guardo, anche quelli gia chiusi
function NomePid($id) { $n = [string]$nomiPid[[int]$id]; if (-not $n) { $n = [string](Get-Process -Id $id).ProcessName }; $n }
# un pagamento che il programma ha lasciato a meta: importo mandato al POS, collegamento finito, esito mai arrivato. Chi lo ha chiuso, e che cosa aveva risposto il POS?
# TS Retail 6.2 dopo l importo aspetta il "ricevuto" del POS solo per il tempo di THREAD_SLEEP (600 se nel file la riga manca): se non c e chiude e torna alla vendita senza dire niente, e il POS va avanti da solo con il cliente
$posTardi = @{}   # quanto ci ha messo al massimo ogni POS, quando era tardi
function Virgola($n) { ('{0:0.0}' -f $n) -replace '\.', ',' }
function SonnoPos($ip) { if ($posTs -and $posTs.Ip -eq $ip) { $n = @($posTs.Righe | ForEach-Object { if ($_ -match '^\s*THREAD_SLEEP\s*=\s*(\d+)\s*$') { [int]$Matches[1] } })[0]; if ($n) { @{ Ms = $n; Manca = $false } } else { @{ Ms = 600; Manca = $true } } } }
function DaLasciato($l) {
    $no = [datetime]::MinValue; $n = ChiE $l.Ip $l.Porta; $ts = SonnoPos $l.Ip; $t = $(if ($ts) { $ts.Ms / 1000 } else { 1.5 })
    $r = @{ Colpa = 'TS RETAIL, NON HA ASPETTATO IL POS'; Perche = ''; Fare = ''; Alle = $null; Fine = $null; Serve = 0 }
    # quando si e chiuso: tra l ultima volta che l ho visto aperto e la prima che l ho visto chiuso. Se in mezzo cade THREAD_SLEEP e quello
    $x = $(if ($l.Noi -gt $no) { $l.Noi } elseif ($l.Loro -gt $no) { $l.Loro } elseif ($l.Finita -gt $no) { $l.Finita } else { $l.Chiusa }); $da = $(if ($l.Aperta -gt $l.Grande -and $l.Aperta -lt $x) { $l.Aperta } else { $l.Grande })
    $q = $l.Grande.AddSeconds($t); if ($l.Loro -gt $no -or $q -lt $da.AddSeconds(-0.3) -or $q -gt $x.AddSeconds(0.3)) { $q = $da.AddSeconds(($x - $da).TotalSeconds / 2) }
    $dopo = ($q - $l.Grande).TotalSeconds; $r.Alle = $q; $segno = $(if ($l.Prima -gt $no) { ($l.Prima - $l.Grande).TotalSeconds } else { -1 })
    $testo = 'TS Retail ha mandato l importo a "' + $n.Nome + '" (' + $l.Ip + ' porta ' + $l.Porta + ') alle ' + $l.Grande.ToString('HH:mm:ss')
    $guarda = 'guarda la ricevuta del POS: se il pagamento e riuscito chiudi la vendita a mano, senza mandare di nuovo l importo. '
    $manda = 'Manda a TeamSystem il file dell opzione 4, poi 4.'
    if ($l.Loro -gt $no) {
        $r.Colpa = 'POS, HA CHIUSO IL COLLEGAMENTO'; $testo += ' e dopo circa ' + (Virgola $dopo) + ' secondi il POS ha chiuso il collegamento, ' + $(if ($segno -lt 0) { 'senza rispondere "ricevuto"' } else { 'senza mandare l esito' }) + '. TS Retail e tornato alla vendita, come se nessuno avesse pagato.'
        $r.Fare = $guarda + 'Il collegamento lo chiude il POS: chiedi alla banca, o a chi segue il POS, di controllare sul terminale il collegamento con la cassa (protocollo 17). Cambiare THREAD_SLEEP in TS Retail non serve.'
    } elseif ($segno -ge 0 -and $segno -lt $t - 0.1 -and $dopo -le $t + 1) {
        $r.Colpa = 'POS, RISPOSTA NON CAPITA DA TS RETAIL'; $testo += '. Il POS ha risposto dopo ' + (Virgola $segno) + ' secondi, ma non con il "ricevuto" che TS Retail si aspetta: TS Retail ha chiuso il collegamento ed e tornato alla vendita, come se nessuno avesse pagato.'
        $r.Fare = $guarda + 'Guarda anche se sul POS c era un messaggio o un altra operazione aperta. ' + $manda
    } elseif ($segno -ge 0 -and $segno -lt $t - 0.1) {
        $testo += ', il POS ha risposto "ricevuto", e dopo circa ' + (Virgola $dopo) + ' secondi TS Retail ha chiuso il collegamento senza aspettare l esito: e tornato alla vendita, come se nessuno avesse pagato.'; $r.Fare = $guarda + $manda
    } else {
        $testo += ' e dopo ' + (Virgola $dopo) + ' secondi ha chiuso il collegamento: ' + $(if ($segno -ge 0) { 'il "ricevuto" del POS e arrivato dopo ' + $(if ($segno - $dopo -lt 0.15) { ('{0:0.00}' -f $segno) -replace '\.', ',' } else { Virgola $segno }) + ' secondi, troppo tardi' } else { 'il POS non gli aveva risposto "ricevuto", e non lo ha fatto nemmeno dopo' }) + '. TS Retail e tornato alla vendita, come se nessuno avesse pagato.'
        $r.Fare = $guarda + 'TS Retail aspetta il "ricevuto" solo per il tempo di THREAD_SLEEP' + $(if ($ts.Manca) { ', nel file TSRetailPOSPayment.config: qui la riga manca, e allora vale 600. ' } else { $(if ($ts) { ' (adesso ' + $ts.Ms + ')' } else { '' }) + ', nel file TSRetailPOSPayment.config. ' })
        if ($segno -ge 0) {
            $k = [math]::Max($segno, [double]$posTardi[$l.Ip]); $posTardi[$l.Ip] = $k; $r.Serve = [int]([math]::Ceiling(($k + 0.4) * 10) * 100)
            $r.Fare += $(if ($r.Serve -le 4500) { 'Per questo POS' + $(if ($k -gt $segno + 0.05) { ' (oggi ci ha messo fino a ' + (Virgola $k) + ' secondi)' } else { '' }) + ' ci vorrebbe almeno ' + $r.Serve + $(if ($ts.Manca) { ' (aggiungi la riga THREAD_SLEEP=' + $r.Serve + ')' } else { '' }) + ': provalo su UNA cassa sola e guarda che alla fine dei pagamenti non resti ferma, perche lo stesso numero ritarda anche la risposta di TS Retail all esito. Se resta ferma rimetti ' + $(if ($ts.Manca) { 'il file com era' } else { 'quello di prima' }) + '. ' } else { 'Per questo POS non basta cambiarlo. ' })
        } else { $r.Fare += 'Se succede spesso chiedi alla banca di controllare sul terminale il collegamento con la cassa (protocollo 17). ' }
        $r.Fare += $manda
    }
    $testo += ' Se il POS ha chiesto lo stesso la carta e ha dato la ricevuta, il cliente ha pagato.'
    # un POS a riposo ci mette di piu a svegliarsi: quanto tempo era passato? E negli altri pagamenti quanto ci aveva messo?
    if ($l.Prec -gt $no) { $k = ($l.Grande - $l.Prec).TotalSeconds; $testo += ' L importo precedente a questo POS era di ' + $(if ($k -ge 90) { [string][math]::Round($k / 60) + ' minuti' } else { [string][int]$k + ' secondi' }) + ' prima.' }
    $p = @([RegNet]::Pronti($l.Ip) | Sort-Object); if ($p.Count) { $da = Virgola $p[0]; $x = Virgola $p[-1]; $testo += ' (' + $(if ($p.Count -eq 1) { 'Nell altro pagamento, riuscito,' } else { 'Negli altri ' + $p.Count + ' pagamenti, riusciti,' }) + ' il "ricevuto" era arrivato ' + $(if ($da -eq $x) { 'dopo ' + $x } else { 'tra ' + $da + ' e ' + $x }) + ' secondi.)' }
    $f = $q; foreach ($k in $l.Prima, $l.Finita) { if ($k -gt $f -and ($k - $q).TotalSeconds -le 15) { $f = $k } }; $r.Fine = $f.AddSeconds(0.5); $r.Perche = $testo; $r
}
function Verdetto($s, $b) {
    if ($b.Lasciato) { return @{ Colpa = $b.Lasciato.Colpa; Perche = $b.Lasciato.Perche; Normale = $false; Pos = ''; PosT = $null; Senza = $false; Stampa = $false } }
    $r = VerdettoBase $s $b; $muto = $b.Attesa -and -not $b.Attesa.Risposta
    # si stava aprendo e non aspettava ne il POS ne un apparecchio che non risponde: sta solo caricando (se ha gia fatto un pagamento con il POS era aperto da un pezzo)
    if ($b.Esito -eq 'ripartito' -and -not $b.Segnalato -and -not $r.PosT -and (SiApre $s $b) -and ((-not $r.Normale -and $r.Colpa -in $s.Etichetta, 'DATABASE', 'PC LENTO', 'INTERNET', 'PROGRAMMA LOCALE') -or ($r.Colpa -in 'STAMPANTE', 'PAYPOD' -and -not $muto))) { $r.Normale = $true; $r.Colpa = 'AVVIO'; $r.Perche = 'il programma si stava aprendo' }
    $null = ConFpMate $s $b $r   # lo scontrino passa da EpsonFpMate?
    $null = ConPila $s $b $r   # dove era fermo, dentro il programma
    # segnalato, ma TS Retail non era bloccato: poco prima aveva lasciato a meta un pagamento?
    if ($b.Segnalato -and $r.Colpa -eq 'DA VEDERE' -and $s.UltLasciato -and ($b.Inizio - $s.UltLasciato.Alle).TotalSeconds -lt 300) { $r.Colpa = $s.UltLasciato.Colpa; $r.Perche = 'segnalato da chi era alla cassa. ' + $s.UltLasciato.Perche; $b.Fare = $s.UltLasciato.Fare }
    $r
}
# chi e alla cassa ha detto che il POS aveva gia finito: con il pulsante, o con la nota
function PosFinito($b) {
    if ($b.PosFinito) { return $true }
    $f = $(if ($b.Cart) { Join-Path $b.Cart 'nota.txt' }); if (-not $f -or -not (Test-Path -LiteralPath $f)) { return $false }
    [string](Get-Content -LiteralPath $f -Raw -Encoding UTF8) -match 'POS ok|POS ha finito'
}
# mentre TS Retail aspettava il POS: l ultima cosa che il POS ha mandato, e se e sparito dalla rete
function InAttesa($a, $fine) {
    $u = $null; $giu = $null; $su = $null
    foreach ($f in [RegNet]::Fatti($a.Dal, $fine)) {
        if ($f.Ip -ne $a.Ip) { continue }
        if ($f.Testo -like 'NON RISPONDE piu in rete*') { $giu = $f.Da; $su = $null } elseif ($f.Testo -like 'risponde di nuovo in rete*') { $su = $f.Da } elseif (-not $f.Testo -and $f.In -gt 3 -and $f.A -gt $a.Dal) { $u = $f }
    }
    $(if ($u) { ' L ultimo messaggio del POS e delle ' + (OraDi $u.A) + ' (' + $(if ([RegNet]::Avanza($u)) { 'solo un avviso, non l esito' } else { [string]$u.In + ' byte' }) + ').' } else { '' }) +
    $(if ($giu) { ' Mentre aspettava il POS e sparito dalla rete alle ' + (OraDi $giu) + $(if ($su) { ' ed e tornato alle ' + (OraDi $su) } else { '' }) + ': guarda il cavo, lo switch o il Wi-Fi del POS.' } else { '' })
}
# lo stesso esito mandato di nuovo: la misura e uguale, o quasi (insieme possono arrivare un avviso da 22 byte e il "ricevuto" da 3)
function StessoEsito($f, $byte) { $f.In -eq $byte -or ([RegNet]::Esito($f) -and [math]::Abs($f.In - $byte) -in 3, 22, 25) }
# dopo l esito delle $t: TS Retail ha detto "ricevuto" al POS? O il POS lo ha dovuto ripetere? (si vede solo con gli eventi esatti)
function DopoEsito($ip, $t, $byte, $fine) {
    if (-not [RegNet]::Esatto) { return '' }
    $volte = 1; $u = $t; $conf = $null
    foreach ($f in [RegNet]::Fatti($t.AddSeconds(-1), $fine)) {
        if ($f.Testo -or $f.Ip -ne $ip -or $f.Da -le $t.AddSeconds(-0.2)) { continue }
        if ($f.Out -gt 0) { $conf = $f; break }
        if ((StessoEsito $f $byte) -and ($f.Da - $u).TotalSeconds -ge 0.8) { $volte++; $u = $f.A }
    }
    if ($conf) { if ($conf.Out -le 10 -and ($conf.Da - $t).TotalSeconds -le 15) { return ' TS Retail gli ha anche risposto "ricevuto" alle ' + (OraDi $conf.Da) + ': l esito lo aveva.' } }
    elseif ($volte -gt 1) { return ' Il POS lo ha mandato ' + $volte + ' volte, perche TS Retail non gli ha risposto: l esito e arrivato al PC ma il programma non lo ha letto.' }
    ''
}
# l esito con i dati del cambio valuta (DCC): nel protocollo 17 ha il codice V invece di E, ed e lungo 120 byte invece di 74 (a volte insieme a un avviso o al "ricevuto"). Il POS lo usa quando ha il DCC attivo, anche se il cliente paga in euro (visto il 30/12/2026).
# La parte POS di TS Retail 6.2 riconosce solo E
function EsitoValuta($b, $byte) { [bool]($b.Valuta -or $byte -in 120, 123, 142, 145) }
function VerdettoBase($s, $b) {
    $fine = $(if ($b.Fine) { $b.Fine } else { Get-Date })
    $a = $b.Attesa; $io = $s.Etichetta; $prog = $(if ($s.Etichetta -eq 'TS RETAIL') { 'TS Retail' } else { $s.Nome })
    $r = @{ Colpa = $io; Perche = ''; Normale = $false; Pos = ''; PosT = $null; Senza = $false; Stampa = $false }
    if ($a -and $a.Tipo -in 'POS', 'PAYPOD', 'STAMPANTE', 'ALTRO', 'RETE' -and $a.Cosa -eq 'risposta' -and (SoloSfondo $a.Ip $b.Inizio $fine $b.Nato ($a.Tipo -eq 'POS'))) { $a = $null }
    # ultimo esito del POS (anche poco prima del problema), se dopo TS Retail ha stampato (non solo chiesto lo stato alla stampante) e se lei ha risposto
    $pos = $null; $st = $null; $stR = $null; $x0 = $b.Inizio.AddSeconds($(if ($b.Tipo -eq 'nr') { -20 } elseif ($b.Tipo -eq 'ferma') { -60 } else { -120 })); $sol = @{}
    $chiesto = $true
    foreach ($f in [RegNet]::Fatti($x0, $fine)) {
        if ($f.Testo -or ($f.Max -lt 40 -and $f.Out -lt 10) -or (ChiE $f.Ip $f.Porta).Tipo -ne 'POS') { continue }
        if ($f.Out -ge 10) { $chiesto = $true }
        if (-not [RegNet]::Esito($f) -or (-not $chiesto -and $pos -and (StessoEsito $f $pos.In))) { continue }   # (lo stesso esito ripetuto: vale il primo)
        if (-not $sol.ContainsKey($f.Ip)) { $h = Abitudine $f.Ip 0 $x0 $b.Nato; $sol[$f.Ip] = $(if ($h) { 1.5 * $h.In } else { 0 }) }
        if ($f.In -gt $sol[$f.Ip]) { $pos = $f; $chiesto = $false }
    }
    if ($pos) { foreach ($f in @(SenzaStato (Stampe $pos.Da $fine $b.Nato $true) $b)) { if (-not $st -and $f.Out -ge 5) { $st = $f }; if ($st -and $f.In -gt 0) { $stR = $f } } }
    # hanno tutte la misura delle solite, ma dopo l esito sono molte piu del solito: e uno scontrino
    if ($pos -and -not $st) {
        foreach ($ip in @([RegNet]::Nomi.Keys)) {
            if ((TipoDispositivo ([RegNet]::Nomi[$ip])) -ne 'STAMPANTE') { continue }
            $h = [RegNet]::Abitudini($ip, 0, $pos.Da.AddSeconds(-180), $pos.Da)
            $solite = $(if ($h.Domande) { $h.Domande / [math]::Max(30, ($pos.Da - $h.Primo).TotalSeconds) * ($fine - $pos.Da).TotalSeconds } else { 0 })
            if ([RegNet]::Abitudini($ip, 0, $pos.Da, $fine).Domande -gt 3 + 2 * $solite) { foreach ($f in [RegNet]::Fatti($pos.Da, $fine)) { if ($f.Testo -or $f.Ip -ne $ip -or $f.Da -lt $pos.Da) { continue }; if (-not $st -and $f.Out -gt 0) { $st = $f }; if ($st -and $f.In -gt 0) { $stR = $f } } }
        }
    }
    $conPos = ''
    if ($pos) {
        $conPos = ' Il POS aveva mandato l esito alle ' + (OraDi $pos.A) + ' (' + $pos.In + ' byte)'; $r.Pos = $conPos + '.'; $r.PosT = $pos.A; $r.Stampa = [bool]$st
        if ($st) { $conPos += ' e TS Retail ha parlato con la stampante alle ' + (OraDi $st.Da) + $(if ($stR) { ', che ha risposto.' } elseif ([RegNet]::Esatto) { ', ma la stampante NON ha risposto.' } else { '.' }) }
        elseif (@([RegNet]::Nomi.Values | Where-Object { (TipoDispositivo $_) -eq 'STAMPANTE' }).Count) { $r.Senza = [RegNet]::Esatto; $conPos += $(if ([RegNet]::Esatto) { ', ma dopo TS Retail non ha mandato NIENTE alla stampante fiscale (normale solo se il pagamento e stato rifiutato).' } else { ', e dopo non risultano dati mandati alla stampante fiscale (non posso esserne sicuro).' }) } else { $conPos += '.' }
    }
    if ($b.Crash) { $r.Perche = $prog + ' e andato in errore da solo: ' + $b.Crash + '.' + $conPos; return $r }
    # il firewall di Windows ha scartato pacchetti di un dispositivo della cassa
    if ($b.FwDisp) { $r.Colpa = 'FIREWALL'; $r.Perche = 'il firewall di Windows ha bloccato ' + $b.FwDisp + '. Rilancia FAI TUTTO (opzione 1) su questo PC.' + $conPos; return $r }
    if ($a -and -not $a.Risposta) {
        $ch = $a.Chiuso; $fa = $fine; if ($b.Staccato) { $fa = $b.Staccato }; if (ChiusoDaNoi $b $a) { $ch = $null }
        $da = [int]($(if ($ch) { $ch } else { $fa }) - $a.Dal).TotalSeconds
        $bs = $bersagli[$a.Ip]; $spento = ($bs -and $bs.HaRisposto -and $bs.Giu)
        $nomi = @{ POS = 'POS'; SQL = 'DATABASE'; STAMPANTE = 'STAMPANTE'; PAYPOD = 'PAYPOD'; INTERNET = 'INTERNET'; LOCALE = 'PROGRAMMA LOCALE' }
        $r.Colpa = $(if ($nomi[$a.Tipo]) { $nomi[$a.Tipo] } else { 'APPARECCHIO ' + $a.Ip })
        if ($spento -or $a.Cosa -eq 'collegamento') {
            $r.Colpa = 'RETE / ' + $r.Colpa
            if ($spento -and $a.Cosa -ne 'collegamento') { $r.Perche = $prog + $(if ($a.Tipo -eq 'POS') { ' ha mandato l importo a "' } else { ' ha chiesto qualcosa a "' }) + $a.Nome + '" (' + $a.Ip + ' porta ' + $a.Porta + ') alle ' + (OraDi $a.Dal) + ' e aspetta la risposta, ma dalle ' + (OraDi $bs.Dal) + ' l apparecchio non risponde piu in rete (spento, cavo, switch o IP cambiato).' + $(if ($a.Tipo -ne 'POS') { $conPos } else { '' }); return $r }
            $r.Perche = $prog + ' non riesce a collegarsi a "' + $a.Nome + '" (' + $a.Ip + ' porta ' + $a.Porta + ') dalle ' + (OraDi $a.Dal) + ': ' + $(if ($spento) { 'in rete non risponde piu (spento, cavo, switch o IP cambiato)' } elseif ($bs -and $bs.HaRisposto) { 'l apparecchio e in rete ma non accetta il collegamento' } else { 'nessuna risposta' }) + '.' + $(if ($a.Tipo -ne 'POS') { $conPos } else { '' })
            return $r
        }
        switch ($a.Tipo) {
            'POS' {
                $fin = PosFinito $b; $acceso = $(if ($bs -and $bs.HaRisposto) { ' (il POS e acceso e in rete)' } else { '' }); $r.Perche = $prog + ' ha mandato l importo al POS alle ' + (OraDi $a.Dal)
                if ($fin) {
                    $r.Colpa = 'POS, ESITO NON ARRIVATO'
                    $r.Perche += '. Il POS ha finito e ha dato il suo scontrino (lo dice chi era alla cassa), ma ' + $(if ($ch) { 'alle ' + (OraDi $ch) + ', dopo ' + $da + ' secondi, il collegamento si e chiuso e a questo PC l esito non e arrivato' } else { 'dopo ' + $da + ' secondi a questo PC l esito non era ancora arrivato' }) + $acceso + '.'
                } else { $r.Perche += $(if ($ch) { ', poi alle ' + (OraDi $ch) + ' (dopo ' + $da + ' secondi) il collegamento si e chiuso e il POS non ha mandato l esito' } else { ' e dopo ' + $da + ' secondi il POS non ha ancora mandato l esito' }) + $acceso + '.' }
                $r.Perche += (OltreIlTempo $a $da) + (InAttesa $a $fine)
                if ($fin) { $r.Perche += ' L esito si e perso tra il POS e questo PC, e ' + $prog + ' e rimasto ad aspettarlo.' }
                else { $r.Perche += ' O il cliente non ha finito di pagare, o il POS si e fermato.' + $(if ($b.Insiste -and $b.Insiste.N -ge 2) { ' Dalle ' + (OraDi $b.Insiste.Dal) + ' hanno toccato la cassa ' + $b.Insiste.N + ' volte: di solito vuol dire che il POS aveva gia finito.' } else { '' }) }
                if ($r.Perche -match 'e sparito dalla rete') { $r.Colpa = 'RETE / ' + $r.Colpa }
            }
            'SQL' {
                $r.Perche = $prog + ' ha chiesto qualcosa al ' + $a.Nome + ' alle ' + (OraDi $a.Dal) + ' e dopo ' + $da + ' secondi non ha avuto risposta.'
                $bl = SqlDiQui $b
                if ($bl) { $r.Perche += ' ' + $bl } elseif (-not $sqlQui) { $r.Perche += ' Guarda se nello stesso momento un altra cassa era bloccata, e i problemi del PC principale (4 > 5).' }
            }
            default { $chi = $prog; if ($a.Pid -and $s.P -and $a.Pid -ne $s.P.Id) { $pn = NomePid $a.Pid; if ($pn) { $chi = $pn } }; $r.Perche = $chi + ' ha mandato dati a "' + $a.Nome + '" (' + $a.Ip + ' porta ' + $a.Porta + ') alle ' + (OraDi $a.Dal) + ' e dopo ' + $da + ' secondi non ha avuto risposta.' + $(if ($a.Tipo -eq 'RETE') { ' E il POS? Mettilo in elenco: opzione 3, poi 2.' } else { '' }) }
        }
        $r.Perche += $(if ($a.Tipo -ne 'POS') { $conPos } else { '' })
        return $r
    }
    # quanto e rimasto fermo dopo la risposta, senza contare la stampa dello scontrino. Senza gli eventi esatti la stampa non si vede: sono piu largo
    $tol = $(if ([RegNet]::Esatto) { 6 } else { 15 }); $fineV = $fine; $us = $(if ($b.Esito -eq 'ripartito' -and -not ($a -and $a.Tipo -eq 'STAMPANTE')) { UltimaStampa $b $fine })
    if ($us) {
        if (($us.A - $us.Da).TotalSeconds -gt 30) { $r.Colpa = 'STAMPANTE'; $r.Perche = $prog + ' ha aspettato la stampante fiscale per ' + [int]($us.A - $us.Da).TotalSeconds + ' secondi (dalle ' + (OraDi $us.Da) + ' alle ' + (OraDi $us.A) + '), poi e ripartito: la stampante e lenta.'; return $r }
        $fineV = $us.Da
    }
    if ($a -and $a.Risposta -and ($a.Tipo -notin 'SQL', 'INTERNET', 'LOCALE' -or ($a.Risposta - $a.Dal).TotalSeconds -ge 3)) {
        $dopo = [math]::Max(0, ($fineV - $a.Risposta).TotalSeconds); $att = [int]($a.Risposta - $a.Dal).TotalSeconds
        $max = @{ POS = 300; PAYPOD = 600; STAMPANTE = 20; ALTRO = 120; RETE = 120 }[$a.Tipo]
        if ($b.Esito -eq 'ripartito' -and $dopo -le $tol -and $max -and $att -le $max) {
            $r.Normale = $true; $r.Colpa = $(if ($a.Tipo -in 'ALTRO', 'RETE') { 'APPARECCHIO ' + $a.Ip } else { $a.Tipo })
            $r.Perche = $prog + ' e rimasto fermo ' + $att + ' secondi ad aspettare "' + $a.Nome + '", che poi ha risposto'
            return $r
        }
        if ($b.Esito -eq 'ripartito' -and $dopo -le $tol) {
            $r.Colpa = $(if ($a.Tipo -eq 'SQL') { 'DATABASE' } elseif ($a.Tipo -eq 'LOCALE') { 'PROGRAMMA LOCALE' } elseif ($a.Tipo -in 'ALTRO', 'RETE') { 'APPARECCHIO ' + $a.Ip } else { [string]$a.Tipo }); $r.Perche = $prog + ' ha aspettato ' + $att + ' secondi la risposta di "' + $a.Nome + '", poi e ripartito.'
            $bl = SqlDiQui $b; if ($bl) { $r.Perche += ' ' + $bl }
            return $r
        }
        $r.Perche = '"' + $a.Nome + $(if ($a.Byte -lt 0) { '" ha chiuso il collegamento alle ' + (OraDi $a.Risposta) + ' (di solito succede dopo l esito, ' + $att + ' secondi dopo la richiesta), ma ' } else { '" ha risposto alle ' + (OraDi $a.Risposta) + ' (' + $a.Byte + ' byte, dopo ' + $att + ' secondi), ma ' }) + $prog + ' e rimasto bloccato altri ' + [int]$dopo + ' secondi' + $(if ($b.Esito -eq 'chiuso') { ', fino a quando lo hanno chiuso' } else { '' }) + '.'
        if ($a.Tipo -eq 'POS') {
            $de = DopoEsito $a.Ip $a.Risposta $a.Byte $fine; $r.Perche += (OltreIlTempo $a $att) + $de
            if ($io -eq 'TS RETAIL' -and $de -notmatch 'l esito lo aveva' -and (EsitoValuta $b $a.Byte)) { $r.Colpa = 'TS RETAIL, CAMBIO VALUTA'; $r.Perche += ' E l esito nella forma con il cambio valuta: il POS la usa quando ha il DCC attivo, anche se il cliente paga in euro. TS Retail riconosce solo l esito normale: questo lo ignora e resta ad aspettare.' }
            if ($b.EsitoLog) { $r.Perche += ' Nel registro del POS questo pagamento ' + $(if ($b.EsitoLog -eq '00') { 'e RIUSCITO' + $(if ($b.ImportoLog) { ' (' + $b.ImportoLog + ' euro)' } else { '' }) + ': il cliente ha pagato.' } else { 'NON e riuscito (codice ' + $b.EsitoLog + ').' }) }
        }
        if ($a.Tipo -eq 'POS') { if ($st) { $r.Perche += ' Dopo ha parlato con la stampante alle ' + (OraDi $st.Da) + $(if ($stR) { ', che ha risposto.' } elseif ([RegNet]::Esatto) { ', ma la stampante NON ha risposto.' } else { '.' }) } elseif ($conPos -match 'NIENTE') { $r.Perche += ' Dopo la risposta del POS non ha mandato NIENTE alla stampante fiscale: per questo manca lo scontrino.' } }
        return $r
    }
    # parlava di continuo con un apparecchio fino alla fine
    if ($b.Tipo -in 'nr', 'ferma') {
        $d = Dialogo $b.Inizio $fineV $b.Nato
        if ($d) {
            $sec = [int]($fine - $b.Inizio).TotalSeconds; $max = @{ POS = 300; PAYPOD = 600; STAMPANTE = 20; ALTRO = 60 }[$d.Tipo]
            $r.Colpa = $(if ($d.Tipo -eq 'ALTRO') { 'APPARECCHIO ' + $d.Ip } else { $d.Tipo }); $r.Normale = ($b.Esito -eq 'ripartito' -and $sec -le $max)
            $r.Perche = $prog + ' e rimasto fermo ' + $sec + ' secondi mentre parlava di continuo con "' + $d.Nome + '" (' + $d.Volte + ' scambi)' + $(if ($d.Tipo -eq 'PAYPOD') { ': aspettava che il cliente finisse di pagare' } elseif ($d.Tipo -eq 'STAMPANTE') { ': la stampante e lenta' } else { '' }) + '.'
            return $r
        }
    }
    # solo la stampa dello scontrino
    if ($fineV -lt $fine -and ($fineV - $b.Inizio).TotalSeconds -le 6) { $r.Normale = $true; $r.Colpa = 'STAMPANTE'; $r.Perche = $prog + ' e rimasto fermo ' + [int]($fine - $b.Inizio).TotalSeconds + ' secondi mentre stampava lo scontrino'; return $r }
    $bl = SqlDiQui $b
    if ($bl) { $r.Colpa = 'DATABASE'; $r.Perche = $prog + ' aspettava il database: ' + $bl + $conPos; return $r }
    if ($b.Modale -and $b.Tipo -ne 'nr') { $r.Colpa = 'MESSAGGIO APERTO'; $r.Perche = $prog + ' non e bloccato: ha aperto una finestra e aspetta che la tocchino: ' + $b.Modale + $conPos; return $r }
    # la finestra rispondeva: segnalato con il "!" o chiuso da Task Manager. Conta cosa e successo dopo il POS
    if ($b.Tipo -ne 'nr' -and $b.Tipo -ne 'ferma') {
        $come = $(if ($b.Tipo -eq 'segnalato') { 'segnalato da chi era alla cassa, ma ' } else { 'chiuso da chi era alla cassa, ma per Windows ' }) + $prog + ' non era bloccato.'
        if ($pos -and -not $st -and $conPos -match 'NIENTE') { $r.Perche = $come + $conPos; return $r }
        if ($pos -and $st -and -not $stR -and [RegNet]::Esatto) { $r.Colpa = 'STAMPANTE'; $r.Perche = $come + $conPos + ' Guarda la stampante: accesa, carta, coperchio, errore sul display.'; return $r }
        if ($pos -and $st) { $r.Colpa = 'DA VEDERE'; $r.Perche = $come + $conPos + ' Se lo scontrino non e uscito guarda la stampante: carta, coperchio, errore sul display.'; return $r }
        if ($b.Tipo -eq 'segnalato') { $r.Colpa = 'DA VEDERE'; $r.Perche = $come + ' Guarda la foto e la cronologia qui sotto.' + $conPos; return $r }
        $r.Perche = $come + ' Non aspettava POS, stampante, Paypod ne database.' + $conPos; return $r
    }
    $pc = PcLento $b $fine
    if ($pc -and $b.Cpu -lt 50) { $r.Colpa = 'PC LENTO'; $r.Perche = $pc + $conPos; return $r }
    if ($b.Cpu -ge 60) { $r.Perche = $prog + ' stava lavorando da solo (usava il ' + $b.Cpu + '% di un processore), senza aspettare nessuno: calcolo troppo lungo o ciclo infinito.' + $conPos; return $r }
    $fin = $(if ($b.Tipo -eq 'ferma') { ' (la finestra non cambiava piu anche se toccavano, ma per Windows rispondeva)' } else { '' })
    if ($b.Cpu -ge 0) { $r.Perche = $prog + ' era fermo da solo' + $fin + ': non aspettava POS, stampante, Paypod ne database (CPU ' + $b.Cpu + '%). Il blocco e dentro il programma.' + $conPos }
    else { $r.Perche = $prog + ' non aspettava nessuno in rete' + $fin + '.' + $conPos }
    if (@($b.Sql | Where-Object { $_ -match ('^' + [regex]::Escape($env:COMPUTERNAME) + ' .*transazione lasciata aperta') }).Count) { $r.Perche += ' Intanto tiene aperta una operazione nel database: puo fermare anche le altre casse.' }
    if (-not [RegNet]::Nomi.Count) { $r.Perche += ' (Su questo PC non sono impostati POS, stampante e Paypod: con l opzione 3 > 2 il verdetto e piu sicuro.)' }
    $r
}

# --- Dove e fermo TS Retail: le funzioni aperte dentro il programma ---
# TS Retail e un programma .NET: con una libreria di Microsoft (ClrMD) leggo dalla sua memoria, senza fermarlo, quale funzione sta eseguendo il thread della finestra.
# E la cosa che serve a chi lo programma. Lo fa un altro processo, a 32 o 64 bit come il programma
$pilaDll = Join-Path $dir 'Microsoft.Diagnostics.Runtime.dll'; $pilaHash = '1F8B333DBE4C9EC7D70FEBF159962C7FD7424C870B4CF63532B7F73563316B6D'; $pilaProva = $null
function PilaBuona($f = $pilaDll) { (Test-Path -LiteralPath $f) -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $pilaHash }
# la scarica un altro processo: se Internet e lento il registratore non deve fermarsi ad aspettare. Al massimo una prova all ora
function ChiediPila {
    if ((Test-Path -LiteralPath $pilaDll) -or ($script:pilaProva -and ((Get-Date) - $script:pilaProva).TotalMinutes -lt 60)) { return }
    $script:pilaProva = Get-Date
    Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $PSCommandPath + '"'), 'libreria') -WindowStyle Hidden
}
function ScaricaPila {
    if (PilaBuona) { return }
    $zf = Join-Path $dir 'pila.zip'; $nf = $pilaDll + '.tmp'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri 'https://www.nuget.org/api/v2/package/Microsoft.Diagnostics.Runtime/1.1.142101' -OutFile $zf -UseBasicParsing -TimeoutSec 120 -ErrorAction Stop
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $za = [IO.Compression.ZipFile]::OpenRead($zf); $e = $za.Entries | Where-Object { $_.FullName -eq 'lib/net45/Microsoft.Diagnostics.Runtime.dll' } | Select-Object -First 1
        if ($e) { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $nf, $true) }; $za.Dispose()
        if (PilaBuona $nf) { Move-Item -LiteralPath $nf -Destination $pilaDll -Force; RegScrivi 'libreria per leggere dove si ferma TS Retail: pronta' } else { RegScrivi 'libreria per leggere dove si ferma TS Retail: non e quella giusta, eliminata' }
    } catch { RegScrivi ('libreria per leggere dove si ferma TS Retail: non scaricata (Internet?): ' + $_.Exception.Message) }
    Remove-Item -LiteralPath $zf, $nf -Force
}
# il file dove sta una funzione: vuoto se e di Windows o .NET, ? se non si sa. (In NativeImages Windows tiene gia compilati anche altri programmi)
function DiChi($m) {
    if (-not $m) { return '?' }
    $n = [IO.Path]::GetFileName($m) -replace '\.ni\.(dll|exe)$', '.$1'
    if ($m -like ($env:SystemRoot + '\*') -and $n -match '^(mscorlib|System|Microsoft|Windows|Presentation|UIAutomation|Accessibility|SMDiagnostics|CustomMarshalers)') { '' } else { $n }
}
function Funzioni($t) { try { foreach ($x in $t.StackTrace) { if ([string]$x.Kind -eq 'ManagedMethod') { $d = [string]$x.DisplayString; if ($d -and $d -notlike 'DomainBoundILStubClass*') { (DiChi ([string]$x.Method.Type.Module.FileName)) + '|' + $d } } } } catch { } }
# le prese di rete aperte dentro il programma: numero (handle), indirizzo e porta dell altro capo. Windows non dice a quale pezzo del programma servono, .NET si: stanno nell elenco degli oggetti da chiudere alla fine
function Prese($rt) {
    $h = $rt.Heap
    foreach ($a in $h.EnumerateFinalizableObjectAddresses()) {
        try {
            $ty = $h.GetObjectType($a); if (-not $ty -or $ty.Name -ne 'System.Net.Sockets.Socket' -or [int]$ty.GetFieldByName('m_IntCleanedUp').GetValue($a)) { continue }   # (gia chiusa da lui)
            $p = [uint64]$ty.GetFieldByName('m_Handle').GetValue($a); $n = [int64]$h.GetObjectType($p).GetFieldByName('handle').GetValue($p); if ($n -le 0) { continue }
            foreach ($c in 'm_RemoteEndPoint', 'm_RightEndPoint') {
                $e = [uint64]$ty.GetFieldByName($c).GetValue($a); if (-not $e) { continue }
                $et = $h.GetObjectType($e); $i = [uint64]$et.GetFieldByName('m_Address').GetValue($e)
                'S|' + $n + '|' + (New-Object System.Net.IPAddress ([int64]$h.GetObjectType($i).GetFieldByName('m_Address').GetValue($i))) + '|' + [int]$et.GetFieldByName('m_Port').GetValue($e); break
            }
        } catch { }
    }
}
# (nell altro processo) tutte le funzioni aperte, thread per thread
function ScriviPila($id, $tid, $file) {
    $r = New-Object System.Collections.Generic.List[string]; $dt = $null; $tid = [uint32]$tid
    try {
        if (-not (PilaBuona)) { Remove-Item -LiteralPath $pilaDll -Force; throw 'libreria rovinata, la riscarico' }
        [void][Reflection.Assembly]::LoadFrom($pilaDll)
        $dt = [Microsoft.Diagnostics.Runtime.DataTarget]::AttachToProcess([int]$id, [uint32]3000, [Microsoft.Diagnostics.Runtime.AttachFlag]::Passive)
        if (-not $dt.ClrVersions.Count) { throw 'non e un programma .NET' }
        $rt = $dt.ClrVersions[0].CreateRuntime(); $r.Add('V|' + $dt.ClrVersions[0].Version)
        # il thread della finestra. Se sta lavorando (non aspetta) una lettura puo fermarsi a meta strada e sembrare libero: ne faccio fino a 40 e tengo la piu completa
        $f = @(); $ora = Get-Date
        for ($k = 0; $k -lt 40; $k++) {
            if ($k) { Start-Sleep -Milliseconds 30; $rt.Flush() }
            $t = @($rt.Threads | Where-Object { $_.IsAlive -and $_.OSThreadId -eq $tid })[0]; if (-not $t) { break }
            $g = @(Funzioni $t); if ($g.Count -gt $f.Count) { $f = $g; $ora = Get-Date }
            if (-not $f.Count) { continue }   # (a volte una lettura torna vuota, anche se il thread aspetta)
            if ([string]((Get-Process -Id $id).Threads | Where-Object { $_.Id -eq $tid }).ThreadState -eq 'Wait' -or ($k -ge 5 -and -not (Libero $f))) { break }
        }
        if ($f.Count) { $r.Add('O|' + $ora.ToString('yyyy-MM-dd HH:mm:ss.fff')); $r.Add('T|' + $tid + '|finestra'); foreach ($d in $f | Select-Object -First 90) { $r.Add('F|' + $d) }
            # con chi sta parlando in rete: serve per sbloccarlo senza chiuderlo
            for ($k = 0; $k -lt 5; $k++) { $rt.Flush(); $x = @(try { Prese $rt } catch { }); if ($x.Count) { foreach ($d in $x) { $r.Add($d) }; break }; Start-Sleep -Milliseconds 40 }
        } else { $r.Add('E|il thread della finestra non stava eseguendo funzioni .NET') }
        foreach ($t in $rt.Threads) { if (-not $t.IsAlive -or $t.OSThreadId -eq $tid) { continue }; $f = @(Funzioni $t); if ($f.Count) { $r.Add('T|' + $t.OSThreadId + '|'); foreach ($d in $f | Select-Object -First 60) { $r.Add('F|' + $d) } } }
    } catch { $r.Add('E|' + $_.Exception.Message) }
    if ($dt) { $dt.Dispose() }
    [IO.File]::WriteAllLines($file + '.x', $r.ToArray()); Move-Item -LiteralPath ($file + '.x') -Destination $file -Force
}
function LeggiDaFuori($s, $f) {
    if (-not $s.P -or $s.P.HasExited -or -not (Test-Path -LiteralPath $pilaDll)) { return }
    $x = [RegVita]::Leggi([uint32]$s.P.Id); $h = $(if ($x) { $x.H } else { [RegFin]::Principali()[[uint32]$s.P.Id] }); if (-not $h) { return }
    $ps = Join-Path $env:SystemRoot ($(if ([RegFilm]::A32($s.P.Handle)) { 'SysWOW64' } else { 'System32' }) + '\WindowsPowerShell\v1.0\powershell.exe')
    $p = Start-Process -FilePath $ps -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $PSCommandPath + '"'), 'pila', [string]$s.P.Id, [string][RegFin]::Una($h).Thread, ('"' + $f + '"')) -WindowStyle Hidden -PassThru
    if ($p) { $null = $p.Handle; @{ T = (Get-Date); P = $p; F = $f; Letta = $null } }
}
# durante il blocco: fino a 3 letture, per vedere se resta nello stesso punto
function AvviaPila($s, $b) {
    if (-not $b.Cart -or $b.Fine -or $b.Pile.Count -ge 3) { return }
    if ($b.Pile.Count) { $u = $b.Pile[-1]; if (-not $u.P.HasExited -or ((Get-Date) - $u.T).TotalSeconds -lt $(if ($b.Pile.Count -eq 1) { 7 } else { 20 })) { return } }
    $x = LeggiDaFuori $s (Join-Path $b.Cart ('pila' + ($b.Pile.Count + 1) + '.tmp')); if ($x) { $b.Pile += $x }
}
# una lettura di prova, una volta per ogni apertura di TS Retail, in un momento tranquillo: cosi so se su questo PC funziona, e quando serve e gia pronta (la prima volta e lenta)
function ProvaPila($s, $ora) {
    if (-not $s.Prova) {
        if (-not $s.Nato -or ($ora - $s.Nato).TotalSeconds -lt 120 -or [RegW]::Tocchi([uint32]$s.P.Id, $ora.AddSeconds(-30).Ticks)[0]) { return }
        $s.Prova = LeggiDaFuori $s (Join-Path $dir 'pila_prova.tmp'); return
    }
    if ($s.Prova.F -and $s.Prova.P.HasExited) {
        $b = @{ Fine = $null; Pile = @($s.Prova) }; $x = @(LeggiPile $b); $e = $(if ($s.Prova.Letta) { $s.Prova.Letta.Errore } else { 'nessuna risposta' })
        RegScrivi ('prova: funzioni di ' + $s.Nome + ' ' + $(if ($x.Count) { 'lette, in ' + [math]::Round(($s.Prova.P.ExitTime - $s.Prova.T).TotalSeconds, 1) + ' secondi (' + $x[0].Fin.Count + ' nella finestra, altri ' + $x[0].Altri.Count + ' lavori)' } else { 'NON lette: ' + $e }))
        Remove-Item -LiteralPath $s.Prova.F, ($s.Prova.F + '.x') -Force; $s.Prova.F = ''
    }
}
# quello che hanno letto: le letture fatte quando il blocco era gia finito non servono
function LeggiPile($b) {
    foreach ($q in $b.Pile) {
        if ($q.Letta -or -not (Test-Path -LiteralPath $q.F)) { continue }
        $r = @{ Ora = $null; Fin = @(); Altri = @(); Prese = @(); Errore = '' }; $t = $null
        foreach ($l in [IO.File]::ReadAllLines($q.F)) {
            $c = $l.Substring(0, 1); $v = $l.Substring([math]::Min(2, $l.Length))
            if ($c -eq 'O') { $r.Ora = [datetime]::ParseExact($v, 'yyyy-MM-dd HH:mm:ss.fff', [Globalization.CultureInfo]::InvariantCulture) }
            elseif ($c -eq 'E') { $r.Errore = $v }
            elseif ($c -eq 'S') { $x = $v -split '\|'; $r.Prese += @{ H = [int64]$x[0]; Ip = $x[1]; Porta = [int]$x[2] } }
            elseif ($c -eq 'T') { $t = @{ Id = ($v -split '\|')[0]; Fin = $v -like '*|finestra'; F = New-Object System.Collections.Generic.List[string] }; if (-not $t.Fin) { $r.Altri += $t } }
            elseif ($c -eq 'F' -and $t) { $t.F.Add($v); if ($t.Fin) { $r.Fin = $t.F } }   # file del programma (vuoto se e di Windows o .NET)|funzione
        }
        $q.Letta = $r
    }
    @($b.Pile | Where-Object { $_.Letta -and $_.Letta.Fin.Count -and $_.Letta.Ora -and (-not $b.Fine -or $_.Letta.Ora -le $b.Fine) } | ForEach-Object { $_.Letta })
}
# chiude la presa di rete che TS Retail sta usando per parlare con il POS. Il numero lo ha gia letto chi guarda le funzioni; se no lo leggo adesso
function ChiudiPresaPos($s, $b, $pc) {
    foreach ($k in 1, 2) {
        $h = @(foreach ($l in @(LeggiPile $b)) { foreach ($x in $l.Prese) { if ($x.Ip -eq $pc.Ip -and $x.Porta -eq $pc.Porta) { $x.H } } }) | Select-Object -Unique
        foreach ($n in $h) { $e = [RegFilm]::ChiudiPresa($s.P.Handle, $n, $pc.Ip, $pc.Porta, $pc.Locale); if ($e -ne -1) { RegScrivi ('presa di rete ' + $n + ' di TS Retail con ' + $pc.Ip + ':' + $pc.Porta + ': ' + $(if ($e) { 'non riesco a chiuderla (' + $e + ')' } else { 'chiusa' })); return ($e -eq 0) } }
        if ($k -eq 1 -and $b.Cart) { $x = LeggiDaFuori $s (Join-Path $b.Cart ('pila' + ($b.Pile.Count + 1) + '.tmp')); if (-not $x) { break }; $b.Pile += $x; [void]$x.P.WaitForExit(15000) }
    }
    RegScrivi ('presa di rete di TS Retail con ' + $pc.Ip + ':' + $pc.Porta + ': non la trovo'); $false
}
$cornice = '^\||^(System|Microsoft|DevExpress|Infragistics|Telerik|log4net|NLog|Newtonsoft|RestSharp|FileHelpers)\.[^|]*\||\|(System|Microsoft|MS|DevExpress|DynamicClass)\.'   # Windows, .NET e le librerie dei componenti: la prima funzione che non e qui dentro e di TS Retail
function Corta($f) { ($f -replace '^[^|]*\|', '') -replace '\(.*$', '' }
function InChiaro($f) { $c = $f -split '\|', 2; $c[1] + $(if ($c[0] -and $c[0] -ne '?') { '   [' + $c[0] + ']' } else { '' }) }
# la finestra stava solo aspettando un tocco: in cima c e il giro dei messaggi di Windows, e sotto non ce n e un altro (se no e una funzione che lo fa girare lei mentre aspetta)
function Libero($fr) {
    $sotto = $false; $giri = 0; $prima = $false
    foreach ($f in $fr) { if ($f -notmatch $cornice) { $sotto = $true; continue }; $giro = $f -match 'RunMessageLoop\('; if ($giro) { $giri++; if (-not $sotto) { $prima = $true } }; if (-not $sotto -and $f -match 'MessageBox|ShowDialog|RunDialog|DoEvents') { return $false } }
    $prima -and $giri -eq 1
}
# i pezzi di TS Retail, dal nome del file o della funzione: per chi legge il rapporto
$parti = @(@('POSPayment|Protocol+o?17', 'la parte che parla con il POS'), @('CPICrane|Paypod', 'la parte della cassa automatica Paypod'), @('PrinterRT|FiscalPrinter|EpsonFp', 'la parte della stampante fiscale'), @('SyncDatabase|WebSync', 'la sincronizzazione dei dati'), @('Promotion', 'le promozioni'), @('Loyalty|GiftCard', 'le tessere fedelta'), @('TSReports|Printing', 'le stampe'), @('SecurityEngine|PrivacyLog', 'il controllo degli operatori'), @('ImportExport', 'importazione ed esportazione'), @('Barcode|BizerbaQR|LotModule', 'la lettura dei codici a barre'))
function Parte($fr) { foreach ($f in @($fr | Where-Object { $_ -notmatch $cornice } | Select-Object -First 8)) { $x = $f -replace '\(.*$', ''; foreach ($p in $parti) { if ($x -match $p[0]) { return ' (' + $p[1] + ')' } } }; '' }
# la prima funzione di TS Retail, e che cosa stava facendo in quel momento
function PuntoPila($fr) {
    $sopra = @(); $punto = ''; foreach ($f in $fr) { if ($f -notmatch $cornice) { $punto = $f; break }; $sopra += Corta $f }
    $t = $sopra -join "`n"
    $cosa = $(
        if ($t -match 'MessageBox|ShowDialog|Application\.RunDialog|ShowPopup') { 'aveva una finestra aperta e aspettava una risposta' }
        elseif (Libero $fr) { 'libero' }
        elseif ($t -match 'SqlClient|SNINative') { 'aspettava il database' }
        elseif ($t -match 'DevExpress\.Xpo') { 'preparava i dati letti dal database' }
        elseif ($t -match 'System\.Net\.') { 'aspettava una risposta dalla rete' }
        elseif ($t -match 'System\.IO\.Ports') { 'aspettava una porta seriale' }
        elseif ($t -match 'Diagnostics\.Process\.') { 'aspettava un altro programma' }
        elseif ($t -match 'Thread\.Sleep') { 'era in pausa, in un attesa scritta nel programma' }
        elseif ($t -match 'Threading\.(Monitor|WaitHandle|ManualResetEvent|SemaphoreSlim|Tasks\.|Thread\.Join|SpinWait|ReaderWriter)|Control\.(MarshaledInvoke|Invoke|WaitForWaitHandle)') { 'aspettava un altro suo lavoro, in un altro thread' }
        elseif ($t -match 'System\.IO\.|Win32Native') { 'lavorava su un file' }
        elseif ($t -match 'System\.Drawing|DevExpress\.(XtraGrid|XtraEditors|Utils\.Drawing|Skins)|Paint') { 'disegnava lo schermo' }
        elseif ($t -match 'InteropServices') { 'era dentro un componente esterno' }
        elseif ($t -match 'DoEvents|RunMessageLoop') { 'girava aspettando qualcosa' }
        else { 'stava lavorando' })
    @{ Punto = $punto; Cosa = $cosa; Sopra = $sopra }
}
# la lettura che conta (l ultima durante il blocco) e se il punto era sempre lo stesso
function DovePila($b) {
    $l = @(LeggiPile $b); if (-not $l.Count) { return }
    $x = @($l | Where-Object { (PuntoPila $_.Fin).Cosa -ne 'libero' }); if ($x.Count) { $l = $x }   # libero = in quel momento era gia ripartito
    $u = $l[-1]; $p = PuntoPila $u.Fin; $pa = $(if ($p.Punto) { Parte $u.Fin } else { '' })
    if ($p.Cosa -eq 'libero') { $p.Punto = ''; $pa = ''; $p.Cosa = $(if ($b.Cpu -ge 60) { 'stava lavorando, ma non sono riuscito a leggere in quale funzione' } else { 'non faceva niente, aspettava che toccassero' }) }
    $uguali = @($l | Where-Object { (@($_.Fin) -join '|') -eq (@($u.Fin) -join '|') }).Count -eq $l.Count
    @{ Punto = $p.Punto; Parte = $pa; Cosa = $p.Cosa; Fin = $u.Fin; Altri = $u.Altri; Ore = @($l | ForEach-Object { OraDi $_.Ora }); Uguali = $uguali; Quante = $l.Count }
}
# nel verdetto: solo quando la colpa e del programma. Se era fermo dentro una richiesta al database, la colpa e quella
function ConPila($s, $b, $r) {
    $b.Dove = DovePila $b; $d = $b.Dove
    # la parte POS di TS Retail 6.2 (funzione waitAnswer) chiede di continuo se e arrivato qualcosa, senza un tempo massimo e senza guardare se il collegamento e caduto: vista il 30/12/2026, dopo 4 minuti era ancora li
    if ($d -and $d.Punto -match 'waitAnswer' -and $r.Colpa -match 'POS' -and -not $r.Normale) { $r.Perche = $r.Perche.TrimEnd() + ' TS Retail la aspetta nella funzione ' + (Corta $d.Punto) + ', che chiede di continuo se e arrivato qualcosa' + $(if ($b.Cpu -ge 60) { ' (processore al ' + $b.Cpu + '%)' } else { '' }) + ' e non ha un tempo massimo: se la risposta non arriva non riparte piu da solo.' }
    if (-not $d -or -not $d.Punto -or $r.Normale -or $b.Crash -or $r.Colpa -notin 'TS RETAIL', 'DA VEDERE', 'PC LENTO', 'PROGRAMMA LOCALE', $s.Etichetta) { return }
    if ($d.Cosa -eq 'aspettava il database' -and $r.Colpa -eq 'TS RETAIL' -and $b.Tipo -eq 'nr') { $r.Colpa = 'DATABASE'; $r.Perche = 'TS Retail aspettava una risposta dal database (funzione ' + (Corta $d.Punto) + ').' + $r.Pos; return }
    $r.Perche = $r.Perche.TrimEnd() + $(if ($r.Perche -match '\.\s*$|\)\s*$') { ' ' } else { '. ' }) + 'Era nella funzione ' + (Corta $d.Punto) + $d.Parte + ': ' + $d.Cosa + '.'
}
# le righe per il rapporto, e il file con tutti i thread
function RighePila($s, $b) {
    $prog = $(if ($s.Etichetta -eq 'TS RETAIL') { 'TS Retail' } else { $s.Nome })
    $d = $b.Dove; if (-not $d) { $e = @($b.Pile | Where-Object { $_.Letta -and $_.Letta.Errore }) | Select-Object -First 1; if ($e) { '  non letto: ' + $e.Letta.Errore } elseif ($b.Pile.Count) { '  non letto in tempo: quando la lettura e finita il programma era gia ripartito o chiuso' }; return }
    '  Letto alle ' + ($d.Ore -join ', ') + $(if ($d.Quante -gt 1) { $(if ($d.Uguali) { ': sempre nello stesso punto' } else { ': il punto cambiava, stava girando in un ciclo o lavorando' }) } else { '' })
    '  Che cosa faceva: ' + $d.Cosa + $(if ($d.Punto) { ', funzione ' + (InChiaro $d.Punto) + $d.Parte } else { '' })
    if ($d.Punto) {
        $x = @(foreach ($f in $d.Fin) { if ($f -notmatch $cornice) { break }; Corta $f }); if ($x.Count) { '  In quel momento eseguiva: ' + ((@($x | Select-Object -First 4)) -join '  chiamata da  ') + $(if ($x.Count -gt 4) { ' ...' } else { '' }) }
        $x = @($d.Fin | Where-Object { $_ -notmatch $cornice }); if ($x.Count -gt 1) { '  Come ci e arrivato (solo le funzioni di ' + $prog + ', dalla piu vicina):'; foreach ($f in $x | Select-Object -Skip 1 -First 15) { '     ' + (InChiaro $f) }; if ($x.Count -gt 16) { '     ... altre ' + ($x.Count - 16) } }
    }
    # gli altri lavori aperti di TS Retail
    $n = 0; foreach ($t in $d.Altri) { $p = PuntoPila $t.F; if (-not $p.Punto -or ++$n -gt 8) { continue }; if ($n -eq 1) { '  Altri lavori aperti di ' + $prog + ':' }; '     ' + (Corta $p.Punto) + (Parte $t.F) + ': ' + $p.Cosa }
    '  (tutte le funzioni aperte, thread per thread: dove_era_fermo.txt)'
}
function FinePila($b) {
    foreach ($q in $b.Pile) { if (-not $q.P.HasExited -and -not $q.P.WaitForExit(6000)) { Stop-Process -Id $q.P.Id -Force } }
    $l = @(LeggiPile $b)
    if ($l.Count) {
        $r = @('Dove era fermo il programma durante il blocco: le funzioni .NET aperte, thread per thread (la prima riga e quella che stava eseguendo)', '')
        foreach ($x in $l) { $r += '===== ' + $x.Ora.ToString('dd/MM/yyyy HH:mm:ss.fff') + ' ====='; $r += 'thread della finestra:'; $r += @($x.Fin | ForEach-Object { '   ' + (InChiaro $_) }); foreach ($t in $x.Altri) { $r += 'thread ' + $t.Id + ':'; $r += @($t.F | ForEach-Object { '   ' + (InChiaro $_) }) }; $r += '' }
        Set-Content -LiteralPath (Join-Path $b.Cart 'dove_era_fermo.txt') -Value $r -Encoding UTF8
    }
    foreach ($q in $b.Pile) { Remove-Item -LiteralPath $q.F, ($q.F + '.x') -Force }
}

# gli ultimi 12 tocchi prima del problema, una foto per tocco, in una sola immagine. Da i numeri dei tocchi, per scriverli anche nella cronologia
function SalvaTocchi($cart, $quando) {
    $id = @([RegFilm]::Scegli($quando.AddMinutes(-3), $quando.AddSeconds(2), 12)); if (-not $id.Count) { return }
    $att = @{}; foreach ($e in $attivita.ToArray()) { if ($e.Id) { $att[[long]$e.Id] = $e } }
    $te = @(foreach ($i in $id) { $e = $att[[long]$i]; $n = $(if ($e) { NomeTocco $e } else { '' }); (New-Object DateTime ([long]$i)).ToString('HH:mm:ss') + $(if ($n) { '  ' + $n } else { '' }) })
    if ([RegFilm]::Componi((Join-Path $cart 'tocchi_prima.jpg'), [long[]]$id, [string[]]$te)) { $id }
}
function FotoTocco($b, $e) { $k = $(if ($e.Id -and $b.Tocchi) { [array]::IndexOf([long[]]$b.Tocchi, [long]$e.Id) } else { -1 }); if ($k -ge 0) { ' (foto ' + ($k + 1) + ')' } else { '' } }

# --- raccolta delle prove e rapporto ---
# registri scritti da TS Retail stesso (solo lettura): ultime righe dei file toccati negli ultimi 15 minuti, senza password e numeri di carta
$cartLog = $null
function LogProgramma($b) {
    if ($null -eq $script:cartLog) { $script:cartLog = @(@(CartelleCassa) + @(Get-ChildItem -Path (Join-Path $env:LOCALAPPDATA '*TeamSystem*'), (Join-Path $env:APPDATA '*TeamSystem*') -Directory | ForEach-Object { $_.FullName })) }
    $out = New-Object System.Collections.Generic.List[string]
    $lim = (Get-Date).AddMinutes(-15)
    $file = @(foreach ($c in @($cartLog) + @($(if ($fpm.Conf) { Split-Path $fpm.Conf }))) { Get-ChildItem -LiteralPath $c -Recurse -File | Where-Object { $_.LastWriteTime -gt $lim -and $_.Length -gt 0 -and ($_.Extension -in '.log', '.err', '.trc' -or ($_.Extension -in '.txt', '.xml', '.json' -and $_.FullName -match 'log|trace|errori|error|POSConfig|POSPayment')) } }) | Sort-Object LastWriteTime -Descending | Select-Object -First 6
    foreach ($f in $file) {
        try {
            $fs = New-Object IO.FileStream($f.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
            $n = [int][math]::Min(60KB, $fs.Length); [void]$fs.Seek(-$n, [IO.SeekOrigin]::End); $y = New-Object byte[] $n; $n = $fs.Read($y, 0, $n); $fs.Close()
            $da = 0; if ($n -ge 60KB) { while ($da -lt $n -and $y[$da] -ne 10) { $da++ } }   # (dalla prima riga intera)
            $t = $(try { (New-Object Text.UTF8Encoding($false, $true)).GetString($y, $da, $n - $da) } catch { [Text.Encoding]::Default.GetString($y, $da, $n - $da) })
            $t = $t -replace '\x00+', '' -replace '[\x01-\x08\x0B\x0C\x0E-\x1F\uFEFF]', ' '   # il registro del POS e pieno di zeri
            # l esito dell ultimo pagamento, se e quello di questo blocco: E = normale, V = con il cambio valuta; 00 = riuscito
            if ($f.Name -like 'POSLog*' -and $b.Attesa -and $b.Attesa.Tipo -eq 'POS' -and $b.Attesa.Risposta -and $f.LastWriteTime -ge $b.Attesa.Risposta.AddSeconds(-2)) {
                $u = $t.Substring([math]::Max(0, $t.LastIndexOf('Invio richiesta di pagamento')))
                if ($u -match 'Answer String:\s*\d{8}0([A-Z])(\d\d)') { $b.Valuta = $Matches[1] -eq 'V'; $b.EsitoLog = $Matches[2]; if ($u -match 'Invio richiesta di pagamento[^\d\r\n]*([\d.,]+)') { $b.ImportoLog = $Matches[1] } }
            }
            $out.Add('===== ' + $f.FullName + ' (modificato alle ' + $f.LastWriteTime.ToString('HH:mm:ss') + ') =====')
            foreach ($r in @($t.TrimEnd() -split "`r?`n" | Select-Object -Last 80)) { $out.Add((($r.TrimEnd() -replace '(?i)(password|passwd|pwd|secret|token)("?\s*[=:]\s*"?)[^;,\s"]+', '$1$2***') -replace '\b(\d{6})\d{5,9}(\d{4})\b', '$1*****$2')) }
            $out.Add('')
        } catch { }
    }
    if ($out.Count) { Set-Content -LiteralPath (Join-Path $b.Cart 'log_programma.txt') -Value $out -Encoding UTF8 }
    $b.Log = @($file | ForEach-Object { $_.Name + ' (' + $_.LastWriteTime.ToString('HH:mm:ss') + ')' })
}
# chi usa processore e disco adesso (2 secondi), e come stava il PC durante il blocco
function FotoPc($s, $b) {
    $t0 = Get-Date; $prima = @{}; foreach ($q in Get-Process) { $prima[$q.Id] = $q.TotalProcessorTime.TotalMilliseconds }
    $io0 = @{}; foreach ($q in Get-CimInstance Win32_Process -Property ProcessId, ReadTransferCount, WriteTransferCount) { $io0[[int]$q.ProcessId] = [double]$q.ReadTransferCount + [double]$q.WriteTransferCount }
    Start-Sleep -Seconds 2
    $dopo = @(Get-Process); $ms = ((Get-Date) - $t0).TotalMilliseconds; $n = [Environment]::ProcessorCount
    $u = @(foreach ($q in $dopo) { if ($prima.ContainsKey($q.Id)) { [pscustomobject]@{ Id = $q.Id; Nome = $q.ProcessName; Cpu = [math]::Round(($q.TotalProcessorTime.TotalMilliseconds - $prima[$q.Id]) / $ms / $n * 100, 1) } } })
    $io = @(foreach ($q in Get-CimInstance Win32_Process -Property ProcessId, Name, ReadTransferCount, WriteTransferCount) { if ($io0.ContainsKey([int]$q.ProcessId)) { [pscustomobject]@{ Id = [int]$q.ProcessId; Nome = $q.Name -replace '\.exe$'; MB = [math]::Round(([double]$q.ReadTransferCount + [double]$q.WriteTransferCount - $io0[[int]$q.ProcessId]) / 1MB / ($ms / 1000), 1) } } })
    $top = @($u | Sort-Object Cpu -Descending | Select-Object -First 5); $tio = @($io | Sort-Object MB -Descending | Where-Object { $_.MB -ge 0.1 } | Select-Object -First 4)
    $x = @($top | Where-Object { $_.Id -ne $s.P.Id }) | Select-Object -First 1; if ($x -and $x.Cpu -ge 10) { $b.TopCpu = $x.Nome + ' (' + $x.Cpu + '%)' }
    if ($tio.Count) { $b.TopDisco = $tio[0].Nome + ' (' + $tio[0].MB + ' MB al secondo)' }
    $mio = @($u | Where-Object { $_.Id -eq $s.P.Id }) | Select-Object -First 1; if ($mio -and $b.Cpu -lt 0) { $b.Cpu = [math]::Round($mio.Cpu * $n) }
    $m = [RegPc]::Media($b.Inizio, (Get-Date)); $m0 = [RegPc]::Media($b.Inizio.AddMinutes(-10), $b.Inizio)
    $b.Pc = @(('Durante il blocco: processore ' + $m[0] + '% in media (massimo ' + $m[1] + '%), disco occupato ' + $m[2] + '% (massimo ' + $m[3] + '%), memoria libera almeno ' + $m[4] + ' MB su ' + [RegPc]::RamTot + ' MB, C libero ' + [math]::Round((Get-PSDrive C).Free / 1GB, 1) + ' GB'),
        ('Nei 10 minuti prima: processore ' + $m0[0] + '%, disco occupato ' + $m0[2] + '%, memoria libera almeno ' + $m0[4] + ' MB'),
        ('Programmi che usano piu processore: ' + (@($top | ForEach-Object { $_.Nome + ' ' + $_.Cpu + '%' }) -join ', ')))
    if ($tio.Count) { $b.Pc += 'Programmi che leggono e scrivono di piu: ' + (@($tio | ForEach-Object { $_.Nome + ' ' + $_.MB + ' MB/s' }) -join ', ') }
    $al = @(foreach ($e in ([RegFin]::Principali()).GetEnumerator()) { if ($e.Key -ne $s.P.Id -and [RegFin]::NonRisponde($e.Value)) { (Get-Process -Id $e.Key).ProcessName } }) | Where-Object { $_ -ne 'dwm' }   # (dwm: e la copia bianca della finestra bloccata, la fa Windows)
    if ($al.Count) { $b.Pc += 'Altri programmi bloccati nello stesso momento: ' + ($al -join ', ') }
    $sq = @(Get-Service -Name 'MSSQL*' | ForEach-Object { $_.Name + ' ' + $_.Status }); if ($sq.Count) { $b.Pc += 'SQL su questo PC: ' + ($sq -join ', ') }
}
# problemi di SQL adesso e negli ultimi minuti (solo sul PC con il database): li legge una attivita di Windows che ha i permessi
function SqlAdessoDaSystem {
    if (-not $sqlQui) { return @() }
    $f = Join-Path $dir 'sql_adesso.txt'; $t0 = Get-Date
    Start-ScheduledTask -TaskName 'Problemi SQL cassa'; if (-not $?) { return @() }
    for ($i = 0; $i -lt 24; $i++) { Start-Sleep -Milliseconds 500; $x = Get-Item -LiteralPath $f; if ($x -and $x.LastWriteTime -gt $t0) { return @(Get-Content -LiteralPath $f -Encoding UTF8 | Where-Object { $_ }) } }
    @()
}
function EventiWindows($s, $da) {
    if ($s.Nato -and $s.Nato -gt $da) { $da = $s.Nato }
    # errori di Windows; quelli del programma di cassa interi (servono a chi lo ha scritto)
    $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application', 'System'; Level = 1, 2; StartTime = $da } -MaxEvents 12)
    foreach ($e in $ev) {
        $m = ([string]$e.Message -replace '\s+', ' ').Trim(); $suo = $m -match [regex]::Escape($s.Nome)
        $n = $(if ($suo) { 3000 } else { 220 })
        '  ' + $e.TimeCreated.ToString('HH:mm:ss') + ' ' + $e.ProviderName + ' (' + $e.Id + '): ' + $m.Substring(0, [math]::Min($n, $m.Length))
    }
}
function AvviaDump($s, $b) {
    if ($b.Dump -or -not $s.P -or $s.P.HasExited) { return }
    $fc = Join-Path $dir 'copie_oggi.txt'; $g = (Get-Date).ToString('yyyy-MM-dd'); $c = @(Get-Content -LiteralPath $fc); $oggi = $(if ($c.Count -eq 2 -and $c[0] -eq $g) { [int]$c[1] } else { 0 })
    $libero = (Get-PSDrive C).Free / 1GB
    # 3 al giorno; fino a 6 per i blocchi lunghi o segnalati (riprovo finche il blocco dura)
    $lungo = $b.Segnalato -or $b.Tipo -eq 'taskmgr' -or ((Get-Date) - $b.Inizio).TotalSeconds -ge 25
    if ($oggi -ge $(if ($lungo) { 6 } else { 3 })) { if ($lungo) { $b.Dump = 'non fatta: gia ' + $oggi + ' oggi' }; return }
    if ($libero -lt 10) { $b.Dump = 'non fatta: poco spazio su C (' + [math]::Round($libero, 1) + ' GB)'; return }
    $pd = ProcDump
    if (-not $pd) { $b.Dump = 'non fatta: ProcDump non disponibile'; return }
    $b.DumpFile = Join-Path $b.Cart ($s.Nome + '_' + (Get-Date -Format 'HHmmss') + '.dmp')
    # -r: copia la memoria da un clone, il programma non viene fermato
    $b.DumpProc = Start-Process -FilePath $pd -ArgumentList @('-accepteula', '-ma', '-r', [string]$s.P.Id, ('"' + $b.DumpFile + '"')) -WindowStyle Hidden -PassThru
    $b.Dump = 'in corso'; @($g, [string]($oggi + 1)) | Set-Content -LiteralPath $fc -Encoding ASCII
}
function FineDump($b) {
    if ($b.DumpProc) { if (-not $b.DumpProc.WaitForExit(90000)) { Stop-Process -Id $b.DumpProc.Id -Force } }
    if ($b.DumpFile) { $x = Get-Item -LiteralPath $b.DumpFile; $b.Dump = $(if ($x) { $x.Name + ' (' + [math]::Round($x.Length / 1MB) + ' MB, copia della memoria del programma durante il blocco: si apre con WinDbg o Visual Studio; nello zip per l assistenza sta nel file Memoria_cassa)' } else { 'non riuscita' }) }
}
# tutto in ordine di tempo: tocchi alla cassa, messaggi, dati scambiati con POS / stampante / Paypod / database
function Cronologia($s, $b, $fine) {
    $da = $b.Inizio.AddMinutes(-3); $prog = $(if ($s.Etichetta -eq 'TS RETAIL') { 'TS Retail' } else { $s.Nome })
    $v = New-Object System.Collections.Generic.List[object]
    foreach ($x in @(Attivita $da $fine)) { $v.Add([pscustomobject]@{ T = $x.T; R = 'CASSA   ' + $x.Testo + $(if ($n = NomeTocco $x) { '  -> ' + $n } else { '' }) + (FotoTocco $b $x) }) }
    # tocchi dati mentre la finestra era bloccata: nessuno li ha ricevuti, si sa solo l ora
    foreach ($q in @([RegW]::Persi($b.Inizio.Ticks, $fine.Ticks) | Select-Object -First 40)) { $v.Add([pscustomobject]@{ T = [datetime][long]$q; R = 'CASSA   toccano lo schermo, ma la finestra e bloccata e non risponde' }) }
    $altri = 0; $fatti = @([RegNet]::Fatti($da, $fine)); $quanti = @{}; $visti = @{}; $saltati = @{}
    # scambi tutti uguali con un apparecchio, almeno 10 volte (TS Retail che chiede lo stato di continuo): i primi 2, gli ultimi 4 e quanti altri. Il resto si vede (se piu di 40: i primi 6 e gli ultimi 30)
    foreach ($f in $fatti) { if (-not $f.Testo) { $k = $f.Ip + '|' + $f.Out + '|' + $f.In; $quanti[$k] = 1 + [int]$quanti[$k] } }
    foreach ($f in $fatti) { if (-not $f.Testo -and $quanti[$f.Ip + '|' + $f.Out + '|' + $f.In] -lt 10) { $quanti[$f.Ip] = 1 + [int]$quanti[$f.Ip] } }
    foreach ($f in $fatti) {
        $q = ChiE $f.Ip $f.Porta; $disp = [RegNet]::Nomi.ContainsKey($f.Ip)
        if ($disp -and -not $f.Testo) {
            $k = $f.Ip + '|' + $f.Out + '|' + $f.In; $n = $quanti[$k]; $primi = 2; $ultimi = 4; if ($n -lt 10) { $k = $f.Ip; $n = $quanti[$k]; $primi = 6; $ultimi = 30 }
            $visti[$k] = 1 + [int]$visti[$k]
            if ($n -gt $primi + $ultimi + 3 -and $visti[$k] -gt $primi -and $visti[$k] -le $n - $ultimi) { $kk = $f.Ip + '|' + $primi; if (-not $saltati[$kk]) { $saltati[$kk] = 1; $v.Add([pscustomobject]@{ T = $f.Da; R = 'RETE    ... con ' + $q.Nome + $(if ($primi -eq 2) { ' altre ' + ($n - 6) + ' volte lo stesso' } else { ' ' + ($n - 36) + ' righe saltate' }) + ' (domande e risposte continue)' }) }; continue }
        }
        # database, Internet e programmi locali parlano di continuo: solo da 20 secondi prima del blocco, e non piu di 30 righe
        if (-not $disp -and -not ($f.Testo -match 'NON|ALTRO')) { if ($f.A -lt $b.Inizio.AddSeconds(-20)) { continue }; $altri++; if ($altri -gt 30) { continue } }
        $chi = $q.Nome + $(if ($f.Porta) { ' (' + $f.Ip + ':' + $f.Porta + ')' } else { ' (' + $f.Ip + ')' })
        $chiParla = $prog; if ($f.Pid -and $s.P -and $f.Pid -ne $s.P.Id) { $pn = NomePid $f.Pid; if ($pn) { $chiParla = $pn } }
        if ($f.Testo) { $t = $chi + ': ' + $f.Testo }
        elseif ($f.Out -gt 0 -and $f.In -gt 0) { $t = $chiParla + ' <-> ' + $chi + ': mandati ' + $f.Out + ', ricevuti ' + $f.In + ' byte' }
        elseif ($f.Out -gt 0) { $t = $chiParla + ' --> ' + $chi + ': ' + $f.Out + ' byte' }
        else { $t = $chi + ' --> ' + $chiParla + ': ' + $f.In + ' byte' }
        if (($f.A - $f.Da).TotalSeconds -ge 3) { $t += ' (fino alle ' + (OraDi $f.A) + ')' }
        if ($q.Tipo -eq 'POS' -and -not $f.Testo -and -not ($f.Out -gt 0 -and $f.In -gt 0)) { $t += $(if ($f.In -eq 3 -or $f.Out -eq 3) { ' (= ricevuto)' } elseif ([RegNet]::Avanza($f)) { ' (= avviso, non e l esito)' } elseif ([RegNet]::Esito($f)) { ' (= ESITO)' } else { '' }) }
        $v.Add([pscustomobject]@{ T = $f.Da; R = 'RETE    ' + $t })
    }
    # scontrini passati da EpsonFpMate (solo nomi e orari), gli ultimi 40 fatti
    foreach ($f in @([RegPasso]::Fatti($da, $fine) | Where-Object { $(if ($_.Esito) { $_.Cosa -ne 'via' } else { ScontrinoFile $_ }) } | Select-Object -Last 40)) {
        $v.Add([pscustomobject]@{ T = $f.T; R = 'SCONTR  ' + $(if ($f.Esito) { 'EpsonFpMate scrive l esito: ' } elseif ($f.Cosa -eq 'via') { 'tolto dalla cartella degli scontrini: ' } else { 'TS Retail lascia a EpsonFpMate: ' }) + $f.File + $(if ($f.Byte -ge 0) { ' (' + $f.Byte + ' byte)' } else { '' }) })
    }
    $v.Add([pscustomobject]@{ T = $b.Inizio; R = '******  ' + $b.Motivo })
    if ($b.Fine) { $v.Add([pscustomobject]@{ T = $b.Fine; R = '******  ' + $b.FineTesto }) }
    @($v | Sort-Object T | ForEach-Object { '  ' + $_.T.ToString('HH:mm:ss.f') + '  ' + $_.R })
}
# una riga per chi gestisce il negozio
function CosaFare($colpa) {
    if ($colpa -like '*CAMBIO VALUTA') { return 'sul POS cerca nel menu "Abilitazione DCC", scegli DISATTIVO e conferma con il tasto verde; se non la trovi chiedi alla banca di disattivare il DCC (cambio valuta) su questo terminale. Senza, il POS manda sempre l esito normale. A TeamSystem chiedi di leggere anche l esito con il cambio valuta (nel protocollo 17 ha il codice V invece di E), e manda il file dell opzione 4, poi 4.' }
    if ($colpa -like 'TS RETAIL*') { return 'manda a TeamSystem il file che si crea con l opzione 4, poi 4: dentro c e l ora esatta e quello che serve a loro.' }
    if ($colpa -like 'RETE*') { return 'guarda se l apparecchio e acceso e se il cavo di rete e attaccato, anche allo switch. Se ha cambiato IP correggilo: opzione 3, poi 2.' }
    if ($colpa -like '*ESITO NON ARRIVATO') { return 'chiama l assistenza del POS e di loro data e ora: il terminale ha finito ma l esito non e arrivato alla cassa. Guarda anche se il display del POS chiede ancora qualcosa (per esempio la seconda copia). A TeamSystem chiedi un tempo massimo di attesa e la richiesta dell ultimo esito al POS: nel protocollo 17 dei POS c e gia (comando G).' }
    if ($colpa -like 'POS*') { return 'se succede con clienti che hanno finito di pagare, riavvia il POS; se si ripete chiama l assistenza del POS e di loro data e ora.' }
    if ($colpa -like 'EPSONFPMATE*') { return 'guarda EpsonFpMate (icona vicino all orologio): se e chiuso aprilo dal desktop o riavvia il PC, se ha un messaggio aperto dietro la cassa rispondi. Se si ripete manda a TeamSystem il file dell opzione 4, poi 4.' }
    if ($colpa -like 'STAMPANTE*') { return 'guarda carta, coperchio e display della stampante fiscale; se si ripete chiama chi la segue.' }
    if ($colpa -like 'PAYPOD*') { return 'guarda lo schermo e i lettori della cassa automatica; se si ripete chiama l assistenza Paypod con data e ora.' }
    if ($colpa -like 'DATABASE*') { return 'sul PC principale guarda i problemi registrati (opzione 4, poi 5): dicono quale cassa blocca le altre. Poi manda a TeamSystem il file dell opzione 4, poi 4.' }
    if ($colpa -like 'FIREWALL*') { return 'rilancia FAI TUTTO (opzione 1) su questo PC.' }
    if ($colpa -like 'PC LENTO*') { return 'lancia la diagnosi (opzione 4, poi 1) con il negozio aperto: dice quale programma rallenta il PC.' }
    if ($colpa -like 'MESSAGGIO*') { return 'niente, bastava rispondere alla finestra aperta.' }
    if ($colpa -like 'INTERNET*') { return 'guarda se Internet e la VPN del negozio funzionano.' }
    ''
}
function ScriviRapporto($s, $b) {
    $fine = $(if ($b.Fine) { $b.Fine } else { Get-Date }); $b.Verd = Verdetto $s $b
    $r = New-Object System.Collections.Generic.List[string]
    $r.Add('CAUSA PROBABILE: ' + $b.Verd.Colpa)
    $r.Add('Perche: ' + $b.Verd.Perche)
    $fn = Join-Path $b.Cart 'nota.txt'; if (Test-Path -LiteralPath $fn) { $r.Add('Chi era alla cassa dice: ' + ((@(Get-Content -LiteralPath $fn -Encoding UTF8)) -join ' ')) }
    $x = $(if ($b.Fare) { $b.Fare } else { CosaFare $b.Verd.Colpa })
    if ($b.Verd.Colpa -like 'POS*' -and $b.Dove -and $b.Dove.Punto -match 'waitAnswer' -and $x -notmatch 'TeamSystem') { $x += ' Manda anche a TeamSystem il file che si crea con l opzione 4, poi 4: senza un tempo massimo la cassa resta ferma ogni volta che un messaggio del POS si perde.' }
    if ($x) { $r.Add('Cosa fare: ' + $x) }
    $r.Add('')
    $r.Add('Negozio:      ' + (NomeNegozio) + '    PC: ' + $env:COMPUTERNAME + '    (utente ' + $env:USERNAME + ')')
    $r.Add('Cosa:         ' + $b.Motivo)
    $r.Add('Quando:       dalle ' + $b.Inizio.ToString('dd/MM/yyyy HH:mm:ss') + $(if ($b.Fine) { ' alle ' + (OraDi $b.Fine) + ' (' + [int]($b.Fine - $b.Inizio).TotalSeconds + ' secondi)' } else { ' (ancora in corso alle ' + (OraDi $fine) + ')' }))
    if ($b.Prima) { $r.Add('Prima:        ' + $b.Prima) }
    if ($b.Fine) { $r.Add('Come finisce: ' + $b.FineTesto) }
    $u = UltimaAzione $s $b.Inizio $false
    if ($u) { $r.Add('Ultima cosa fatta alla cassa: ' + (OraDi $u.T) + ' ' + $u.Testo + $(if ($n = NomeTocco $u) { '  -> ' + $n } else { '' }) + $(if ($b.UltTocco -and $b.UltTocco -eq $u) { '   (cerchio rosso nella foto' + $(if ((FotoTocco $b $u) -match '\d+') { ' ' + $Matches[0] + ' di tocchi_prima.jpg' } else { '' }) + ')' } else { '' })) }
    if ($b.Dove) { $r.Add('Dentro il programma: ' + $b.Dove.Cosa + $(if ($b.Dove.Punto) { ', nella funzione ' + (Corta $b.Dove.Punto) + $b.Dove.Parte } else { '' })) }
    $r.Add('Programma:    ' + $s.Nome + $(if ($s.Versione) { ' versione ' + $s.Versione } else { '' }) + '   ' + $s.Path)
    $r.Add('Aperto dalle: ' + $s.Avviato + '    Finestra: ' + $s.Titolo)
    $r.Add(''); $r.Add('--- Cosa e successo, in ordine (3 minuti prima, fino alla fine) ---')
    foreach ($x in @(Cronologia $s $b $fine)) { $r.Add($x) }
    if ([RegNet]::Negato) { $r.Add('  (i byte scambiati non si vedono: questo utente di Windows non e amministratore)') }
    $x = @(RighePila $s $b); if ($x.Count) { $r.Add(''); $r.Add('--- Dove era fermo, dentro il programma ---'); foreach ($y in $x) { $r.Add($y) } }
    $r.Add(''); $r.Add($(if ($b.Lasciato) { '--- Il programma, subito dopo ---' } else { '--- Il programma durante il blocco ---' }))
    if ($b.Stato.Count) { foreach ($x in $b.Stato) { $r.Add($x) } } else { $r.Add('programma gia chiuso') }
    if ($b.Modale) { $r.Add('Finestra che aspetta una risposta: ' + $b.Modale) }
    if ($b.Fin.Count) { $r.Add('Finestre aperte:'); foreach ($x in $b.Fin) { $r.Add('  ' + $x) } }
    if ($b.ListaAttese.Count) { $r.Add('Collegamenti che aspettavano una risposta:'); foreach ($x in $b.ListaAttese) { $r.Add('  ' + $x.Nome + ' (' + $x.Ip + ':' + $x.Porta + ') dalle ' + (OraDi $x.Dal) + ', aspetta: ' + $x.Cosa) } }
    $r.Add(''); $r.Add('--- Apparecchi della cassa in rete ---')
    if (-not $bersagli.Count) { $r.Add('  nessuno impostato: opzione 3 > 2') }
    foreach ($x in [RegNet]::Bersagli) { $r.Add('  ' + ([string]$x.Nome).PadRight(27) + ' ' + ([string]$x.Ip).PadRight(17) + (StatoBers $x) + $(if ([RegNet]::Pagina($x.Ip, $b.Inizio.AddMinutes(-3))) { '   (gli parla anche una pagina web aperta su questo PC: qui sopra non la scrivo)' } else { '' }) + $(if ($x.MacPrima) { '   ATTENZIONE: due apparecchi con lo stesso IP? scheda ' + $x.Mac + ', prima ' + $x.MacPrima } else { '' })) }
    if ($posTs) {
        $r.Add(''); $r.Add('--- Il POS nelle impostazioni di TS Retail (' + (Split-Path $posTs.File -Leaf) + ') ---'); $r.Add('  ' + ($posTs.Righe -join '   '))
        if ($posTs.Righe -match '^ENABLE_LOG_FILE\s*=\s*false') { $r.Add('  Il registro del POS di TS Retail e spento (ENABLE_LOG_FILE): acceso, TeamSystem vedrebbe che cosa si dicono il POS e il programma') }
    }
    if ($fpm.In.Count) { $r.Add(''); $r.Add('--- EpsonFpMate (passa gli scontrini alla stampante) ---'); foreach ($x in @(StatoFpMate)) { $r.Add('  ' + $x) } }
    if ($b.Fw.Count) { $r.Add(''); $r.Add('--- Bloccati dal firewall di Windows (da chi -> porta di questo PC) ---'); foreach ($x in $b.Fw) { $r.Add('  ' + $x) } }
    if ($b.Sql.Count) { $r.Add(''); $r.Add('--- Database (SQL su questo PC) in quel momento ---'); foreach ($x in $b.Sql) { $r.Add('  ' + $x) } }
    $r.Add(''); $r.Add('--- PC ---'); foreach ($x in $b.Pc) { $r.Add($x) }
    if ($b.Eventi.Count) { $r.Add(''); $r.Add('--- Errori di Windows ---'); foreach ($x in $b.Eventi) { $r.Add($x) } }
    $r.Add(''); $r.Add('--- File in questa cartella ---')
    if ($b.Foto) { $r.Add('schermo.jpg: foto dello schermo ' + $(if ($b.Lasciato) { 'poco dopo' } else { 'durante il blocco' })) }
    if ($b.Tocchi.Count) { $r.Add('tocchi_prima.jpg: lo schermo a ogni tocco, gli ultimi ' + $b.Tocchi.Count + ' prima del problema (cerchio rosso = dove hanno toccato; il numero e quello scritto nella cronologia)') }
    if (Test-Path -LiteralPath (Join-Path $b.Cart 'dove_era_fermo.txt')) { $r.Add('dove_era_fermo.txt: le funzioni aperte di tutti i thread del programma, per chi lo ha scritto') }
    if ($b.Log.Count) { $r.Add('log_programma.txt: ultime righe dei registri del programma: ' + ($b.Log -join ', ')) }
    if ($b.Dump) { $r.Add('Copia della memoria: ' + $b.Dump) }
    $r | Set-Content -LiteralPath (Join-Path $b.Cart 'RAPPORTO.txt') -Encoding UTF8
}
function NuovoBlocco($s, $tipo, $motivo, $inizio) {
    @{ Tipo = $tipo; Motivo = $motivo; Inizio = $inizio; Fine = $null; FineTesto = ''; Esito = ''; Cart = ''; UltTocco = $null; Raccolto = $false; TopCpu = ''; TopDisco = ''; Foto = $false; Attesa = $null; ListaAttese = @(); Fin = @(); Modale = ''; Cpu = -1; Stato = @(); Pc = @(); Fw = @(); FwDisp = ''; Sql = @(); Eventi = @(); Log = @(); Dump = ''; DumpProc = $null; DumpFile = ''; Crash = ''; Verd = $null; Pile = @(); Dove = $null; Tocchi = @(); ProveDal = $null; Insiste = $null; PosFinito = $false; Valuta = $false; EsitoLog = ''; ImportoLog = ''; Lasciato = $null; Fare = ''; Proposto = $false; Volte = 0; PropostoAlle = $null; Staccato = $null; Segnalato = $false; Nato = $s.Nato; NrDal = $(if ($tipo -eq 'nr') { $inizio } else { $null }); Prima = '' }
}
function Apri($s, $tipo, $motivo, $inizio, $gia) {
    $b = $(if ($gia) { $gia } else { NuovoBlocco $s $tipo $motivo $inizio })
    $s.B = $b; [RegNet]::Veloce = $true
    $vivo = -not $s.P.HasExited
    $b.ListaAttese = @(Attese); if (-not $b.ListaAttese.Count -and -not $vivo) { $b.ListaAttese = @($s.UltAttese) }
    $b.ListaAttese = @(TogliSfondo $b.ListaAttese $inizio $b.Nato)
    $b.Attesa = AttesaDelBlocco @(AtteseDel $b $inizio $b.ListaAttese) $inizio ($tipo -ne 'nr')
    if ($vivo) {
        $pids = New-Object 'System.Collections.Generic.HashSet[uint32]'; [void]$pids.Add([uint32]$s.P.Id)
        $x = [RegVita]::Leggi([uint32]$s.P.Id); $pr = $(if ($x) { [RegFin]::Una($x.H) })
        foreach ($f in [RegFin]::Elenco($pids)) {
            $t = @('', ''); if (($f.Figlia -or $f.Classe -eq '#32770') -and -not ($x -and $x.Bloccata)) { $t = [RegFin]::Testi($f.H, 700) }
            $riga = '"' + $f.Titolo + '" ' + $f.L + 'x' + $f.A + $(if (-not $f.Abilitata) { ' (ferma: aspetta un altra finestra)' } else { '' }) + $(if ($t[0]) { ': ' + $t[0] } else { '' }) + $(if ($t[1]) { '  ' + $t[1] } else { '' })
            $b.Fin += $riga
            # la domanda aperta: una finestra dello stesso thread, abbastanza grande, mentre la principale e ferma ad aspettarla (non il display del cliente o le finestre invisibili)
            if ($pr -and -not $pr.Abilitata -and $f.Figlia -and $f.Abilitata -and $f.H -ne $pr.H -and $f.Thread -eq $pr.Thread -and $f.L -ge 80 -and $f.A -ge 40) { $b.Modale = $riga }
        }
    }
    # aspetta il POS o stampa lo scontrino: succede a ogni vendita, il PC non deve rallentare per questo. Le prove le raccolgo solo se dura troppo o se il POS ha gia risposto
    if ($tipo -eq 'nr' -and ((AttesaCliente $b) -or (SiApre $s $b) -or (StaStampando $b))) { return }
    Raccogli $s $b
}
# le prove: foto dello schermo, stato del PC, firewall, database, registri del programma, e il rapporto
# ultima cosa fatta alla cassa prima del problema (tocco, tasto, lettore di codici a barre)
function UltimaAzione($s, $quando, $soloTocchi) {
    $x = $null; foreach ($e in $attivita.ToArray()) { if ($e.T -gt $quando.AddSeconds(1.5)) { continue }; if ($e.Testo -match '^(clic|tocco)' -and $e.Testo -match (' su ' + [regex]::Escape($s.Nome) + ' ')) { $x = $e } elseif (-not $soloTocchi -and $e.Testo -match '^(tasto|scritti)') { $x = $e } }
    $x
}
function NomeTocco($e) { if ($e.Elem) { return $e.Elem }; $n = ''; if ($e.Id -and [RegNome]::Nomi.TryGetValue([long]$e.Id, [ref]$n)) { $n } else { '' } }
function CreaCartella($s, $b) {
    if ($b.Cart) { return }
    $c0 = 'blocco_' + $b.Inizio.ToString('yyyy-MM-dd_HH-mm-ss') + '_' + $s.Nome; $c = $c0; for ($i = 2; Test-Path -LiteralPath (Join-Path $dir $c); $i++) { $c = $c0 + '_' + $i }
    $b.Cart = Join-Path $dir $c; New-Item -ItemType Directory -Force -Path $b.Cart | Out-Null
    $b.UltTocco = UltimaAzione $s $b.Inizio $true
    # il tocco e gia nella foto fatta in quel momento (tocchi_prima.jpg). Su quella di adesso il cerchio cadrebbe fuori posto: la finestra "Non risponde" Windows la ridisegna piu piccola
    $c = $b.UltTocco; if ($c -and $c.Id -and @([RegFilm]::Scegli($b.Inizio.AddMinutes(-3), $b.Inizio.AddSeconds(2), 12)) -contains [long]$c.Id) { $c = $null }
    $b.Foto = Schermo (Join-Path $b.Cart 'schermo.jpg') $c
}
function Raccogli($s, $b) {
    if ($b.Raccolto) { return }
    $b.Raccolto = $true; $b.ProveDal = Get-Date; CreaCartella $s $b; AvviaPila $s $b
    $b.Tocchi = @(SalvaTocchi $b.Cart $b.Inizio)
    if ($b.Fine) { FirewallAdesso $b; LogProgramma $b; return }   # gia finito: il resto non serve piu
    if (-not $s.P.HasExited) {
        $s.P.Refresh(); $x = [RegVita]::Leggi([uint32]$s.P.Id)
        if ($x -and $x.Bloccata) { $b.Cpu = $x.Cpu() }
        FotoPc $s $b
        $b.Stato = @(('Windows lo vede: ' + $(if ([RegFin]::NonRisponde($(if ($x) { $x.H } else { [IntPtr]::Zero }))) { '"Non risponde"' } else { 'risponde (la finestra non e segnata "Non risponde")' })),
            ($(if ($b.Cpu -ge 0) { 'CPU durante il blocco: ' + $b.Cpu + '% di un processore ' + $(if ($b.Cpu -lt 5) { '(quasi zero: il programma aspetta qualcosa o e fermo)' } else { '(sta lavorando)' }) + ', ' } else { '' }) + 'memoria ' + [math]::Round($s.P.WorkingSet64 / 1MB) + ' MB, thread ' + $s.P.Threads.Count + ', handle ' + $s.P.HandleCount))
    }
    # (su un PC lento le altre prove prendono parecchi secondi: la copia della memoria deve partire prima che il blocco finisca)
    CopiaSeServe $s $b
    FirewallAdesso $b
    ScriviRapporto $s $b; CopiaSeServe $s $b
    $b.Sql = @(SqlAdessoDaSystem); CopiaSeServe $s $b
    LogProgramma $b
}
# durante il blocco: ha risposto chi doveva? servono le prove, la copia della memoria?
# la finestra e bloccata ad aspettare il POS e qualcuno tocca lo schermo: di solito il POS ha gia finito e la cassa non va avanti. Quante volte, e da quando
function Insiste($s, $b, $dopo) {
    $da = $(if ($b.Inizio -gt $b.Attesa.Dal) { $b.Inizio } else { $b.Attesa.Dal }).AddSeconds(5); if ($dopo -and $dopo -gt $da) { $da = $dopo }; $da = $da.Ticks
    $p = @([RegW]::Persi($da, [long]::MaxValue)); $n = $p.Count; $dal = $(if ($n) { $p[0] } else { 0 }); $t = [RegW]::Tocchi([uint32]$s.P.Id, $da); $n += $t[0]; if ($t[0] -and (-not $dal -or $t[1] -lt $dal)) { $dal = $t[1] }
    if ($n) { @{ N = $n; Dal = [datetime][long]$dal } }
}
function Segui($s) {
    $b = $s.B; AggiornaAttesa $b
    if ($b.Tipo -eq 'nr' -and -not $b.Fine -and $b.Attesa -and $b.Attesa.Tipo -in 'POS', 'RETE' -and -not $b.Attesa.Risposta) { $b.Insiste = Insiste $s $b }
    $sec = ((Get-Date) - $b.Inizio).TotalSeconds; $a = $b.Attesa
    if (-not $b.Raccolto) {
        if (((AttesaCliente $b) -and $sec -lt 60 -and -not ($b.Insiste -and $b.Insiste.N -ge 3)) -or (SiApre $s $b)) { return }   # (la toccano 3 volte mentre aspetta il POS: raccolgo subito)
        if ($a -and $a.Risposta -and ((Get-Date) - $a.Risposta).TotalSeconds -lt 4) { return }
        if ($sec -lt 40 -and (StaStampando $b)) { return }
        Raccogli $s $b; return
    }
    AvviaPila $s $b; CopiaSeServe $s $b
}
# la copia della memoria: mentre il cliente paga il blocco e normale, solo se il POS ha gia risposto (e TS Retail resta fermo) o se dura troppo. Non se intanto e ripartito
function CopiaSeServe($s, $b) {
    if ($b.Dump -or $b.Modale) { return }
    $sec = ((Get-Date) - $b.Inizio).TotalSeconds; $a = $b.Attesa
    if ($b.Tipo -eq 'nr') { $x = [RegVita]::Leggi([uint32]$s.P.Id); if ($sec -lt 9 -or ($x -and -not $x.Bloccata)) { return } }
    if ($a -and -not $a.Risposta -and $a.Tipo -ne 'SQL' -and $sec -lt 60) { return }
    if ($a -and $a.Risposta -and ((Get-Date) - $a.Risposta).TotalSeconds -lt 5) { return }
    if ($sec -lt 40 -and (StaStampando $b)) { return }
    AvviaDump $s $b
}
function Annulla($s) { FineDump $s.B; if ($s.B.Pile.Count) { FinePila $s.B }; if ($s.B.Cart) { Remove-Item -LiteralPath $s.B.Cart -Recurse -Force }; $s.B = $null }
function Chiudi($s, $esito, $fine, $testo) {
    $b = $s.B; $b.Fine = $fine; $b.Esito = $esito; $b.FineTesto = $testo
    # gli ultimi dati di rete arrivano con 1-3 secondi di ritardo; senza gli eventi esatti guardo i collegamenti ogni 300 ms: aspetto due giri
    if ([RegNet]::Esatto) { [void][RegEtw]::Aspetta(6000) } else { Start-Sleep -Milliseconds 900 }
    if (-not $b.Lasciato) { AggiornaAttesa $b }; if ($b.Pile.Count) { FinePila $b }
    $sec = [int]($fine - $b.Inizio).TotalSeconds
    if ($b.Attesa -and $b.Attesa.Tipo -eq 'POS') { $s.Detti = @(@($s.Detti) + @{ Porta = $b.Attesa.Locale; Dal = $b.Attesa.Dal } | Select-Object -Last 10) }   # questo pagamento lo racconta gia il blocco
    $v = Verdetto $s $b
    if ($v.Normale -and -not $b.Segnalato) {
        # niente da salvare: aspettava il cliente che pagava, poi e andato avanti
        ContaAttesa $b.Inizio $v.Colpa $sec; Annulla $s
        if ($env:REG_DEBUG) { RegScrivi ('attesa normale: ' + $v.Perche) }
        return
    }
    if ($b.Raccolto) { FirewallAdesso $b; if ($b.Attesa -and $b.Attesa.Tipo -eq 'POS') { LogProgramma $b } } else { Raccogli $s $b }   # (il registro del POS: adesso c e anche la fine)
    FineDump $b
    $b.Eventi = @(EventiWindows $s $b.Inizio.AddMinutes(-10))
    ScriviRapporto $s $b; $v = $b.Verd; $s.B = $null
    $tipo = $(if ($b.Crash) { 'ERRORE GRAVE' } elseif ($esito -eq 'chiuso') { 'BLOCCO CHIUSO A MANO' } elseif ($b.Segnalato) { 'SEGNALATO' } elseif ($b.Lasciato) { 'PAGAMENTO' } elseif ($v.Colpa -eq 'MESSAGGIO APERTO') { 'MESSAGGIO' } else { 'BLOCCO' })
    ScriviProblema $b.Inizio $tipo $sec $v.Colpa $v.Perche (Split-Path $b.Cart -Leaf)
    if ($b.Tipo -eq 'ferma' -and -not $b.Segnalato -and $ferme) { $ferme.Volte++ }
    if ($esito -eq 'chiuso' -or $b.Segnalato -or $b.Crash) { Set-Content -LiteralPath (Join-Path $b.Cart 'importante.txt') -Value 'segnalato, chiuso a mano o andato in errore: si tiene piu a lungo degli altri' -Encoding ASCII }
    RegScrivi ($tipo + ' ' + $sec + ' s, causa ' + $v.Colpa + ': ' + $v.Perche + ' -> ' + $b.Cart)
    Log ('Registratore: ' + $tipo + ' ' + $s.Nome + ' ' + $sec + ' s, causa probabile ' + $v.Colpa)
    Pulisci
    # email subito solo se l hanno chiuso, segnalato, e andato in errore o e rimasto fermo a lungo (non per il cliente che non paga, per la stampa della chiusura, ne mentre il programma si apre); il resto nel riepilogo della notte
    if ($esito -eq 'chiuso' -or $b.Segnalato -or $b.Crash -or $b.Lasciato.Email -or ($sec -ge $(if ($v.Colpa -eq 'STAMPANTE') { 90 } else { 30 }) -and $b.Tipo -eq 'nr' -and $v.Colpa -notin 'POS', 'PAYPOD', 'MESSAGGIO APERTO' -and -not ($s.Nato -and ($b.Inizio - $s.Nato).TotalSeconds -lt $avvioSec))) { MandaRapporto $b.Cart ($(if ($b.Crash) { 'TS Retail in errore' } elseif ($b.Lasciato) { 'TS Retail torna alla vendita senza l esito del POS' } else { $tipo.ToLower() + ' ' + $sec + ' s' }) + ' - causa probabile: ' + $v.Colpa) }
}

# --- EpsonFpMate: il programma che passa gli scontrini alla stampante ---
# TS Retail puo non parlare lui con la stampante: lascia lo scontrino (un file) in una cartella, EpsonFpMate lo prende, lo stampa e, se impostato cosi, scrive l esito
# in un altra cartella. Allora se lo scontrino non esce bisogna sapere dove si e fermato. Le cartelle le leggo dalla configurazione di EpsonFpMate; conta solo se vedo passare davvero dei file
$fpm = @{ Conf = ''; Quando = $null; In = @(); Esiti = @(); Stessa = $false; Usato = $false; ConEsito = $false; Toglie = $false; Vivo = $false; P = $null; Nato = $null; Perso = $null; Detto = $false; Msg = $null; Letti = (Get-Date); Visti = @{}; Detti = @{}; Giorno = $null; Volte = 0; Riprova = (Get-Date); Riga = ''; Apri = $null; Riaperto = @() }
$fpmNota = Join-Path $dir 'fpmate.txt'   # cartella|usato|con esito|toglie i file: lo ricordo anche dopo un riavvio
$fpmVita = 600; if ($env:REG_FPVITA) { $fpmVita = [int]$env:REG_FPVITA }
function LeggiFpMate {
    $c = @(Get-Item -Path (Join-Path $env:ProgramData 'EPSON\EpsonFpMate\Settings.xml'), (Join-Path $env:SystemDrive '\Users\*\AppData\Local\VirtualStore\ProgramData\EPSON\EpsonFpMate\Settings.xml') | Sort-Object LastWriteTime -Descending) | Select-Object -First 1
    if (-not $c -and $fpm.Vivo -and -not $fpm.Riga) { $fpm.Riga = 'x'; RegScrivi 'EpsonFpMate e aperto ma non trovo la sua configurazione (Settings.xml)' }
    # uguale a prima: niente da fare (se la cartella non c era riprovo ogni 10 minuti)
    if (-not $c -or ($fpm.Conf -eq $c.FullName -and $fpm.Quando -eq $c.LastWriteTime -and -not [RegPasso]::Rotto -and ($fpm.In.Count -or (Get-Date) -lt $fpm.Riprova))) { return }
    $fpm.Conf = $c.FullName; $fpm.Quando = $c.LastWriteTime; $fpm.Riprova = (Get-Date).AddMinutes(10); $in = @(); $es = @(); $sicure = @(); $voci = @()
    $x = New-Object System.Xml.XmlDocument; $x.XmlResolver = $null; $fs = $null
    try { $fs = New-Object IO.FileStream($c.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)); $x.Load($fs) } catch { RegScrivi ('EpsonFpMate: configurazione non letta (' + $_.Exception.Message + ')') }
    if ($fs) { $fs.Close() }
    # i nomi delle voci non li conosco tutti: prendo le cartelle che esistono; se il nome della voce dice "out" e quella degli esiti, i registri non mi servono
    foreach ($n in @($x.SelectNodes('//*[not(*)] | //@*'))) {
        $v = $n.get_InnerText().Trim(); if ($v -notmatch '^[A-Za-z]:\\') { continue }
        # <OutputFolder>C:\x</OutputFolder>, <Output><Path>C:\x</Path></Output>, <setting name="Output"><value>C:\x</value></setting>, <add key="Output" value="C:\x"/>
        $nome = $n.get_Name(); $p = $(if ($n -is [Xml.XmlAttribute]) { $n.OwnerElement } else { $n.ParentNode })
        foreach ($e in $n, $p) { if ($e -is [Xml.XmlElement]) { $nome += ' ' + $e.get_Name() + ' ' + (@('name', 'key', 'id' | ForEach-Object { $e.GetAttribute($_) }) -join ' ') } }
        if ($nome -cmatch 'Log(s|ging|file|File)?(?![a-z])|LOG|(?<![A-Za-z])log' -or $nome -match 'trace|crash|backup|archiv|storic|processed|temp|cert|firmware|update') { continue }
        $d = $v.TrimEnd('\'); if (-not (Test-Path -LiteralPath $d -PathType Container)) { if ($d -notmatch '\.\w{1,5}$') { continue }; $d = [string](Split-Path $d); if (-not $d -or -not (Test-Path -LiteralPath $d -PathType Container)) { continue } }
        if ($d -match '(?i)^[A-Z]:$|^[A-Z]:\\(Windows|Program Files|Program Files \(x86\))(\\|$)' -or $d -eq (Split-Path $c.FullName) -or $d -like '*\EPSON\EpsonFpMate') { continue }
        $voci += @(($nome -split ' ') | Where-Object { $_ } | Select-Object -Unique) -join '/'
        if ($nome -match '(?i)out|result|esit|risp') { if ($es -notcontains $d) { $es += $d } }
        else { if ($in -notcontains $d) { $in += $d }; if ($nome -match 'input|ingress|source|watch|scan') { $sicure += $d } }
    }
    if ($sicure.Count) { $in = @($sicure | Select-Object -Unique) }
    $fpm.Stessa = [bool]@($es | Where-Object { $in -contains $_ }).Count; $es = @($es | Where-Object { $in -notcontains $_ })
    [RegPasso]::Ferma(); $fpm.In = @($in | Where-Object { [RegPasso]::Aggiungi($_, $false) }); $fpm.Esiti = @($es | Where-Object { [RegPasso]::Aggiungi($_, $true) })
    $y = @([string](Get-Content -LiteralPath $fpmNota -TotalCount 1) -split '\|')
    if ($y.Count -ge 4 -and $y[0] -eq ($fpm.In -join ',')) { $fpm.Usato = $y[1] -eq '1'; $fpm.ConEsito = $y[2] -eq '1'; $fpm.Toglie = $y[3] -eq '1' } else { $fpm.Usato = $false; $fpm.ConEsito = $false; $fpm.Toglie = $false }
    $x = 'EpsonFpMate: scontrini in ' + $(if ($fpm.In.Count) { $fpm.In -join ', ' } else { '(cartella non trovata)' }) + $(if ($fpm.Esiti.Count) { ', esiti in ' + ($fpm.Esiti -join ', ') } else { '' })
    if ($x -ne $fpm.Riga) { $fpm.Riga = $x; RegScrivi ($x + $(if ($voci.Count) { '   (voci: ' + ($voci -join ', ') + ')' } else { '' })) }
}
function ScontrinoFile($f) { $f.File -match '(?i)\.(txt|xml)$' }
# l ultimo scontrino lasciato da TS Retail tra due momenti: quando, quando EpsonFpMate lo ha tolto, quando ha scritto l esito
function Passaggio($da, $a) {
    $r = @{ Dato = $null; Via = $null; Esito = $null }
    foreach ($f in [RegPasso]::Fatti($da, $a)) {
        $es = $f.Esito -or ($fpm.Stessa -and $r.Dato -and $f.File -ne $r.Dato.File -and $f.File -like ('*' + [IO.Path]::GetFileNameWithoutExtension($r.Dato.File) + '*'))
        if ($es) { if ($r.Dato -and $f.Cosa -ne 'via' -and -not $r.Esito) { $r.Esito = $f } }
        elseif (-not (ScontrinoFile $f)) { continue }
        elseif ($f.Cosa -eq 'via') { if ($r.Dato -and $f.File -eq $r.Dato.File -and -not $r.Via) { $r.Via = $f } }
        else { $r.Dato = $f; $r.Via = $null; $r.Esito = $null }
    }
    $r
}
# dove si e fermato lo scontrino lasciato alle $t
function DoveFermo($t, $fine, $nato) {
    $m = $(if ($fpm.Msg -and $fpm.Msg.T -ge $t.AddMinutes(-3) -and $fpm.Msg.T -le $fine.AddSeconds(2)) { ' EpsonFpMate alle ' + (OraDi $fpm.Msg.T) + ' ha aperto un messaggio, forse nascosto dietro la cassa: ' + $fpm.Msg.Testo + '.' } else { '' })
    if (-not $fpm.Vivo -and $fpm.Perso) { return @{ Colpa = 'EPSONFPMATE'; Testo = 'EpsonFpMate si era chiuso alle ' + (OraDi $fpm.Perso) + ': senza lui gli scontrini non arrivano alla stampante.' + $(if ($fpm.Msg -and [math]::Abs(($fpm.Perso - $fpm.Msg.T).TotalSeconds) -lt 60) { ' Poco prima aveva mostrato un messaggio: ' + $fpm.Msg.Testo + '.' } else { '' }) } }
    if (-not $fpm.Vivo) { return @{ Colpa = 'EPSONFPMATE'; Testo = 'EpsonFpMate non e aperto: senza lui gli scontrini non arrivano alla stampante.' } }
    $st = @(Stampe $t.AddSeconds(-1) $fine $nato $true); $si = @($st | Where-Object { $_.In -gt 0 }).Count; $o = @($st | Where-Object { $_.Out -gt 0 }) | Select-Object -First 1
    if (-not @([RegNet]::Nomi.Values | Where-Object { (TipoDispositivo $_) -eq 'STAMPANTE' }).Count) { return @{ Colpa = 'EPSONFPMATE'; Testo = 'EpsonFpMate e aperto ma non lo ha finito.' + $m + ' (La stampante fiscale non e in elenco: opzione 3, poi 2.)' } }
    if (-not $o) { return @{ Colpa = 'EPSONFPMATE'; Testo = $(if ([RegNet]::Esatto) { 'EpsonFpMate e aperto ma non lo ha mandato alla stampante.' } else { 'EpsonFpMate e aperto ma non lo ha finito.' }) + $m } }
    if (-not $si) { return @{ Colpa = 'STAMPANTE'; Testo = 'EpsonFpMate lo ha mandato alla stampante alle ' + (OraDi $o.Da) + ' e lei non ha risposto: accesa, carta, coperchio, errore sul display?' + $m } }
    @{ Lenta = $true; Colpa = 'STAMPANTE'; Testo = 'EpsonFpMate parla con la stampante dalle ' + (OraDi $o.Da) + ' e non ha ancora finito: carta, coperchio, errore sul display?' + $m }
}
# il verdetto, quando di mezzo c e EpsonFpMate: a chi si e fermato lo scontrino
function ConFpMate($s, $b, $r) {
    if ($r.Normale -or $b.Crash -or -not $fpm.Usato -or $s.Etichetta -ne 'TS RETAIL' -or $r.Colpa -in 'FIREWALL', 'AVVIO', 'MESSAGGIO APERTO') { return }
    $fine = $(if ($b.Fine) { $b.Fine } else { Get-Date })
    $x = Passaggio $b.Inizio.AddSeconds($(if ($b.Tipo -eq 'nr') { -15 } elseif ($b.Tipo -eq 'ferma') { -60 } else { -120 })) $fine
    if (-not $x.Dato) {
        if ($r.Senza) { $r.Perche = $r.Perche -replace 'NIENTE alla stampante fiscale', 'NIENTE alla stampante fiscale (nessuno scontrino nemmeno a EpsonFpMate, il programma che glielo passa)' }
        elseif ($r.PosT -and -not $r.Stampa -and $r.Colpa -in 'TS RETAIL', 'DA VEDERE') { $r.Colpa = 'TS RETAIL'; $r.Perche += ' Dopo il POS TS Retail non ha passato NIENTE a EpsonFpMate, il programma che manda gli scontrini alla stampante (normale solo se il pagamento e stato rifiutato).' }
        return
    }
    $alle = OraDi $x.Dato.T; $ha = 'TS Retail ha passato lo scontrino a EpsonFpMate (il programma che lo manda alla stampante) alle ' + $alle
    $finito = $x.Esito; if (-not $finito -and $x.Via -and (-not $fpm.ConEsito -or @(Stampe $x.Dato.T.AddSeconds(-1) $fine $b.Nato $true | Where-Object { $_.In -gt 0 }).Count)) { $finito = $x.Via }
    if ($finito) {
        $dura = ($finito.T - $x.Dato.T).TotalSeconds
        # fermo solo mentre il cliente pagava e poi EpsonFpMate stampava
        $da0 = $(if ($r.PosT -and $r.PosT -gt $b.Inizio) { $r.PosT } else { $b.Inizio })
        if ($b.Esito -eq 'ripartito' -and -not $b.Segnalato -and ($fine - $finito.T).TotalSeconds -le 6 -and $x.Dato.T -le $da0.AddSeconds(6)) {
            $r.Colpa = $(if ($da0 -gt $b.Inizio -and $dura -le 30) { 'POS' } else { 'STAMPANTE' }); $r.Normale = $dura -le 30
            $r.Perche = $ha + ' ed e rimasto fermo ad aspettare la stampa' + $(if ($dura -gt 30) { ': la stampante e lenta, ci ha messo ' + [int]$dura + ' secondi.' } else { '' })
        }
        elseif ($r.Colpa -in 'TS RETAIL', 'DA VEDERE' -and $x.Dato.T -ge $b.Inizio.AddSeconds(-60)) { $r.Perche += ' (Lo scontrino lo ha passato a EpsonFpMate alle ' + $alle + ', che lo ha finito alle ' + (OraDi $finito.T) + '.)' }
        return
    }
    # passato da poco: e presto per dirlo
    if (($fine - $x.Dato.T).TotalSeconds -lt 5 -or -not ($fpm.ConEsito -or $fpm.Toglie)) { return }
    if ($r.Colpa -in 'TS RETAIL', 'DA VEDERE', 'STAMPANTE', 'INTERNET', 'PC LENTO', 'PROGRAMMA LOCALE') {
        $d = DoveFermo $x.Dato.T $fine $b.Nato; $fpm.Detti[$x.Dato.File] = Get-Date
        $r.Colpa = $d.Colpa; $r.Perche = $ha + ', e lo aspettava ancora ' + $(if ($b.Fine) { 'dopo ' } else { 'da ' }) + [int]($fine - $x.Dato.T).TotalSeconds + ' secondi. ' + $d.Testo + $r.Pos
    }
}
# come sta EpsonFpMate adesso, per il rapporto
function StatoFpMate {
    $(if ($fpm.Vivo) { 'aperto' + $(if ($fpm.Nato) { ' dalle ' + $fpm.Nato.ToString('dd/MM HH:mm:ss') } else { '' }) } elseif ($fpm.Perso) { 'CHIUSO dalle ' + $fpm.Perso.ToString('dd/MM HH:mm:ss') } else { 'NON aperto' })
    foreach ($c in $fpm.In) {
        $l = @(Get-ChildItem -LiteralPath $c -File | Where-Object { $_.Name -match '(?i)\.(txt|xml)$' } | Sort-Object LastWriteTime)
        'cartella degli scontrini: ' + $c + $(if ($l.Count) { ' (dentro ' + $l.Count + ' file, il primo delle ' + $l[0].LastWriteTime.ToString('HH:mm:ss') + ')' } else { ' (vuota)' })
    }
    if (-not $fpm.Usato) { 'non ho mai visto passare scontrini da qui: forse TS Retail parla direttamente con la stampante' }
    # l ultimo esito lo leggo solo se e li da almeno 5 secondi: TS Retail lo deve trovare libero
    $u = @(foreach ($c in $fpm.Esiti) { Get-ChildItem -LiteralPath $c -File | Where-Object { $_.Name -notmatch '(?i)log' -and $_.LastWriteTime -lt (Get-Date).AddSeconds(-5) -and $_.LastWriteTime -gt (Get-Date).AddMinutes(-15) } }) | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($u) {
        try {
            $fs = New-Object IO.FileStream($u.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)); $by = New-Object byte[] 400; $n = $fs.Read($by, 0, 400); $fs.Close()
            'ultimo esito, delle ' + $u.LastWriteTime.ToString('HH:mm:ss') + ' (' + $u.Name + '): ' + ([Text.Encoding]::Default.GetString($by, 0, $n) -replace '\s+', ' ').Trim()
        } catch { }
    }
    if ($fpm.Msg -and $fpm.Msg.T -gt (Get-Date).AddMinutes(-15)) { 'messaggio aperto alle ' + (OraDi $fpm.Msg.T) + ': ' + $fpm.Msg.Testo }
}
function MsgFpMate($m, $testo) { if ($testo -and (NomePid $m.Pid) -like 'EpsonFpMate*') { $testo = ([string]$testo -replace '\s+', ' ').Trim(); $fpm.Msg = @{ T = $m.Quando; Testo = '"' + $testo.Substring(0, [math]::Min(200, $testo.Length)) + '"' } } }
# perche non riaprirlo da solo. Uno scontrino vecchio nella cartella uscirebbe appena lo riapro, e intanto forse lo hanno gia rifatto
function PercheNo($ora) {
    if (Test-Path -LiteralPath (Join-Path $dir 'fpmate_no.txt')) { return 'x' }   # per non riaprirlo mai: file fpmate_no.txt nella cartella blocchi
    if (-not $fpm.Apri) { return 'non so come era stato aperto' }
    $v = @(foreach ($c in $fpm.In) { Get-ChildItem -LiteralPath $c -File | Where-Object { $_.Name -match '(?i)\.(txt|xml)$' -and $_.LastWriteTime -lt $ora.AddSeconds(-60) } }) | Sort-Object LastWriteTime | Select-Object -First 1
    if ($v) { return 'nella sua cartella c e uno scontrino delle ' + $v.LastWriteTime.ToString('dd/MM HH:mm:ss') + ' mai stampato, che uscirebbe subito' }
    if (@(Get-Process | Where-Object { $_.ProcessName -match '(?i)^(msiexec|setup|install|.*installer|unins\d*)$' -and $_.MainWindowHandle -ne [IntPtr]::Zero }).Count) { return 'e in corso una installazione' }
    $fpm.Riaperto = @($fpm.Riaperto | Where-Object { $_ -gt $ora.Date }); if ($fpm.Riaperto.Count -ge 3) { return 'oggi l ho gia riaperto 3 volte' }
    ''
}
# a ogni giro: EpsonFpMate e aperto? che file passano? c e uno scontrino fermo?
function GuardaFpMate($proc, $ora, $cassaAperta, $inBlocco) {
    $p = @($proc | Where-Object { $_.ProcessName -eq 'EpsonFpMate' }) | Select-Object -First 1
    if ($p) {
        if ($fpm.Perso) { [void]$attivita.Add([pscustomobject]@{ T = $ora; Testo = 'EpsonFpMate si e riaperto'; Elem = '' }); $fpm.Perso = $null; $fpm.Detto = $false }
        if (-not $fpm.P -or $fpm.P.Id -ne $p.Id) { $null = $p.Handle; $fpm.P = $p; $fpm.Nato = $ora; try { $fpm.Nato = $p.StartTime } catch { }; $fpm.Apri = ComeAperto $p; if ($fpm.Msg -and $fpm.Msg.T -lt $fpm.Nato) { $fpm.Msg = $null } }
    }
    elseif ($fpm.P) {
        $fine = $ora; try { if ($fpm.P.ExitTime) { $fine = $fpm.P.ExitTime } } catch { }
        # aperto solo per un momento: in certe configurazioni parte per ogni scontrino e poi si chiude, e normale
        if (($fine - $fpm.Nato).TotalSeconds -ge $fpmVita -or @($fpm.Riaperto | Where-Object { $_ -gt $ora.Date }).Count) { $fpm.Perso = $fine; [void]$attivita.Add([pscustomobject]@{ T = $fine; Testo = 'EpsonFpMate (passa gli scontrini alla stampante) si e chiuso'; Elem = '' }) }
        $fpm.P = $null
    }
    $fpm.Vivo = [bool]$p
    if (-not $fpm.In.Count) { return }
    # che cosa fanno di solito: TS Retail lascia file? EpsonFpMate li toglie quando ha finito, scrive l esito?
    $era = @($fpm.Usato, $fpm.ConEsito, $fpm.Toglie) -join '|'
    foreach ($f in [RegPasso]::Fatti($fpm.Letti.AddTicks(1), $ora)) {
        if ($f.Esito) { if ($f.Cosa -ne 'via' -and $fpm.Usato) { $fpm.ConEsito = $true } } elseif (ScontrinoFile $f) { if ($f.Cosa -ne 'via') { $fpm.Usato = $true } elseif ($fpm.Usato) { $fpm.Toglie = $true } }
    }
    $fpm.Letti = $ora
    if ($era -ne (@($fpm.Usato, $fpm.ConEsito, $fpm.Toglie) -join '|')) { Set-Content -LiteralPath $fpmNota -Value (@(($fpm.In -join ','), [int]$fpm.Usato, [int]$fpm.ConEsito, [int]$fpm.Toglie) -join '|') -Encoding UTF8 }
    if (-not $fpm.Usato -or -not $cassaAperta) { return }
    if ($fpm.Perso -and -not $fpm.Detto -and ($ora - $fpm.Perso).TotalSeconds -ge 20) {
        $fpm.Detto = $true; RegScrivi 'EpsonFpMate si e chiuso'
        $da = $fpm.Perso.AddMinutes(-1); if ($fpm.Nato -gt $da) { $da = $fpm.Nato }   # solo gli errori di questa apertura
        $e = ErroreDaEventi @{ Nome = 'EpsonFpMate' } @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1026; StartTime = $da } | Where-Object { [string]$_.Message -match 'EpsonFpMate' })
        $x = 'EpsonFpMate (il programma che passa gli scontrini alla stampante) si e chiuso' + $(if ($e) { ' per errore (' + $e + ')' } else { '' }); $quando = $fpm.Perso; $no = PercheNo $ora
        if ($no) { $x += ' e non si e riaperto: finche e chiuso gli scontrini non escono' + $(if ($no -ne 'x') { '. Non lo riapro da solo: ' + $no } else { '' }) }
        else { $fpm.Riaperto += $ora; if (ApriCome $fpm.Apri) { $x += ': l ho riaperto io alle ' + (OraDi (Get-Date)) } else { $x += ' e non riesco a riaprirlo: aprilo dalla sua icona. Finche e chiuso gli scontrini non escono' } }
        ScriviProblema $quando 'PROGRAMMA CHIUSO' 0 'EPSONFPMATE' $x ''
    }
    # uno scontrino lasciato da piu di 25 secondi e ancora li (un minuto e mezzo se la stampante sta lavorando). Se la cassa e bloccata lo dice gia il suo rapporto. Massimo 8 al giorno
    if (-not $fpm.Toglie -or $inBlocco) { return }
    foreach ($f in [RegPasso]::Fatti($ora.AddMinutes(-10), $ora.AddSeconds(-25))) {
        $k = $f.File + '|' + $f.T.Ticks
        if ($f.Esito -or $f.Cosa -eq 'via' -or $fpm.Visti[$k] -or -not (ScontrinoFile $f)) { continue }
        if (-not @($fpm.In | Where-Object { Test-Path -LiteralPath (Join-Path $_ $f.File) }).Count -or ($fpm.Detti[$f.File] -and ($ora - $fpm.Detti[$f.File]).TotalMinutes -lt 10)) { $fpm.Visti[$k] = 1; continue }
        $sec = [int]($ora - $f.T).TotalSeconds; $d = DoveFermo $f.T $ora $null
        if ($d.Lenta -and $sec -lt 90) { continue }
        $fpm.Visti[$k] = 1; $fpm.Detti[$f.File] = $ora
        if ($fpm.Giorno -ne $ora.Date) { $fpm.Giorno = $ora.Date; $fpm.Volte = 0 }
        if (++$fpm.Volte -gt 8) { continue }
        RegScrivi ('scontrino fermo: ' + $f.File)
        ScriviProblema $f.T 'SCONTRINO FERMO' $sec $d.Colpa ('lo scontrino passato da TS Retail a EpsonFpMate alle ' + (OraDi $f.T) + ' e ancora li dopo ' + $sec + ' secondi. ' + $d.Testo) ''
    }
    if ($fpm.Visti.Count -gt 500) { $fpm.Visti = @{} }; if ($fpm.Detti.Count -gt 500) { $fpm.Detti = @{} }
}

# --- Chiudere e riaprire TS Retail, come con Task Manager ma a tocchi ---
# Lo chiede chi e alla cassa: pulsante rosso "!", poi CHIUDI E RIAPRI TS RETAIL. Da solo il registratore non chiude mai la cassa.
# La finestra della nota e un altro processo: si parlano con questi file
$fileAdesso = Join-Path $dir 'adesso.txt'; $fileChiudi = Join-Path $dir 'chiudi.txt'; $fileEsito = Join-Path $dir 'riaperto.txt'
# come e stato aperto un programma: file, argomenti, da amministratore o no. Lo guardo appena lo vedo, quando e bloccato puo essere tardi
function ComeAperto($p) {
    $i = @{ Nome = $p.ProcessName; Exe = [string]$p.Path; Arg = ''; Elev = $false; SenzaArg = $false }; if (-not $i.Exe) { return }
    $c = ([string](Get-CimInstance Win32_Process -Filter ('ProcessId=' + $p.Id) -Property CommandLine).CommandLine).Trim()
    if (-not $c) { $i.SenzaArg = $true }   # Windows non me li dice: guardero il collegamento sul desktop
    if ($c -match '^"[^"]*"\s*(.*)$') { $i.Arg = $Matches[1] } elseif ($c.StartsWith($i.Exe, [StringComparison]::OrdinalIgnoreCase)) { $i.Arg = $c.Substring($i.Exe.Length).Trim() } elseif ($c -match '^\S+\s+(.*)$') { $i.Arg = $Matches[1] }
    $i.Elev = [RegFilm]::Elevato($p.Handle); $i
}
# la cartella di lavoro (e gli argomenti, se non li so) del collegamento sul desktop o nel menu Start; se non c e, la cartella del programma
function CartellaLavoro($i) {
    $w = New-Object -ComObject WScript.Shell
    foreach ($d in 'CommonDesktopDirectory', 'DesktopDirectory', 'CommonStartMenu', 'StartMenu') {
        $c = [Environment]::GetFolderPath($d); if (-not $c) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $c -Filter '*.lnk' -File -Recurse:($d -like '*Menu'))) {
            $l = $w.CreateShortcut($f.FullName); if ([string]$l.TargetPath -ne $i.Exe -or (-not $i.SenzaArg -and ([string]$l.Arguments).Trim() -ne $i.Arg)) { continue }
            if ($i.SenzaArg) { $i.Arg = ([string]$l.Arguments).Trim(); $i.SenzaArg = $false }
            $x = [Environment]::ExpandEnvironmentVariables([string]$l.WorkingDirectory).Trim('"'); if ($x -and (Test-Path -LiteralPath $x -PathType Container)) { return $x }
        }
    }
    Split-Path $i.Exe
}
function NatoDopo($nome, $t, $sec) { for ($k = 0; $k -lt $sec * 2; $k++) { $p = @(Get-Process -Name $nome | Where-Object { $_.StartTime -gt $t }) | Select-Object -First 1; if ($p) { return $p }; Start-Sleep -Milliseconds 500 } }
# lo apre il desktop di Windows, come quando si tocca l icona. Aperto dal registratore andrebbe piu piano (priorita bassa) e da amministratore. Se non parte: con una attivita di Windows
function ApriCome($i) {
    if (-not $i -or -not (Test-Path -LiteralPath $i.Exe)) { return }
    $t = Get-Date; $cart = CartellaLavoro $i; $p = $null; $mia = (Get-Process -Id $PID).SessionId
    $ex = @(Get-Process -Name explorer | Where-Object { $_.SessionId -eq $mia }) | Select-Object -First 1
    if ($ex -and $env:REG_DESKTOP -ne '0' -and [RegFilm]::Elevato($ex.Handle) -eq $i.Elev) {
        $lk = Join-Path $dir 'riapri.lnk'; $l = (New-Object -ComObject WScript.Shell).CreateShortcut($lk); $l.TargetPath = $i.Exe; $l.Arguments = $i.Arg; $l.WorkingDirectory = $cart; $l.Save()
        Start-Process explorer.exe -ArgumentList ('"' + $lk + '"'); $p = NatoDopo $i.Nome $t 30
    }
    if (-not $p) {
        $x = @{ Execute = $i.Exe; WorkingDirectory = $cart }; if ($i.Arg) { $x.Argument = $i.Arg }
        $gr = (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')).Translate([System.Security.Principal.NTAccount]).Value
        $st = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -Priority 5
        $null = Register-ScheduledTask -TaskName 'Riapri cassa' -Action (New-ScheduledTaskAction @x) -Principal (New-ScheduledTaskPrincipal -GroupId $gr -RunLevel $(if ($i.Elev) { 'Highest' } else { 'Limited' })) -Settings $st -Force
        Start-ScheduledTask -TaskName 'Riapri cassa'; $p = NatoDopo $i.Nome $t 20; Unregister-ScheduledTask -TaskName 'Riapri cassa' -Confirm:$false
    }
    if ($p) { RegScrivi ('riaperto ' + $i.Nome + $(if ([RegFilm]::Elevato($p.Handle) -ne $i.Elev) { ' (ma con altri permessi di prima)' } else { '' })) } else { RegScrivi ('non riesco a riaprire ' + $i.Nome) }
    $p
}
# il collegamento con il POS che TS Retail tiene ancora aperto: c e solo durante un pagamento
function PosAperto($id) { @([RegNet]::Situazione() | Where-Object { $_.Pid -eq $id -and $_.Stato -in 5, 8 -and $_.Out -gt 0 -and (ChiE $_.Ip $_.Porta).Tipo -eq 'POS' } | Sort-Object Richiesta) | Select-Object -Last 1 }
# la finestra per sbloccare si apre da sola in due casi (che cosa fare lo decide sempre chi e alla cassa):
# 1) il POS ha mandato l esito e lo ha ripetuto, ma TS Retail non lo legge (per esempio con il DCC attivo): non riparte piu da solo, e per chi e alla cassa ogni minuto conta. Una volta per blocco
# 2) il POS non ha ancora mandato l esito e toccano la cassa bloccata: Windows chiede "Terminare il processo?", e con "Termina processo" la vendita si perde (Torino, 30/12/2026 alle 18:44). Al massimo 4 volte, e di nuovo solo se toccano ancora
function DaSbloccare($s) {
    $b = $s.B; if (-not $b -or $b.Tipo -ne 'nr' -or $b.Fine -or -not $s.Apri -or $s.P.HasExited) { return '' }
    $a = $b.Attesa; if (-not $a -or $a.Tipo -ne 'POS') { return '' }
    if ($a.Risposta) { if ($b.Proposto -or ((Get-Date) - $a.Risposta).TotalSeconds -lt 9 -or (DopoEsito $a.Ip $a.Risposta $a.Byte (Get-Date)) -notmatch 'lo ha mandato \d+ volte') { return '' } }
    elseif ($b.Volte -ge 4 -or ((Get-Date) - $a.Dal).TotalSeconds -lt 12 -or [int](Insiste $s $b $(if ($b.PropostoAlle) { $b.PropostoAlle.AddSeconds(8) })).N -lt 2) { return '' }
    $x = [RegVita]::Leggi([uint32]$s.P.Id); if (-not $x -or -not $x.Bloccata -or -not (PosAperto $s.P.Id)) { return '' }
    if ($a.Risposta) { $b.Proposto = $true; return 'il POS ha gia risposto ma TS Retail non lo legge: chiedo alla cassa se sbloccarlo' }
    $b.Volte++; $b.PropostoAlle = Get-Date; 'toccano la cassa mentre aspetta il POS: apro la finestra per sbloccarla, al posto di "Termina processo"'
}
# la finestra della nota e gia aperta?
function NotaAperta { $m = $null; try { if ([System.Threading.Mutex]::TryOpenExisting('Local\NotaCassa', [ref]$m)) { $m.Dispose(); return $true } } catch { return $true }; $false }
# --- Pagamenti lasciati a meta (vedi DaLasciato): la cassa non si blocca, quindi se nessuno guarda la ricevuta del POS non se ne accorge nessuno ---
# Li segno se il POS e quello delle impostazioni di TS Retail (so come si parlano), o se da quel POS un esito l ho gia visto arrivare, anche nei giorni prima: se no non so come risponde
$lasciati = New-Object System.Collections.ArrayList; $posMuti = @{}; $filePosOk = Join-Path $dir 'pos_con_esito.txt'; $posOk = @(Get-Content -LiteralPath $filePosOk)
function GuardaLasciati {
    $x = $null; while ([RegNet]::Lasciati.TryDequeue([ref]$x)) { [void]$lasciati.Add($x) }
    if (-not $lasciati.Count -and $giro % 100) { return }   # (quali POS mandano un esito lo guardo una volta al minuto, e quando serve)
    foreach ($ip in @([RegNet]::ConEsito())) { if ($posOk -notcontains $ip -and (ChiE $ip 0).Tipo -eq 'POS') { $script:posOk += $ip; Add-Content -LiteralPath $filePosOk -Value $ip } }
    foreach ($l in @($lasciati)) {
        $s = $aperte[[int]$l.Pid]; if ($s -and $s.B) { continue }   # sto seguendo un blocco: quando finisce vedo se lo racconta gia lui
        $lasciati.Remove($l); $x = PosTsRetail; if ($x) { $script:posTs = $x }   # il file del POS com e adesso: THREAD_SLEEP possono averlo appena cambiato
        if (-not $s -or -not $s.Apri -or $s.P.HasExited -or (ChiE $l.Ip $l.Porta).Tipo -ne 'POS') { continue }   # (chiuso mentre aspettava: lo racconta Uscita)
        if (@($s.Detti | Where-Object { $_ -and $_.Porta -eq $l.Locale -and [math]::Abs(($_.Dal - $l.Grande).TotalSeconds) -lt 5 }).Count) { continue }
        if (-not ($posTs -and $posTs.Ip -eq $l.Ip) -and $posOk -notcontains $l.Ip) { if (-not $posMuti[$l.Ip]) { $posMuti[$l.Ip] = 1; RegScrivi ('il collegamento con ' + $l.Ip + ' e finito senza un esito, ma da questo POS non ne ho mai visti: non lo segno') }; continue }
        $d = DaLasciato $l; $s.UltLasciato = $d; [RegNet]::Nota($l, $d.Alle, $(if ($d.Colpa -eq 'POS, HA CHIUSO IL COLLEGAMENTO') { 'il POS chiude il collegamento' } else { 'TS Retail chiude il collegamento' }))
        # puo succedere molte volte al giorno: l email solo la prima, il rapporto con le foto le prime 5, poi una riga
        $n = @(LeggiProblemi (Get-Date).Date | Where-Object { $_.Tipo -eq 'PAGAMENTO' }).Count; $d.Email = $n -eq 0
        if ($n -ge 5) { ScriviProblema $l.Grande 'PAGAMENTO' ([int]($d.Fine - $l.Grande).TotalSeconds) $d.Colpa $d.Perche ''; RegScrivi ('PAGAMENTO, causa ' + $d.Colpa + ': ' + $d.Perche); continue }
        $s.B = NuovoBlocco $s 'lasciato' 'TS Retail e tornato alla vendita senza l esito del POS' $l.Grande
        $s.B.Lasciato = $d; $s.B.Fare = $d.Fare; $s.B.Stato = @('TS Retail non e bloccato: e tornato alla pagina della vendita')
        Chiudi $s 'lasciato' $d.Fine 'la vendita e rimasta aperta, come se nessuno avesse pagato'
    }
}
# per la finestra della nota: quale programma, se e bloccato e da quanto, chi sta aspettando
function ScriviAdesso($s) {
    $r = '0|||0||||'
    if ($s -and $s.Apri -and -not $s.P.HasExited) {
        $x = [RegVita]::Leggi([uint32]$s.P.Id); $bl = $x -and $x.Bloccata; $chi = ''; $tipo = ''; $risp = 0
        if ($s.B -and (AttesaCliente $s.B)) { $chi = $(if ($s.B.Attesa) { '"' + $s.B.Attesa.Nome + '" dalle ' + (OraDi $s.B.Attesa.Dal) } else { 'la cassa automatica' }); if ($s.B.Attesa) { $tipo = $s.B.Attesa.Tipo } }
        # il POS ha gia risposto, ma TS Retail e fermo con quel collegamento ancora aperto: si sblocca allo stesso modo
        elseif ($bl) { $c = PosAperto $s.P.Id; if ($c) { $chi = '"' + (ChiE $c.Ip $c.Porta).Nome + '"' + $(if ($c.Risposta -gt $c.Nato) { ' alle ' + (OraDi $c.Risposta) } else { '' }); $tipo = 'POS'; $risp = 1 } }
        $r = @($s.P.Id, $s.Nome, [int][bool]$bl, $(if ($bl) { [int]((Get-Date) - $x.BloccoDal).TotalSeconds } else { 0 }), $chi, $(if (@($aperte.Values | Where-Object { $_.Apri }).Count -gt 1) { [string]$s.Titolo -replace '[|\r\n]', ' ' } else { '' }), $tipo, $risp) -join '|'   # (il titolo della finestra solo se ce ne sono due aperti)
    }
    Set-Content -LiteralPath $fileAdesso -Value $r -Encoding UTF8
}
function LeggiAdesso {
    $f = Get-Item -LiteralPath $fileAdesso; if (-not $f -or ((Get-Date) - $f.LastWriteTime).TotalSeconds -gt 30) { return }
    $x = @([string](Get-Content -LiteralPath $fileAdesso -TotalCount 1 -Encoding UTF8) -split '\|'); if ($x.Count -ge 6) { @{ Id = [int]$x[0]; Nome = $x[1]; Bloccata = $x[2] -eq '1'; Sec = [int]$x[3]; Aspetta = $x[4]; Tipo = [string]$x[6]; Risposto = [string]$x[7] -eq '1'; Chi = 'TS Retail' + $(if ($x[5]) { ' (finestra "' + $x[5] + '")' } else { '' }) } }
}
# $esito: ok, attenzione (riaperto, ma c e da controllare), ripartito, no
function ScriviEsito($esito, $id, $testo) { Set-Content -LiteralPath $fileEsito -Value (@($esito, $id, $testo) -join '|') -Encoding UTF8; RegScrivi ('CHIUDI E RIAPRI: ' + $testo) }
# $posFinito: chi e alla cassa ha visto uscire lo scontrino del POS; $nota: quello che ha toccato prima nella finestra
function ChiudiRiapri($id, $eraBloccata, $posFinito, $nota) {
    $s = $aperte[$id]
    if (-not $s -or -not $s.Apri -or $s.P.HasExited) { ScriviEsito 'no' 0 'TS Retail si era gia chiuso: aprilo dalla sua icona.'; return }
    $x = [RegVita]::Leggi([uint32]$id); $bl = [bool]($x -and $x.Bloccata)
    if ($eraBloccata -and -not $bl) { ScriviEsito 'ripartito' $id 'TS Retail intanto e ripartito da solo: non l ho chiuso.'; return }
    RegScrivi 'CHIUDI E RIAPRI: lo ha chiesto chi e alla cassa'
    if (-not $s.B) { $s.B = NuovoBlocco $s $(if ($bl) { 'nr' } else { 'segnalato' }) $(if ($bl) { 'la finestra del programma non risponde' } else { 'chi e alla cassa lo ha chiuso e riaperto' }) $(if ($bl) { $x.BloccoDal } else { Get-Date }) }
    $b = $s.B; $b.Segnalato = $true; $b.PosFinito = [bool]$posFinito; CreaCartella $s $b
    $fn = Join-Path $b.Cart 'nota.txt'   # (se ha gia toccato SALVA la nota c e gia)
    if ($nota -and -not ((Test-Path -LiteralPath $fn) -and [string](Get-Content -LiteralPath $fn -Raw -Encoding UTF8) -match [regex]::Escape($nota))) { RegScrivi ('NOTA di chi era alla cassa: ' + $nota); Set-Content -LiteralPath $fn -Value ((Ora) + ' ' + $nota) -Encoding UTF8 }
    Raccogli $s $b; AvviaDump $s $b
    # la copia della memoria si fa da un clone del programma: appena c e il clone (o ha gia finito) posso chiudere. Intanto finisce la lettura delle funzioni
    $t = Get-Date
    while (((Get-Date) - $t).TotalSeconds -lt 12) {
        $copia = -not $b.DumpProc -or $b.DumpProc.HasExited -or @(Get-Process -Name $s.Nome | Where-Object { $_.Id -ne $id -and $_.StartTime -gt $b.Inizio }).Count
        if ($copia -and -not @($b.Pile | Where-Object { -not $_.P.HasExited }).Count) { break }; Start-Sleep -Milliseconds 300
    }
    AggiornaAttesa $b; $asp = AttesaCliente $b; $v = Verdetto $s $b
    $x = [RegVita]::Leggi([uint32]$id); if ($eraBloccata -and -not ($x -and $x.Bloccata)) { ScriviEsito 'ripartito' $id 'TS Retail intanto e ripartito da solo: non l ho chiuso.'; return }
    # e fermo e ha un collegamento aperto con il POS (che ha gia finito, o e spento): prima stacco solo quello. TS Retail riceve un errore di rete, come se il cavo del POS si togliesse per un attimo, e di solito riparte con la vendita ancora aperta
    $pc = $null
    if ($bl -and $asp) { if ($b.Attesa -and $b.Attesa.Tipo -in 'POS', 'RETE') { $pc = $b.Attesa } }
    elseif ($bl) { $pc = PosAperto $id }
    if ($pc) {
        $nome = (ChiE $pc.Ip $pc.Porta).Nome
        $riparte = { param($sec) $f = (Get-Date).AddSeconds($sec); $no = $true; while ($no -and (Get-Date) -lt $f -and -not $s.P.HasExited) { Start-Sleep -Milliseconds 300; $x = [RegVita]::Leggi([uint32]$id); $no = [bool]($x -and $x.Bloccata) }; -not $no -and -not $s.P.HasExited }
        $k = [RegNet]::Stacca($pc.Ip, $pc.Porta, $pc.Locale); if ($k -eq 0) { $b.Staccato = Get-Date }; $ok = $k -eq 0 -and (& $riparte 4)
        # la parte di TS Retail che parla con il POS non se ne accorge: chiede solo, di continuo, se e arrivato qualcosa. Le chiudo la presa di rete: alla domanda seguente riceve un errore e torna indietro
        if (-not $ok -and -not $s.P.HasExited) {
            if (ChiudiPresaPos $s $b $pc) { if (-not $b.Staccato) { $b.Staccato = Get-Date }; $ok = & $riparte 10 }
        }
        if ($ok) { ScriviEsito 'attenzione' $id ('TS Retail e ripartito senza chiuderlo: la vendita dovrebbe essere ancora aperta. Se mostra un errore tocca OK o Continua, non Esci. ' + $(if ($posFinito -or -not $asp) { 'Se sulla ricevuta del POS il pagamento risulta riuscito, il cliente HA GIA PAGATO: chiudi la vendita senza mandare di nuovo l importo al POS.' } else { 'Stava aspettando "' + $nome + '": guarda li se il cliente ha pagato, prima di rifare il pagamento.' })); return }
        RegScrivi ('TS Retail non si sblocca senza chiuderlo (' + $k + ')' + $(if ($s.P.HasExited) { ': si e chiuso da solo' } else { ': lo chiudo' }))
    }
    # i programmi che ha aperto lui dalla sua stessa cartella (non EpsonFpMate)
    $figli = @(Get-CimInstance Win32_Process -Filter ('ParentProcessId=' + $id) | Where-Object { $_.ExecutablePath -and (Split-Path $_.ExecutablePath) -eq (Split-Path $s.Path) -and $_.Name -notmatch $altriRx })
    $s.Pulsante = $true
    if (-not $bl) { [void]$s.P.CloseMainWindow(); [void]$s.P.WaitForExit(5000) }   # risponde: prima glielo chiedo
    if (-not $s.P.HasExited) { Stop-Process -Id $id -Force; [void]$s.P.WaitForExit(10000) }
    if (-not $s.P.HasExited) { $s.Pulsante = $false; ScriviEsito 'no' $id 'TS Retail non si lascia chiudere: riavvia il PC.'; return }
    foreach ($f in $figli) { Stop-Process -Id $f.ProcessId -Force }
    Start-Sleep -Milliseconds 700; $p = ApriCome $s.Apri
    # il pagamento: e da controllare?
    $av = ''; $rif = 'rifai lo scontrino senza mandare di nuovo l importo al POS.'
    if ($asp -and $posFinito) { $av = 'Se sulla ricevuta del POS il pagamento risulta riuscito, il cliente HA GIA PAGATO: ' + $rif }
    elseif ($asp) { $av = 'Stava aspettando ' + $(if ($b.Attesa) { '"' + $b.Attesa.Nome + '"' } else { 'la cassa automatica' }) + ': guarda li se il cliente ha pagato, prima di rifare la vendita.' }
    elseif ($v.PosT -and -not $v.Stampa) {
        $y = $(if ($fpm.Usato) { Passaggio $v.PosT.AddSeconds(-3) (Get-Date) })
        if (-not ($y -and $y.Dato)) { $av = 'Il POS aveva gia risposto alle ' + (OraDi $v.PosT) + ' e non vedo passare lo scontrino: guarda la ricevuta del POS e controlla lo scontrino di quella vendita. Se il cliente ha pagato, ' + $rif }
    }
    if ($p) { ScriviEsito $(if ($av) { 'attenzione' } else { 'ok' }) $p.Id ('Fatto, TS Retail si sta riaprendo.' + $(if ($av) { ' ' + $av } else { '' })) }
    else { ScriviEsito 'no' 0 ('Ho chiuso TS Retail ma non riesco a riaprirlo: aprilo dalla sua icona.' + $(if ($av) { ' ' + $av } else { '' })) }
    Uscita $s $false $false; $aperte.Remove($id); $vista.Remove($id)
}

# solo quello che serve: rapporti degli ultimi 30 giorni (max 40 blocchi normali, 40 segnalati o chiusi a mano, 40 errori), copie della memoria: le ultime 3, non piu vecchie di 7 giorni
function Pulisci {
    foreach ($che in 'blocco_*', 'errore_*') {
        $copie = 0; $n = @{ $true = 0; $false = 0 }
        foreach ($b in @(Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -like $che } | Sort-Object Name -Descending)) {
            $imp = Test-Path -LiteralPath (Join-Path $b.FullName 'importante.txt'); $n[$imp]++
            if ($n[$imp] -gt 40 -or $b.CreationTime -lt (Get-Date).AddDays(-30)) { Remove-Item -LiteralPath $b.FullName -Recurse -Force; continue }
            $dm = @(Get-ChildItem -LiteralPath $b.FullName -Filter '*.dmp'); if ($dm.Count) { $copie++; if ($copie -gt 3 -or $b.CreationTime -lt (Get-Date).AddDays(-7)) { $dm | Remove-Item -Force } }
        }
    }
    if ((Get-Item -LiteralPath $log).Length -gt 200KB) { $u = @(Get-Content -LiteralPath $log | Select-Object -Last 300); $u | Set-Content -LiteralPath $log -Encoding UTF8 }
    # elenco dei problemi: 90 giorni
    $f = FileProblemi
    if ((Get-Item -LiteralPath $f).Length -gt 300KB) { $lim = (Get-Date).AddDays(-90).ToString('yyyy-MM-dd'); $u = @(Get-Content -LiteralPath $f -Encoding UTF8); @($u[0]) + @($u | Select-Object -Skip 1 | Where-Object { $_ -gt $lim } | Select-Object -Last 3000) | Set-Content -LiteralPath $f -Encoding UTF8 }
}

# email con il rapporto (max 10 al giorno), se l email del negozio e impostata
function MandaRapporto($cart, $oggetto) {
    if ($env:REG_TEST -eq '1' -and -not $env:REG_EMAIL) { return }
    Set-Content -LiteralPath (Join-Path $cart 'email.txt') -Value $oggetto -Encoding UTF8
    # in un altro processo: se Internet non va, il registratore non deve fermarsi ad aspettare
    Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $PSCommandPath + '"'), 'email', ('"' + $cart + '"')) -WindowStyle Hidden
}
function EmailRapporto($cart) {
    $fo = Join-Path $cart 'email.txt'; $oggetto = [string](Get-Content -LiteralPath $fo -TotalCount 1 -Encoding UTF8); Remove-Item -LiteralPath $fo -Force
    $cfg = LeggiEmail
    if (-not $cfg -or -not $cfg.Avvisi -or -not $oggetto) { return }
    $fc = Join-Path $dir 'email_oggi.txt'
    $oggi = (Get-Date).ToString('yyyy-MM-dd'); $n = 0
    $c = @(Get-Content -LiteralPath $fc)
    if ($c.Count -eq 2 -and $c[0] -eq $oggi) { $n = [int]$c[1] }
    if ($n -ge 10) { return }
    $testo = (Get-Content -LiteralPath (Join-Path $cart 'RAPPORTO.txt') -Raw) + "`r`n`r`nCartella sul PC: " + $cart + "`r`nPer l assistenza: Diagnosi (4) > 4 sul PC, oppure l icona 'Blocchi cassa - file per assistenza'."
    $file = @('schermo.jpg', 'tocchi_prima.jpg', 'dove_era_fermo.txt', 'log_programma.txt' | ForEach-Object { Join-Path $cart $_ } | Where-Object { Test-Path -LiteralPath $_ })
    if ($env:REG_EMAIL) { @(('A: ' + $cfg.Avvisi), ('Oggetto: [BLOCCO CASSA] ' + $cfg.Negozio + ' - ' + $env:COMPUTERNAME + ' - ' + $oggetto), $testo, ('Allegati: ' + (@($file | Split-Path -Leaf) -join ', '))) | Add-Content -LiteralPath $env:REG_EMAIL -Encoding UTF8; return }   # solo per i test
    if (InviaEmail $cfg $cfg.Avvisi ('[BLOCCO CASSA] ' + $cfg.Negozio + ' - ' + $env:COMPUTERNAME + ' - ' + $oggetto) $testo $file 2) {
        @($oggi, [string]($n + 1)) | Set-Content -LiteralPath $fc -Encoding ASCII
    } else { RegScrivi ('Email del blocco non mandata: ' + $script:ErroreEmail) }
}

# --- messaggi di errore del programma di cassa ---
$ocr = $null; $erroriVisti = @{}
# legge le scritte da una foto con il lettore di Windows (OCR): serve per le finestre disegnate, dove il testo non si puo leggere
function LeggiFoto($byte, $x, $y, $l, $a) {
    if ($false -eq $script:ocr) { return '' }
    try {
        if ($null -eq $script:ocr) {
            Add-Type -AssemblyName System.Runtime.WindowsRuntime, System.Drawing
            [void][Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
            [void][Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
            [void][Windows.Storage.StorageFile, Windows.Foundation, ContentType = WindowsRuntime]
            $script:comeTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
            $script:ocr = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
            if (-not $script:ocr) { $script:ocr = $false; return '' }
        }
        $aspetta = { param($op, $tipo) $t = $script:comeTask.MakeGenericMethod($tipo).Invoke($null, @($op)); [void]$t.Wait(10000); $t.Result }
        $ms = New-Object IO.MemoryStream(, $byte); $img = New-Object System.Drawing.Bitmap $ms
        $v = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $r = [System.Drawing.Rectangle]::Intersect((New-Object System.Drawing.Rectangle(($x - $v.Left), ($y - $v.Top), $l, $a)), (New-Object System.Drawing.Rectangle(0, 0, $img.Width, $img.Height)))
        $f = Join-Path $env:TEMP 'registratore_ocr.png'
        $rit = $img.Clone($r, $img.PixelFormat); $rit.Save($f, [System.Drawing.Imaging.ImageFormat]::Png); $rit.Dispose(); $img.Dispose(); $ms.Dispose()
        $file = & $aspetta ([Windows.Storage.StorageFile]::GetFileFromPathAsync($f)) ([Windows.Storage.StorageFile])
        $st = & $aspetta ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
        $dec = & $aspetta ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($st)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $sb = & $aspetta ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        $res = & $aspetta ($script:ocr.RecognizeAsync($sb)) ([Windows.Media.Ocr.OcrResult])
        $st.Dispose(); Remove-Item -LiteralPath $f -Force
        return ((@($res.Lines | ForEach-Object { $_.Text }) -join ' | '))
    } catch { RegScrivi ('lettura della foto non riuscita: ' + $_.Exception.Message); return '' }
}
function ColpaErrore($t) {
    if ($t -match '(?i)exception|eccezione|violazione|violation|riferimento a un oggetto|object reference|non gestita|unhandled|smesso di funzionare|0x[0-9a-f]{6,}') { return 'TS RETAIL' }
    if ($t -match '(?i)\bpos\b|bancomat|terminale|transazione|carta di credito|pagamento elettronico') { return 'POS' }
    if ($t -match '(?i)stampante|fiscale|epson|scontrin|fine carta|carta esaurita|coperchio|cassetto') { return 'STAMPANTE' }
    if ($t -match '(?i)paypod|cassa automatica|banconot|monet') { return 'PAYPOD' }
    if ($t -match '(?i)\bsql|database|deadlock|server|connession|connection') { return 'DATABASE' }
    'TS RETAIL'
}
function Messaggi {
    $m = $null
    while ([RegMsg]::Aperti.TryDequeue([ref]$m)) { MsgFpMate $m $m.Testo; [void]$attivita.Add([pscustomobject]@{ T = $m.Quando; Testo = ('si apre un messaggio: "' + $m.Titolo + '" ' + $m.Testo + ' ' + $m.Pulsanti); Elem = '' }) }
    while ([RegMsg]::Pronti.TryDequeue([ref]$m)) {
        $testo = $m.Testo
        if ($m.DaLeggere) {
            $testo = LeggiFoto $m.Foto $m.X $m.Y $m.L $m.A
            [void]$attivita.Add([pscustomobject]@{ T = $m.Quando; Testo = ('si apre un messaggio: "' + $m.Titolo + '" ' + $testo); Elem = '' })
        }
        MsgFpMate $m $testo
        $tutto = $m.Titolo + ' | ' + $testo
        if ($tutto -notmatch $errRx -or ($testo -match $normaleRx -and $testo -notmatch $forteRx)) { continue }
        $colpa = ColpaErrore $testo
        $breve = '"' + $m.Titolo + '": ' + $testo; if ($breve.Length -gt 300) { $breve = $breve.Substring(0, 300) + '...' }
        # lo stesso messaggio (anche con numeri diversi) nella stessa giornata: solo una riga, senza un altra foto
        $k = ($tutto -replace '\d+', '#'); $gia = $erroriVisti[$k]; $ora = Get-Date
        if ($gia -and $gia.Giorno -eq $ora.Date) {
            $gia.Volte++
            if (($ora - $gia.Ultimo).TotalSeconds -ge 60) { ScriviProblema $m.Quando 'ERRORE' 0 $colpa ($breve + ' (oggi ' + $gia.Volte + ' volte)') $gia.Cart }
            $gia.Ultimo = $ora; continue
        }
        $cart = Join-Path $dir ('errore_' + $m.Quando.ToString('yyyy-MM-dd_HH-mm-ss'))
        New-Item -ItemType Directory -Force -Path $cart | Out-Null
        [IO.File]::WriteAllBytes((Join-Path $cart 'schermo.jpg'), $m.Foto)
        $p = Get-Process -Id $m.Pid; $s = @{ P = $p; Nome = [string]$p.ProcessName; Path = [string]$p.Path; Etichetta = $(if ($p.Path -match $altriRx) { $p.ProcessName.ToUpper() } else { 'TS RETAIL' }) }
        $b = @{ Inizio = $m.Quando; Motivo = ('MESSAGGIO DI ERRORE: ' + $breve); Fine = $null; Cart = $cart; Tocchi = @(SalvaTocchi $cart $m.Quando) }
        $r = @(('MESSAGGIO DI ERRORE sullo schermo della cassa: ' + $breve), ('Riguarda: ' + $colpa), '', ('Negozio:   ' + (NomeNegozio) + '    PC: ' + $env:COMPUTERNAME), ('Quando:    ' + $m.Quando.ToString('dd/MM/yyyy HH:mm:ss')), ('Programma: ' + $s.Nome + '   ' + $s.Path), ('Pulsanti:  ' + $m.Pulsanti), '', '--- Cosa e successo prima (3 minuti) ---')
        $r += @(Cronologia $s $b $m.Quando.AddSeconds(2)); $r += @('', '--- Apparecchi della cassa in rete ---')
        foreach ($x in [RegNet]::Bersagli) { $r += ('  ' + ([string]$x.Nome).PadRight(27) + ' ' + ([string]$x.Ip).PadRight(17) + (StatoBers $x)) }
        $ev = @(EventiWindows $s $m.Quando.AddMinutes(-5)); if ($ev.Count) { $r += @('', '--- Errori di Windows ---') + $ev }
        $r += @('', '--- File in questa cartella ---', 'schermo.jpg: lo schermo con il messaggio'); if ($b.Tocchi.Count) { $r += 'tocchi_prima.jpg: lo schermo a ogni tocco, gli ultimi ' + $b.Tocchi.Count + ' prima del messaggio (cerchio rosso = dove hanno toccato; il numero e quello scritto nella cronologia)' }
        $r | Set-Content -LiteralPath (Join-Path $cart 'RAPPORTO.txt') -Encoding UTF8
        LogProgramma $b
        $erroriVisti[$k] = @{ Giorno = $ora.Date; Ultimo = $ora; Volte = 1; Cart = (Split-Path $cart -Leaf) }
        ScriviProblema $m.Quando 'ERRORE' 0 $colpa $breve (Split-Path $cart -Leaf)
        RegScrivi ('ERRORE sullo schermo: ' + $breve + ' -> ' + $cart)
        Log ('Registratore: messaggio di errore della cassa: ' + $breve)
        Pulisci
    }
}
# apparecchi che spariscono dalla rete e tornano (entro 2 ore: piu a lungo = spento apposta, es. negozio chiuso), due apparecchi con lo stesso IP.
# Se uno sparisce di continuo (es. POS in Wi-Fi) scrivo le prime 5 volte del giorno, poi una ogni 10
$reteOggi = @{}
function NovitaRete($cassaAperta) {
    $n = $null
    while ([RegNet]::Novita.TryDequeue([ref]$n)) {
        $dal = Get-Date; if ($n[0] -ne 'mac') { $dal = [datetime]::ParseExact($n[4], 'yyyy-MM-dd HH:mm:ss', $null) }
        if ($n[0] -eq 'giu') { $giu[$n[2]] = $dal; RegScrivi ('RETE: "' + $n[1] + '" (' + $n[2] + ') non risponde piu') }
        elseif ($n[0] -eq 'torna') {
            $sec = [int]$n[3]; RegScrivi ('RETE: "' + $n[1] + '" (' + $n[2] + ') risponde di nuovo dopo ' + $sec + ' secondi')
            if ($sec -ge 10 -and $sec -le 7200 -and $cassaAperta) {
                $o = $reteOggi[$n[2]]; if (-not $o -or $o.Giorno -ne $dal.Date) { $o = @{ Giorno = $dal.Date; Volte = 0 }; $reteOggi[$n[2]] = $o }
                $o.Volte++; if ($o.Volte -gt 5 -and $o.Volte % 10) { continue }
                $insieme = @([RegNet]::Bersagli | Where-Object { $_.Ip -ne $n[2] -and $giu.ContainsKey($_.Ip) -and [math]::Abs(($giu[$_.Ip] - $dal).TotalSeconds) -le 20 } | ForEach-Object { $_.Nome })
                ScriviProblema $dal 'RETE' $sec $(if ($insieme.Count) { 'RETE DEL NEGOZIO' } else { $n[1] }) ('"' + $n[1] + '" (' + $n[2] + ') non ha risposto in rete per ' + $sec + ' secondi' + $(if ($insieme.Count) { ', insieme a ' + ($insieme -join ', ') + ': cavo del PC, switch o router' } else { ': spento, cavo o switch' }) + $(if ($o.Volte -gt 5) { ' (oggi ' + $o.Volte + ' volte)' } else { '' })) ''
            }
        } elseif ($n[0] -eq 'mac') {
            RegScrivi ('RETE: "' + $n[1] + '" (' + $n[2] + ') cambia scheda di rete: ' + $n[4])
            ScriviProblema (Get-Date) 'STESSO IP' 0 $n[1] ('all indirizzo ' + $n[2] + ' ("' + $n[1] + '") adesso risponde un altro apparecchio (' + $n[4] + '): o e stato cambiato, o due apparecchi hanno lo stesso IP') ''
        }
    }
}
# che errore ha avuto, dagli eventi di Windows: eccezione .NET (1026), oppure codice e modulo dove e successo (1000): il modulo puo essere del driver della stampante o del POS
function ErroreDaEventi($s, $ev) {
    if (-not $ev.Count) { return '' }
    $e = (@($ev | Where-Object { $_.Id -eq 1026 }) + $ev)[0]; $m = [string]$e.Message -replace '\s+', ' '
    if ($m -match '(Exception Info|Informazioni sull.eccezione)\s*:\s*(\S+)') { return $Matches[2] }
    $mod = ''; if ($e.Id -eq 1000) { $mod = [string]@($e.Properties)[3].Value }
    $(if ($m -match '(0x[c-e][0-9a-f]{7})') { 'codice ' + $Matches[1] } else { 'chiusura per errore' }) + $(if ($mod -and $mod -notlike ($s.Nome + '.*')) { ' nel modulo ' + $mod } else { '' })
}
# il programma non c e piu: chiuso normalmente (niente), a forza da Task Manager, o andato in errore
function Uscita($s, $tm, $tmVecchio) {
    $cod = $null; try { $cod = $s.P.ExitCode } catch { }
    if ($cod -eq -1073741510) { $cod = 0 }   # 0xC000013A: chiuso dalla X della sua finestra nera (TSDesktopPortal, quello che disegna le pagine). E una chiusura normale
    if ($tmVecchio -and $cod -eq 0 -and -not $s.B) { $tm = $false }   # Task Manager lasciato aperto da un pezzo: chiusura normale
    $quando = Get-Date; try { $quando = $s.P.ExitTime } catch { }
    # solo gli errori di QUESTA apertura del programma, non quelli di prima
    $da = $quando.AddMinutes(-1); if ($s.Nato -and $s.Nato -gt $da) { $da = $s.Nato }
    $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1026; StartTime = $da } | Where-Object { ([string]$_.Message + ' ' + (@($_.Properties | ForEach-Object { [string]$_.Value }) -join ' ')) -match [regex]::Escape($s.Nome) })
    $crash = ErroreDaEventi $s $ev
    if ($crash) { } elseif ($null -ne $cod -and $cod -lt -1 -and $cod -ne -805306369) { $crash = 'codice ' + ('0x{0:X8}' -f $cod) }
    if ($s.Nome -like 'EpsonFpMate*' -and -not $crash -and -not $s.B) { return }   # EpsonFpMate chiuso: lo dice GuardaFpMate, se non si riapre
    # chiuso dalla finestra di Windows "il programma non risponde". Con Windows 11 il codice e 0, come una chiusura normale: ma era bloccato, e quella finestra era davanti poco prima
    $daWindows = $cod -eq -805306369 -or ($cod -eq 0 -and -not $tm -and -not $s.Pulsante -and $s.B -and $s.B.Tipo -eq 'nr' -and @($attivita.ToArray() | Where-Object { $_.T -gt $quando.AddSeconds(-30) -and $_.T -le $quando.AddSeconds(1) -and $_.Testo -match '"Microsoft Windows" \(dwm\)' }).Count)
    $aMano = $tm -or $daWindows -or $cod -eq -1 -or $s.Pulsante
    if ($s.B) { if ([RegNet]::Esatto) { [void][RegEtw]::Aspetta(6000) }; AggiornaAttesa $s.B }
    # si chiude normalmente (fine giornata: salva e chiude): la finestra ferma per un po mentre si chiude non e un problema
    if ($s.B -and $s.B.Tipo -eq 'nr' -and -not $crash -and -not $aMano -and $cod -eq 0 -and -not $s.B.Segnalato -and ($quando - $s.B.Inizio).TotalSeconds -lt 40 -and -not ($s.B.Attesa -and $s.B.Attesa.Tipo -in 'POS', 'STAMPANTE', 'PAYPOD', 'RETE', 'ALTRO' -and -not (SoloSfondo $s.B.Attesa.Ip $s.B.Inizio $quando $s.Nato ($s.B.Attesa.Tipo -eq 'POS')))) { Annulla $s; return }
    if (-not $s.B) {
        if (-not $crash -and -not $aMano) { return }
        Apri $s 'uscita' $(if ($crash) { 'il programma si chiude per errore' } else { 'il programma viene chiuso a forza' }) $quando
    }
    # chi e alla cassa lo ha sbloccato con il pulsante, e all errore di rete il programma si e chiuso: non e andato in errore da solo
    $nostro = $crash -and $s.B.Staccato -and $quando -ge $s.B.Staccato
    $s.B.Crash = $(if ($nostro) { '' } else { $crash })
    Chiudi $s 'chiuso' $quando $(if ($nostro) { 'chi e alla cassa ha toccato il pulsante: ho staccato il POS, il programma si e chiuso con un errore (' + $crash + ') e l ho riaperto' } elseif ($crash) { 'si e chiuso da solo per errore (' + $crash + ')' } elseif ($s.Pulsante) { 'chi e alla cassa lo ha chiuso e riaperto con il pulsante' } elseif ($daWindows) { 'chiuso dalla finestra di Windows "non risponde" da chi era alla cassa (per esempio con "Termina processo")' } elseif ($tm) { 'chiuso con Task Manager (Gestione attivita)' } elseif ($cod -eq 0) { 'il programma e stato chiuso' } else { 'chiuso a forza (codice ' + $cod + ')' })
}

function Guarda {
    $m = New-Object System.Threading.Mutex($false, 'Global\RegistratoreBlocchiCassa')
    if (-not $m.WaitOne(0)) { return }
    RegScrivi ('Registratore avviato (soglia ' + $sogliaSec + ' s)')
    AvviaOcchio
    AggiornaRete; LeggiFpMate
    [RegVita]::Soglia = $sogliaSec; [RegMsg]::Errore = New-Object System.Text.RegularExpressions.Regex $errRx
    if ($env:REG_ETW -notin '0', 'tabella') { [RegEtw]::Avvia() }; [RegNet]::SoloTabella = ($env:REG_ETW -eq 'tabella')
    $br = New-Object 'System.Collections.Generic.HashSet[uint32]'; foreach ($p in @(Get-Process -Name chrome, msedge, firefox, iexplore, opera)) { [void]$br.Add([uint32]$p.Id) }; [RegNet]::Browser = $br
    [RegNet]::Avvia(); [RegPc]::Avvia(); [RegVita]::Avvia(); [RegMsg]::Avvia(); $script:reteDal = Get-Date
    $null = ProcDump; ChiediPila
    Pulisci
    $aperte = @{}; $noti = @{}; $vista = @{}; $ferme = @{ Giorno = $null; Volte = 0 }
    $giro = 0; $tmVisto = [datetime]::MinValue; $tmDal = $null; $fileRete = ''; $comeRete = ''; $notaDal = $null; $notaDi = $null
    while ($true) {
        # Windows si spegne: i programmi si chiudono per questo, non e un problema
        if ([RegFin]::InChiusura()) { Start-Sleep -Seconds 3; continue }
        $giro++; $ora = Get-Date
        $proc = @(Get-Process); $vivi = @{}; $tm = $false
        $princ1 = [RegFin]::Principali()
        $cassa = New-Object 'System.Collections.Generic.HashSet[uint32]'; $conFin = New-Object 'System.Collections.Generic.HashSet[uint32]'; $br = New-Object 'System.Collections.Generic.HashSet[uint32]'
        foreach ($p in $proc) {
            $id = $p.Id; $vivi[$id] = 1
            $n = $noti[$id]
            if (-not $n -or $n.Nome -ne $p.ProcessName) {
                $path = [string]$p.Path; $t = ''
                if ($id -ne $PID -and $path -notmatch 'Microsoft SQL Server') { if ($p.ProcessName -match $altriRx) { $t = 'A' } elseif ($path -match $cassaRx -or $p.ProcessName -match $cassaRx) { $t = 'C' } elseif ($path -match $altriRx) { $t = 'A' } }
                $n = @{ Nome = $p.ProcessName; Tipo = $t; Path = $path }; $noti[$id] = $n; if ($t) { $nomiPid[$id] = $p.ProcessName }
            }
            if ($p.ProcessName -eq 'Taskmgr') { $tm = $true } elseif ($p.ProcessName -in 'chrome', 'msedge', 'firefox', 'iexplore', 'opera') { [void]$br.Add([uint32]$id) }
            if (-not $n.Tipo) { continue }
            [void]$cassa.Add([uint32]$id)
            if ($princ1.ContainsKey([uint32]$id)) {
                [void]$conFin.Add([uint32]$id)
                if (-not $aperte.ContainsKey($id)) {
                    $null = $p.Handle; $av = ''; $na = $null; try { $na = $p.StartTime; $av = $na.ToString('dd/MM HH:mm:ss') } catch { }; $ve = ''; try { $ve = [string]$p.MainModule.FileVersionInfo.FileVersion } catch { }
                    $aperte[$id] = @{ P = $p; Nome = $p.ProcessName; Path = $n.Path; Etichetta = $(if ($n.Tipo -eq 'C') { 'TS RETAIL' } else { $p.ProcessName.ToUpper() }); Titolo = ''; Versione = $ve; Avviato = $av; Nato = $na; B = $null; UltAttese = @(); FermaDal = $null; Apri = $(if ($n.Tipo -eq 'C') { ComeAperto $p } else { $null }) }
                }
                $ti = [RegFin]::Una($princ1[[uint32]$id]).Titolo; if ($ti) { $aperte[$id].Titolo = $ti }
            }
        }
        [RegNet]::Browser = $br; [RegNet]::Pids = $cassa; [RegMsg]::Pids = $cassa; [RegFilm]::Pids = $cassa; [RegVita]::Pids = $conFin
        if ($env:REG_DEBUG -and $giro % 5 -eq 0) { RegScrivi ('debug: cassa ' + (@($aperte.Values | ForEach-Object { $_.Nome + '/' + $_.P.Id }) -join ' ') + ', memoria ' + [math]::Round((Get-Process -Id $PID).WorkingSet64 / 1MB) + ' MB') }
        # Task Manager aperto con la cassa accesa: di solito serve a chiuderla. Preparo le prove adesso, prima che la chiudano
        if ($tm) {
            if (-not $tmDal) {
                $tmDal = $ora
                foreach ($s in @($aperte.Values)) { if ($s.Etichetta -eq 'TS RETAIL') { if (-not $s.B) { Apri $s 'taskmgr' 'hanno aperto Task Manager per chiudere il programma' $ora }; if ($s.B) { Raccogli $s $s.B; AvviaDump $s $s.B } } }
            }
            $tmVisto = Get-Date
        } else { $tmDal = $null }

        # 1) programmi chiusi
        foreach ($id in @($aperte.Keys)) {
            if ($vivi.ContainsKey($id) -and -not $aperte[$id].P.HasExited) { continue }
            Uscita $aperte[$id] (((Get-Date) - $tmVisto).TotalSeconds -lt 20) ($tmDal -and ((Get-Date) - $tmDal).TotalMinutes -ge 5)
            $aperte.Remove($id); $vista.Remove($id)
        }
        # 2) blocchi finiti e blocchi in corso (la finestra non risponde)
        $f = $null
        while ([RegVita]::Finiti.TryDequeue([ref]$f)) {
            $s = $aperte[[int]$f.Pid]; if (-not $s) { continue }
            $sec = [int]($f.Al - $f.Dal).TotalSeconds
            if (-not $s.B) { $s.B = NuovoBlocco $s 'nr' 'la finestra del programma non risponde' $f.Dal }
            if ($f.Cpu -ge 0) { $s.B.Cpu = $f.Cpu }
            if ($s.B.Tipo -in 'nr', 'taskmgr') { Chiudi $s 'ripartito' $f.Al ($(if ($s.B.Staccato) { 'chi e alla cassa ha staccato il collegamento con il POS con il pulsante, e il programma e ripartito dopo ' } else { 'il programma riparte da solo dopo ' }) + $sec + ' secondi') }
            if ($vista.ContainsKey([int]$f.Pid)) { $vista[[int]$f.Pid].Riparti() }   # i tocchi dati mentre era bloccata non contano per il punto 3
        }
        foreach ($s in @($aperte.Values)) {
            $x = [RegVita]::Leggi([uint32]$s.P.Id)
            if ($x -and $x.Bloccata) {
                if ($s.B -and $s.B.Tipo -eq 'ferma' -and $s.B.Modale) { Chiudi $s 'ripartito' $x.BloccoDal 'hanno risposto alla finestra aperta e il programma e andato avanti' }
                # prima "non cambiava" e adesso non risponde proprio: il blocco comincia qui, il resto e una nota
                elseif ($s.B -and $s.B.Tipo -eq 'ferma' -and -not $s.B.Segnalato) { $s.FermaDal = $s.B.Inizio; Annulla $s }
                if (-not $s.B) {
                    $bn = NuovoBlocco $s 'nr' 'la finestra del programma non risponde' $x.BloccoDal
                    if ($s.FermaDal) { $bn.Prima = 'gia dalle ' + (OraDi $s.FermaDal) + ' toccavano e sullo schermo non cambiava niente'; $s.FermaDal = $null }
                    Apri $s 'nr' $bn.Motivo $bn.Inizio $bn
                }
                elseif ($s.B.Tipo -ne 'nr') { $s.B.Tipo = 'nr'; $s.B.NrDal = $x.BloccoDal; $s.B.Attesa = $null; if ($x.BloccoDal -lt $s.B.Inizio) { $s.B.Inizio = $x.BloccoDal }; $s.B.Motivo = 'la finestra del programma non risponde' + $(if ($s.B.Segnalato) { ' (segnalato alla cassa)' } else { '' }) }
            }
            if ($s.B) { Segui $s } elseif ($s.Apri) { ProvaPila $s $ora }
            $s.UltAttese = @(Attese)
        }
        # 3) toccano ma sullo schermo non succede niente (bloccata senza "Non risponde")
        $pf = [int][RegW]::Pid([RegW]::GetForegroundWindow())
        $s = $aperte[$pf]
        if ($s -and (-not $s.B -or $s.B.Tipo -eq 'ferma') -and $princ1.ContainsKey([uint32]$pf)) {
            if (-not $vista.ContainsKey($pf)) { $vista[$pf] = New-Object RegVista }
            $v = $vista[$pf]
            $toccano = [RegW]::Tocchi([uint32]$pf, (Get-Date).AddSeconds(-8).Ticks)[0] -gt 0   # un cambiamento lo vedo anche 4 o 5 secondi dopo il tocco
            if ($v.Guarda([RegW]::Impronta([uint32]$pf), -not $toccano) -and $env:REG_DEBUG -and $toccano) { RegScrivi ('debug: la finestra cambia: ' + $v.Cosa) }
            if (-not $s.B) {
                # tocchi rimasti senza effetto: almeno 4 volte, il primo da almeno 15 secondi (gli ultimi 5 secondi non contano: l effetto si deve ancora vedere). Solo se prima ho visto lo schermo cambiare con i tocchi, e al massimo 8 volte al giorno
                $t = [RegW]::Tocchi([uint32]$pf, [math]::Max($v.Dal.Ticks, $v.Forse.Ticks), (Get-Date).AddSeconds(-5).Ticks); if ($ferme.Giorno -ne $ora.Date) { $ferme = @{ Giorno = $ora.Date; Volte = 0 } }
                if ($t[0] -ge 4 -and ((Get-Date).Ticks - $t[1]) -ge 150000000 -and $v.Visti -ge 3 -and $ferme.Volte -lt 8) { Apri $s 'ferma' ('hanno toccato ' + $t[0] + ' volte e sullo schermo non e cambiato niente (Windows non la segna "Non risponde")') ([datetime][long]$t[1]) }
            }
            elseif ($s.B.Modale -and [RegFin]::Una($princ1[[uint32]$pf]).Abilitata) { $v.Riparti(); Chiudi $s 'ripartito' $ora 'hanno risposto alla finestra aperta e il programma e andato avanti' }
            elseif ($v.Dal -gt $s.B.Inizio) { Chiudi $s 'ripartito' $v.Dal ('la finestra ha ripreso a cambiare dopo circa ' + [int]($v.Dal - $s.B.Inizio).TotalSeconds + ' secondi') }
        }
        # 4) segnalato alla cassa: pulsante "!" sullo schermo, Ctrl+Alt+B o icona "Cassa bloccata"
        $daIcona = Test-Path -LiteralPath $flagSegnala
        if ([RegW]::Segnala -or $daIcona) {
            [RegW]::Segnala = $false; $daPulsante = [RegW]::DaPulsante; [RegW]::DaPulsante = $false
            Remove-Item -LiteralPath $flagSegnala -Force
            $come = $(if ($daIcona) { 'icona "Cassa bloccata"' } elseif ($daPulsante) { 'pulsante "!" sullo schermo' } else { 'Ctrl+Alt+B' })
            $s = $aperte[$pf]; if (-not $s) { $s = @($aperte.Values | Sort-Object { $_.Etichetta -ne 'TS RETAIL' }, { -not $_.B }) | Select-Object -First 1 }   # se ce ne sono due, quello bloccato
            if (-not $s) { $pp = Get-Process -Id $pf; if ($pp) { $s = @{ P = $pp; Nome = $pp.ProcessName; Path = [string]$pp.Path; Etichetta = 'TS RETAIL'; Titolo = $pp.MainWindowTitle; Versione = ''; Avviato = ''; B = $null; UltAttese = @() }; $aperte[$pf] = $s } }
            if ($s) {
                if (-not $s.B) { $s.B = NuovoBlocco $s 'segnalato' ('segnalato da chi e alla cassa (' + $come + ')') (Get-Date); $nuovo = $true } else { $nuovo = $false }
                $s.B.Segnalato = $true; $s.B.SegnalatoAlle = Get-Date; CreaCartella $s $s.B; ScriviAdesso $s
                RegScrivi ('SEGNALATO alla cassa (' + $come + ')')
            } else { RegScrivi ('Segnalato alla cassa (' + $come + '), ma nessun programma di cassa aperto') }
            if (-not $daIcona -and $PSCommandPath) { Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $PSCommandPath + '"'), 'notasola') -WindowStyle Hidden }
            # la finestra della nota si apre subito, il resto delle prove lo raccolgo intanto
            $notaDal = Get-Date; $notaDi = $s
            if ($s) { if ($nuovo) { Apri $s 'segnalato' $s.B.Motivo $s.B.Inizio $s.B } else { Raccogli $s $s.B } }
        }
        # il POS ha gia risposto e TS Retail non lo legge, o toccano la cassa mentre aspetta il POS: apro io la finestra, gia sulla domanda. Decide sempre chi e alla cassa
        foreach ($s in @($aperte.Values)) {
            if (-not $s.B -or (NotaAperta)) { continue }
            $x = DaSbloccare $s; if (-not $x) { continue }
            ScriviAdesso $s; $notaDal = Get-Date; $notaDi = $s; RegScrivi $x
            Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $PSCommandPath + '"'), 'notasola', 'sblocca') -WindowStyle Hidden
        }
        GuardaLasciati
        # finche la finestra della nota e aperta le dico come sta la cassa, e guardo se hanno toccato CHIUDI E RIAPRI
        if ($notaDal) {
            if (-not $notaDi -or -not $notaDi.Apri -or $notaDi.P.HasExited) { $notaDi = @($aperte.Values | Where-Object { $_.Apri } | Sort-Object { -not $_.B }) | Select-Object -First 1 }   # (Apri: solo TS Retail, mai un altro programma)
            ScriviAdesso $notaDi
            if (Test-Path -LiteralPath $fileChiudi) {
                $x = @([string](Get-Content -LiteralPath $fileChiudi -TotalCount 1 -Encoding UTF8) -split '\|', 4); $vecchio = ((Get-Date) - (Get-Item -LiteralPath $fileChiudi).LastWriteTime).TotalSeconds -gt 60; Remove-Item -LiteralPath $fileChiudi -Force
                if ($x.Count -ge 2 -and -not $vecchio) { ChiudiRiapri ([int]$x[0]) ($x[1] -eq '1') ($x[2] -eq '1') ([string]$x[3]) }
            }
            if (((Get-Date) - $notaDal).TotalMinutes -ge 7) { $notaDal = $null; Remove-Item -LiteralPath $fileAdesso -Force }
        }
        foreach ($s in @($aperte.Values)) {
            if (-not $s.B) { continue }
            $da = ((Get-Date) - $s.B.Inizio).TotalSeconds
            # segnalato ma non bloccato: aspetto la nota (max 2 minuti), poi chiudo il rapporto
            if ($s.B.Tipo -eq 'segnalato' -and (($s.B.Cart -and (Test-Path -LiteralPath (Join-Path $s.B.Cart 'nota.txt'))) -or $da -ge 120)) { Chiudi $s 'segnalato' (Get-Date) 'segnalazione finita (il programma e ancora aperto)' }
            # Task Manager aperto ma la cassa non e stata chiusa: niente da salvare
            elseif ($s.B.Tipo -eq 'taskmgr' -and -not $s.B.Segnalato -and $da -ge 120) { Annulla $s }
            elseif ($s.B.Tipo -eq 'taskmgr' -and $da -ge 120) { Chiudi $s 'segnalato' (Get-Date) 'segnalazione finita (il programma e ancora aperto)' }
        }
        [RegNet]::Veloce = @($aperte.Values | Where-Object { $_.B }).Count -gt 0
        # come vedo la rete: con l ora esatta di ogni invio, con i contatori, o solo i collegamenti (utente non amministratore)
        if ($giro -ge 8) { $x = $(if ([RegNet]::Esatto) { 'ogni invio con l ora esatta' } elseif ([RegNet]::Negato) { 'solo i collegamenti (questo utente di Windows non e amministratore)' } else { 'contatori dei collegamenti (eventi di Windows non disponibili, errore ' + [RegEtw]::Errore + ')' }); if ($x -ne $comeRete) { $comeRete = $x; RegScrivi ('rete della cassa: vedo ' + $x) } }
        # 5) messaggi di errore, rete
        Messaggi
        NovitaRete ($aperte.Count -gt 0)
        GuardaFpMate $proc $ora ([bool]@($aperte.Values | Where-Object { $_.Etichetta -eq 'TS RETAIL' }).Count) ([bool]@($aperte.Values | Where-Object { $_.B }).Count)
        if ($giro % 15 -eq 0) {
            $x = @('dispositivi.txt', 'principale.txt' | ForEach-Object { [string](Get-Item -LiteralPath (Join-Path (CartellaManutenzione) $_)).LastWriteTime }) -join '|'
            if ($x -ne $fileRete -or $giro % 150 -eq 0) { $fileRete = $x; AggiornaRete }
            ImparaRete; LeggiFpMate
            if ($giro % 300 -eq 0) { foreach ($id in @($noti.Keys)) { if (-not $vivi.ContainsKey($id)) { $noti.Remove($id) } } }
            if ($giro % 150 -eq 0 -or $giro -eq 15) { [RegPc]::LiberaMemoria() }
            if ($giro % 150 -eq 0 -and -not @($aperte.Values | Where-Object { $_.B }).Count) { ChiediPila }
        }
        Start-Sleep -Milliseconds $(if ([RegNet]::Veloce) { 1000 } else { 2000 })
    }
}

switch ($modo) {
    'nota' { Nota $false }
    'notasola' { Nota $true ([string]$args[1] -eq 'sblocca') }
    'assistenza' { PerAssistenza }
    'pila' { ScriviPila $args[1] $args[2] $args[3] }
    'libreria' { ScaricaPila }
    'email' { EmailRapporto ([string]$args[1]) }
    default { Guarda }
}
#FINE_REGISTRATORE

#INIZIO_REGINSTALLA
# Installa il registratore dei problemi della cassa: parte all accesso di chiunque usi il PC (anche dopo l aggiornamento notturno)
$dirB = Join-Path $env:LOGDIR 'blocchi'
New-Item -ItemType Directory -Force -Path $dirB | Out-Null
& icacls.exe $dirB /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
$nuovo = Join-Path $env:LOGDIR 'registratore_nuovo.ps1'
$ps = Join-Path $env:LOGDIR 'registratore.ps1'
$cambiato = (-not (Test-Path -LiteralPath $ps)) -or ((Get-FileHash -LiteralPath $nuovo).Hash -ne (Get-FileHash -LiteralPath $ps).Hash)
if ($cambiato) { Move-Item -LiteralPath $nuovo -Destination $ps -Force } else { Remove-Item -LiteralPath $nuovo -Force }
# versione a parte (registratore_blocchi.bat) usata prima: tolgo il suo script e le sue icone
$vecchio = Join-Path $dirB 'registratore.ps1'
if (Test-Path -LiteralPath $vecchio) { Remove-Item -LiteralPath $vecchio -Force; $cambiato = $true; Log 'Registratore blocchi: tolta la versione a parte, ora e dentro questo file' }
Get-ChildItem -Path 'C:\Users\*\Desktop\*.lnk' | Where-Object { @('Cassa bloccata - scrivi cosa e successo.lnk', 'Blocchi cassa - file per assistenza.lnk') -contains $_.Name } | Remove-Item -Force
Remove-Item -LiteralPath (Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'Cassa bloccata - segnala (o Ctrl+Alt+B).lnk') -Force
$ok = $true
try {
    $gruppo = (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')).Translate([System.Security.Principal.NTAccount]).Value
    $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $ps + '"')
    $t = New-ScheduledTaskTrigger -AtLogOn
    # se si ferma (memoria, antivirus) riparte da solo entro 10 minuti
    $t.Repetition = (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 10)).Repetition
    # (la ripetizione qui sopra comincia al prossimo accesso a Windows: questa vale da subito, dopo un aggiornamento fatto di giorno)
    $t2 = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 10)
    $pr = New-ScheduledTaskPrincipal -GroupId $gruppo -RunLevel Highest
    $st = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -StartWhenAvailable
    Register-ScheduledTask -TaskName 'Registratore blocchi cassa' -Action $a -Trigger $t, $t2 -Principal $pr -Settings $st -Force -ErrorAction Stop | Out-Null
} catch { $ok = $false; Write-Host ('       ERRORE - attivita non creata: ' + $_.Exception.Message); Log ('Registratore blocchi: attivita non creata - ' + $_.Exception.Message) }
# PC con il database: attivita che legge i problemi di SQL quando la cassa si blocca (la fa partire il registratore)
if (@(Istanze).Count) {
    try {
        $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $env:LOGDIR 'problemi_sql.ps1') + '"')
        $pr = New-ScheduledTaskPrincipal -UserId (NomeSystem) -LogonType ServiceAccount -RunLevel Highest
        $st = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName 'Problemi SQL cassa' -Action $a -Principal $pr -Settings $st -Force -ErrorAction Stop | Out-Null
        Start-ScheduledTask -TaskName 'Problemi SQL cassa'   # la prima volta accende la registrazione dei problemi dentro SQL (se manca)
    } catch { Log ('Attivita Problemi SQL cassa non creata: ' + $_.Exception.Message) }
} else { Unregister-ScheduledTask -TaskName 'Problemi SQL cassa' -Confirm:$false; Remove-Item -LiteralPath (Join-Path $env:LOGDIR 'problemi_sql.ps1') -Force }
# registro del firewall: solo i pacchetti bloccati (per vedere se blocca il POS)
if (@(Get-NetFirewallProfile | Where-Object { $_.LogBlocked -ne 'True' }).Count) { Set-NetFirewallProfile -All -LogBlocked True -LogMaxSizeKilobytes 8192 }
# icone sul desktop di tutti
$w = New-Object -ComObject WScript.Shell
$d = [Environment]::GetFolderPath('CommonDesktopDirectory')
foreach ($x in @(@('Cassa bloccata - segnala', 'nota', 'C:\Windows\System32\imageres.dll,98'), @('Blocchi cassa - file per assistenza', 'assistenza', 'C:\Windows\System32\imageres.dll,165'))) {
    $l = $w.CreateShortcut((Join-Path $d ($x[0] + '.lnk'))); $l.TargetPath = 'powershell.exe'
    $l.Arguments = ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $ps + '" ' + $x[1]); $l.IconLocation = $x[2]; $l.Save()
}
# riavvio il registratore solo se e cambiato (o non gira)
function RegAccesi { Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and [string]$_.CommandLine -match 'registratore\.ps1"?\s*$' } }
$gira = @(RegAccesi)
if ($ok -and ($cambiato -or $gira.Count -eq 0)) {
    foreach ($g in $gira) { Stop-Process -Id $g.ProcessId -Force }
    # chiuso quello vecchio, per un momento Windows conta ancora accesa la sua attivita e una partenza chiesta adesso la ignora: aspetto che la dia per finita, e se non parte riprovo
    foreach ($n in 1..4) {
        $fine = (Get-Date).AddSeconds(10); while ([string](Get-ScheduledTask -TaskName 'Registratore blocchi cassa').State -eq 'Running' -and (Get-Date) -lt $fine) { Start-Sleep -Milliseconds 250 }
        Start-ScheduledTask -TaskName 'Registratore blocchi cassa'
        $fine = (Get-Date).AddSeconds(8); do { Start-Sleep -Seconds 1; $gira = @(RegAccesi) } until ($gira.Count -or (Get-Date) -ge $fine)
        if ($gira.Count) { Start-Sleep -Seconds 3; $gira = @(RegAccesi) }   # e resta acceso
        if ($gira.Count -or -not (Get-CimInstance Win32_ComputerSystem).UserName) { break }
    }
}
if (-not $ok) { }
elseif ($gira.Count) { Write-Host ('       OK - acceso: quando c e un problema salva cosa e successo e qual e la causa probabile' + $(if (LeggiEmail) { ' (e manda una email)' } else { ' (per averlo anche per email: opzione 3, poi 1)' })); Log 'Registratore blocchi cassa acceso' }
elseif (-not (Get-CimInstance Win32_ComputerSystem).UserName) { Write-Host '       OK - installato: parte quando qualcuno accede a Windows'; Log 'Registratore blocchi cassa installato (nessuno collegato a Windows)' }
else { Write-Host '       NO - installato ma non e partito: riavvia il PC'; Log 'Registratore blocchi cassa installato ma non partito' }
Write-Host '       Alla cassa: quando qualcosa non va tocca il pulsante rosso "!" sul bordo dello schermo (chiude e riapre anche TS Retail)'
Write-Host '       Elenco dei problemi: opzione 4, poi 5'
if (-not (Test-Path -LiteralPath (Join-Path $env:LOGDIR 'dispositivi.txt'))) { Write-Host '       IMPORTANTE: metti POS, stampante e Paypod di questa cassa con l opzione 3, poi 2: senza, non si puo dire da dove viene il problema' }
#FINE_REGINSTALLA

#INIZIO_REGTOGLI
# Toglie il registratore blocchi cassa (i rapporti restano in C:\Manutenzione\blocchi)
Unregister-ScheduledTask -TaskName 'Registratore blocchi cassa' -Confirm:$false
Unregister-ScheduledTask -TaskName 'Problemi SQL cassa' -Confirm:$false
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and [string]$_.CommandLine -match 'registratore\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
# eventi di rete di Windows che leggeva il registratore
& logman.exe stop 'Negozio rete cassa' -ets 2>&1 | Out-Null
$d = [Environment]::GetFolderPath('CommonDesktopDirectory')
Remove-Item -LiteralPath (Join-Path $d 'Cassa bloccata - segnala (o Ctrl+Alt+B).lnk'), (Join-Path $d 'Cassa bloccata - segnala.lnk'), (Join-Path $d 'Blocchi cassa - file per assistenza.lnk') -Force
Remove-Item -LiteralPath (Join-Path $env:LOGDIR 'registratore.ps1'), (Join-Path $env:LOGDIR 'problemi_sql.ps1') -Force
foreach ($i in @(Istanze)) { $cn = Connetti $i $false $false; if ($cn) { try { $null = SpegniProblemiSql $cn } catch { }; $cn.Close() } }
Set-NetFirewallProfile -All -LogBlocked False
Write-Host '       Registratore blocchi cassa tolto (i rapporti restano in C:\Manutenzione\blocchi)'
Log 'Registratore blocchi cassa tolto'
#FINE_REGTOGLI

#INIZIO_SQLADESSO
# Attivita "Problemi SQL cassa" (SYSTEM): la fa partire il registratore quando la cassa si blocca, sul PC con il database
$env:LOG = Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')
$f = Join-Path $PSScriptRoot 'blocchi\sql_adesso.txt'
$r = New-Object System.Collections.Generic.List[string]
foreach ($i in @(Istanze)) {
    $cn = Connetti $i $false $false
    if (-not $cn) { $r.Add('non riesco a leggere SQL ' + $i.Nome); continue }
    try { foreach ($x in @(SqlAdesso $cn)) { if ($x) { $r.Add([string]$x) } } } catch { $r.Add('lettura non riuscita: ' + $_.Exception.Message) }
    try { foreach ($p in (LeggiProblemiSql $cn (Get-Date).AddMinutes(-5) (Get-Date))) { $r.Add($p.Quando.ToString('HH:mm:ss') + ' ' + $p.Tipo + $(if ($p.Sec) { ' ' + $p.Sec + ' s' } else { '' }) + ': ' + $p.Testo) } } catch { }
    # SQL non registra i problemi (es. registratore messo da solo, senza FAI TUTTO della versione nuova): lo accendo, dopo aver salvato il valore originale
    try {
        $fb = Join-Path $PSScriptRoot 'backup_originale\sql_config.xml'
        if ([int](SqlValore $cn ("SELECT COUNT(*) FROM sys.dm_xe_sessions WHERE name = N'" + $SESSIONE_SQL + "'")) -eq 0 -and (Test-Path -LiteralPath $fb) -and @(Import-Clixml -LiteralPath $fb | Where-Object { $_.Istanza -eq $i.Server }).Count) {
            $null = SistemaConfigSql $cn $i
            Log ('Registrazione dei problemi SQL accesa: ' + (AccendiProblemiSql $cn))
        }
    } catch { Log ('Registrazione dei problemi SQL non accesa: ' + $_.Exception.Message) }
    $cn.Close()
}
if (-not $r.Count) { $r.Add('niente di strano in SQL: nessuna cassa ferma, nessuna richiesta lenta') }
Set-Content -LiteralPath ($f + '.tmp') -Value $r -Encoding UTF8
Move-Item -LiteralPath ($f + '.tmp') -Destination $f -Force
#FINE_SQLADESSO

#INIZIO_PROBLEMI
# Diagnosi > 5: elenco dei problemi della cassa registrati negli ultimi 30 giorni
$pr = @(LeggiProblemi (Get-Date).AddDays(-30))
Write-Host ''
Write-Host ('--- Problemi della cassa registrati negli ultimi 30 giorni (' + (NomeNegozio) + ', ' + $env:COMPUTERNAME + ') ---')
if ($pr.Count -eq 0) { Write-Host '   Nessuno.' }
foreach ($x in @(RigheAttese (Get-Date).AddDays(-30))) { Write-Host ('   (' + $x + ')') }
if ($pr.Count) {
    foreach ($x in @(RiassuntoProblemi $pr)) { Write-Host ('   ' + $x) }
    Write-Host ''
    Write-Host ('   Gli ultimi ' + [math]::Min(40, $pr.Count) + ' (il piu recente per primo, tra [ ] la causa probabile):')
    foreach ($x in @($pr | Sort-Object Quando -Descending | Select-Object -First 40)) { Write-Host ('   ' + (RigaProblema $x)) }
    Write-Host ''
    Write-Host '   Rapporti completi con le foto: C:\Manutenzione\blocchi  (tutti insieme per l assistenza: opzione 4, poi 4)'
}
#FINE_PROBLEMI

#INIZIO_TASTIERINO
# Tastierino a tocchi per il menu (schermi touch senza tastiera): scrive nella finestra del menu e si chiude insieme a lei
$cmd = [int]$args[0]
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Text;
public class FinestraTasti : System.Windows.Forms.Form {
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr dopo, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr p, IntPtr dopo, string c, string t);
  delegate bool Enu(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(Enu p, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  public static string Titolo(IntPtr h) { var b = new StringBuilder(300); GetWindowText(h, b, 300); return b.ToString(); }
  public static IntPtr Trova(string t) { IntPtr r = IntPtr.Zero; EnumWindows((h, l) => { if (IsWindowVisible(h) && Titolo(h).Contains(t)) { r = h; return false; } return true; }, IntPtr.Zero); return r; }
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint f, UIntPtr x);
  [DllImport("user32.dll")] static extern uint MapVirtualKey(uint c, uint t);
  // (SendKeys, mentre scrive, fa girare gli altri messaggi: con due tocchi veloci su un PC lento un tasto si perdeva)
  public static void Batti(byte vk) { byte s = (byte)MapVirtualKey(vk, 0); keybd_event(vk, s, 0, UIntPtr.Zero); keybd_event(vk, s, 2, UIntPtr.Zero); }
  public void Sopra() { SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x0013); }
  protected override bool ShowWithoutActivation { get { return true; } }
  protected override System.Windows.Forms.CreateParams CreateParams { get { var cp = base.CreateParams; cp.ExStyle |= 0x08000000 | 0x80 | 0x8; return cp; } }
}
'@
$TITOLO = 'Manutenzione PC negozi'
$f = New-Object FinestraTasti
$f.Text = 'Tastierino'; $f.FormBorderStyle = 'None'; $f.TopMost = $true; $f.StartPosition = 'Manual'; $f.BackColor = [System.Drawing.Color]::FromArgb(40, 44, 52)
$k = 1.0; try { $g = $f.CreateGraphics(); $k = $g.DpiX / 96; $g.Dispose() } catch { }
$l = [int](74 * $k); $m = [int](6 * $k)
$carattere = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
$tasti = @(@('7', '8', '9', 'CANC'), @('4', '5', '6', 'S'), @('1', '2', '3', 'N'), @('0', 'ABC', 'X', 'OK'))
$codici = @{ CANC = 8; OK = 13; S = 0x53; N = 0x4E }; foreach ($n in 0..9) { $codici[[string]$n] = 0x30 + $n }
for ($r = 0; $r -lt 4; $r++) {
    for ($c = 0; $c -lt 4; $c++) {
        $t = $tasti[$r][$c]
        # etichette e non pulsanti: un pulsante prenderebbe il posto della finestra del menu
        $b = New-Object System.Windows.Forms.Label; $b.Text = $t; $b.Tag = $t; $b.Font = $carattere; $b.TextAlign = 'MiddleCenter'; $b.ForeColor = [System.Drawing.Color]::White
        $b.BackColor = $(if ($t -eq 'OK') { [System.Drawing.Color]::FromArgb(30, 130, 60) } elseif ($t -in 'X', 'CANC') { [System.Drawing.Color]::FromArgb(150, 50, 50) } else { [System.Drawing.Color]::FromArgb(75, 82, 96) })
        $b.SetBounds($m + $c * ($l + $m), $m + $r * ($l + $m), $l, $l); $b.AccessibleName = 'tasto ' + $t
        $b.Add_MouseDown({
            $t = [string]$this.Tag
            if ($t -eq 'X') { $f.Close(); return }
            if ($t -eq 'ABC') { Start-Process osk.exe; return }
            $h = [FinestraTasti]::GetForegroundWindow()
            if (-not [FinestraTasti]::Titolo($h).Contains($TITOLO)) { $h = [FinestraTasti]::Trova($TITOLO); if ($h -ne [IntPtr]::Zero) { [void][FinestraTasti]::SetForegroundWindow($h); Start-Sleep -Milliseconds 150 } }
            if ([FinestraTasti]::Titolo([FinestraTasti]::GetForegroundWindow()).Contains($TITOLO)) { [FinestraTasti]::Batti($codici[$t]) }
        })
        $f.Controls.Add($b)
    }
}
$f.ClientSize = New-Object System.Drawing.Size(($m + 4 * ($l + $m)), ($m + 4 * ($l + $m)))
$wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$f.Location = New-Object System.Drawing.Point(($wa.Right - $f.Width - 10), ($wa.Bottom - $f.Height - 10))
$tm = New-Object System.Windows.Forms.Timer; $tm.Interval = 1000
$tm.Add_Tick({ if ($cmd -and -not (Get-Process -Id $cmd -ErrorAction SilentlyContinue)) { $f.Close() } else { $f.Sopra() } }); $tm.Start()
[System.Windows.Forms.Application]::Run($f)
Get-Process osk -ErrorAction SilentlyContinue | Stop-Process -Force
#FINE_TASTIERINO

#INIZIO_IPFISSO
# Impostazioni del negozio > 4: cambia SOLO l IP di questo PC (es. principale preparato in ufficio e portato al negozio)
Write-Host ''
Write-Host '   IP FISSO DI QUESTO PC  (cambia solo l indirizzo IP, il resto non lo tocca)'
$info = InfoRete
if (-not $info) { Write-Host '   Nessuna scheda di rete collegata al router: controlla il cavo (o la VPN) e riprova.'; return }
$ipVecchio = $info.Ip
Write-Host ('   Scheda ' + $info.Nome + ': IP ' + $info.Ip + '/' + $info.Pref + ' ' + $(if ($info.Dhcp) { '(automatico)' } else { '(fisso)' }) + ', router ' + $info.Gw + ', DNS ' + ($info.Dns -join ' '))
if (-not $info.Dhcp -and -not (RouterRisponde $info)) {
    Write-Host '   Il router non risponde con questo IP fisso: il PC e stato spostato in un altra rete (es. dall ufficio al negozio)?'
    if (-not (Chiedi '   Rimetto l IP automatico per vedere la rete nuova?' $true)) { Write-Host '   Niente cambiato.'; return }
    $n = RimettiAutomatico $info.Idx
    if (-not $n) { Write-Host '   Il router non da un IP automatico: IP lasciato automatico. Controlla cavo/VPN e rilancia.'; Log 'IP: rimesso automatico, ma il router non risponde'; return }
    $info = $n
    Write-Host ('   IP automatico ricevuto: ' + $info.Ip + ', router ' + $info.Gw)
}
$testo = 'NO = lascialo automatico'
$tieni = $null
if (-not $info.Dhcp) { $testo = 'AUTO = rimettilo automatico, NO = lascialo com e'; $tieni = $info.Ip }
$scelta = ScegliIp $info $testo -permettiAuto $tieni
if ($scelta -eq 'NO' -or (-not $info.Dhcp -and $scelta -eq $info.Ip)) { Write-Host ('   Niente cambiato: IP ' + $info.Ip + $(if ($info.Dhcp) { ' automatico' } else { ' fisso' })) }
elseif ($scelta -eq 'ERR') { Write-Host '   Indirizzo non valido: niente cambiato.' }
elseif ($scelta -eq 'AUTO') {
    if ($info.Dhcp) { Write-Host '   L IP e gia automatico.' }
    else { $n = RimettiAutomatico $info.Idx; if ($n) { Write-Host ('   OK - IP automatico: ' + $n.Ip); Log ('IP rimesso automatico (prima fisso ' + $info.Ip + ')') } else { Write-Host '   IP automatico messo, ma il router non da ancora un indirizzo: controlla cavo/VPN' } }
}
else {
    $r = MettiIpFisso $info $scelta
    Write-Host ('   ' + $(if ($r.Ok) { 'OK - ' } else { 'ERRORE - ' }) + $r.Testo)
    if ($r.Ok) {
        Write-Host '   Se questo e il PC principale: sulle casse secondarie TS Retail e la cartella condivisa usano il NOME di questo PC,'
        Write-Host ('   quindi vanno da sole. Se da qualche parte hai scritto il vecchio IP (' + $ipVecchio + '), cambialo con ' + $scelta + '.')
    }
}
#FINE_IPFISSO

#INIZIO_NUOVOPC
# Opzione 10: PC nuovo (Windows appena installato), PRIMA di TeamSystem.
# Si puo lanciare piu volte: quello che e gia fatto lo salta. Il ripristino (9 > 4) NON annulla questi passaggi.
Write-Host ''
Write-Host '   PC NUOVO PER UN NEGOZIO'
Write-Host '   Principale = ha il database SQL.  Secondario = cassa che usa il database del principale.'
Write-Host ''
# test automatici: le risposte arrivano gia tutte (NUOVO_RUOLO ...), niente conferme
$daTest = [bool]$env:NUOVO_RUOLO
$attuale = $env:COMPUTERNAME
$pend = [string](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName').ComputerName
$fRisp = Join-Path $env:LOGDIR 'nuovo_pc_risposte.txt'
$chiavi = @('NUOVO_RUOLO', 'NUOVO_NEGOZIO', 'NUOVO_NOMEPC', 'NUOVO_UTENTE', 'NUOVO_PASSWORD', 'NUOVO_PRINCIPALE', 'NUOVO_ISTANZA', 'NUOVO_COLLATION', 'NUOVO_SAPW', 'NUOVO_DATABASE', 'NUOVO_IPFISSO')
$segrete = @('NUOVO_PASSWORD', 'NUOVO_SAPW')
# variabili messe qui (non dai test): se rifaccio le domande le tolgo
$messe = New-Object System.Collections.Generic.List[string]
function Metti($k, $v) { if (-not [Environment]::GetEnvironmentVariable($k)) { [Environment]::SetEnvironmentVariable($k, [string]$v, 'Process'); $messe.Add($k) } }
function Togli { foreach ($k in $messe) { [Environment]::SetEnvironmentVariable($k, $null, 'Process') }; $messe.Clear() }
function Conferma($domanda, $var) {
    $v = [Environment]::GetEnvironmentVariable($var)
    if ($v) { return ($v -match '^[sSyY]') }
    if ($daTest) { return $false }
    Chiedi $domanda $true
}

# risposte gia date prima del riavvio (password protette da Windows, valgono solo su questo PC e per 7 giorni)
$confermato = $false
if ((Test-Path -LiteralPath $fRisp) -and (-not $daTest -or $env:NUOVO_RIUSA)) {
    $vecchie = $null
    try { if (((Get-Date) - (Get-Item -LiteralPath $fRisp).LastWriteTime).TotalDays -lt 7) { $vecchie = Get-Content -LiteralPath $fRisp -Raw | ConvertFrom-Json } } catch { }
    if ($vecchie) {
        Write-Host '   Ho le risposte che hai dato prima del riavvio:'
        Write-Host ('     Ruolo: ' + $(if ($vecchie.NUOVO_RUOLO -eq 'P') { 'PRINCIPALE' } else { 'SECONDARIO di ' + $vecchie.NUOVO_PRINCIPALE }) + '   Negozio: ' + $vecchie.NUOVO_NEGOZIO + '   Nome PC: ' + $vecchie.NUOVO_NOMEPC + '   Utente: ' + $vecchie.NUOVO_UTENTE)
        if ($vecchie.NUOVO_ISTANZA) { Write-Host ('     SQL: istanza ' + $vecchie.NUOVO_ISTANZA + ', ' + $vecchie.NUOVO_COLLATION + ', database ' + $vecchie.NUOVO_DATABASE) }
        if (Conferma '   Continuo con queste risposte? (N = rifai le domande)' 'NUOVO_RIUSA') {
            try {
                foreach ($k in $chiavi) {
                    $v = [string]$vecchie.$k
                    if (-not $v) { continue }
                    if ($segrete -contains $k) { $v = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR((ConvertTo-SecureString $v))) }
                    Metti $k $v
                }
                $confermato = $true
            } catch { Togli; Write-Host '       Non riesco a leggere le password salvate: rifaccio le domande' }
        }
    }
}

# TUTTE le domande adesso, poi lavora da solo
do {
    $ruolo = ''
    while ($ruolo -ne 'P' -and $ruolo -ne 'S') {
        $ruolo = (ChiediTesto '   Questo PC e il PRINCIPALE (P) o un SECONDARIO (S)?' '' 'NUOVO_RUOLO').ToUpper()
        if ($ruolo -ne 'P' -and $ruolo -ne 'S' -and $env:NUOVO_RUOLO) { Write-Host '   NUOVO_RUOLO deve essere P o S: mi fermo'; return }
    }
    $negozio = ''
    while (-not $negozio) {
        $negozio = ChiediTesto '   Nome del NEGOZIO (es. Tartini) - non il nome del PC' '' 'NUOVO_NEGOZIO'
        # errore gia successo: nel nome del negozio scritto il nome del PC
        if ($negozio -and -not $env:NUOVO_NEGOZIO -and ($negozio -match '-\d+$' -or $negozio -match '^(CASSA|DESKTOP|LAPTOP|WIN|PC)-' -or $negozio -ieq $attuale)) {
            if (-not (Chiedi ('       "' + $negozio + '" sembra il nome di un PC, non del negozio. E giusto lo stesso?') $false)) { $negozio = '' }
        }
    }
    $base = ($negozio -replace '[^A-Za-z0-9]', '').ToUpper()
    if ($base.Length -gt 9) { $base = $base.Substring(0, 9) }
    # nome gia scelto prima (anche se vale dopo il riavvio) o gia del negozio: INVIO lo tiene, non lo cambia di nuovo
    $sugg = 'CASSA-' + $base
    if ($ruolo -eq 'S') { $sugg += '-2' }
    if ($pend -and $pend -ine $attuale) { $sugg = $pend.ToUpper() }
    elseif ($base -and $attuale.ToUpper().Contains($base)) { $sugg = $attuale.ToUpper() }
    $nomePc = ''
    while ($nomePc -notmatch '^[A-Za-z0-9][A-Za-z0-9-]{0,14}$' -or $nomePc -match '^\d+$') {
        $nomePc = (ChiediTesto '   Nome di questo PC (max 15 lettere/numeri/trattini)' $sugg 'NUOVO_NOMEPC').ToUpper()
    }
    $utente = ''
    while ($utente -notmatch '^[A-Za-z0-9._-]{1,20}$') { $utente = ChiediTesto '   Utente per la rete del negozio (UGUALE su tutti i PC del negozio)' 'negozio' 'NUOVO_UTENTE' }
    $pwRete = ''
    while (-not $pwRete) {
        $pwRete = ChiediPassword ('   Password di ' + $utente + ' (UGUALE su tutti i PC del negozio, NON deve contenere "' + $utente + '")') 'NUOVO_PASSWORD'
        if ($pwRete.IndexOf($utente, [StringComparison]::OrdinalIgnoreCase) -ge 0 -and -not $env:NUOVO_PASSWORD) { Write-Host ('       Windows non accetta una password che contiene il nome utente (' + $utente + '): scegline un altra'); $pwRete = '' }
        elseif ($pwRete.Contains('"') -and -not $env:NUOVO_PASSWORD) { Write-Host '       Le virgolette (") nella password danno problemi: scegline un altra'; $pwRete = '' }
    }
    $principale = ''
    if ($ruolo -eq 'S') { while (-not $principale) { $principale = ChiediTesto '   Nome del PC PRINCIPALE (meglio il nome che l IP: se il principale cambia rete, il nome resta)' '' 'NUOVO_PRINCIPALE' } }
    # collegamento a Google subito: serve per prendere il modello SQL (e poi FAI TUTTO non lo chiede piu)
    if (-not (LeggiGoogle)) {
        $lg = ChiediTesto '   Link della web app Google (finisce con /exec) - INVIO = salta' '' 'NUOVO_GOOGLE'
        if ($lg -match '^https?://\S+$') { Set-Content -LiteralPath (Join-Path $env:LOGDIR 'google.txt') -Value $lg -Encoding ASCII; Log 'Collegamento con Google impostato (PC nuovo)' }
        elseif ($lg) { Write-Host '       Link non valido: lo metti dopo con FAI TUTTO' }
    }
    # principale: modello SQL (Google, oppure profilo_sql.txt accanto a questo file) e domande di SQL adesso
    $istanza = ''; $porta = '1433'; $collation = ''; $nomeDb = ''; $mod = $null
    $defIst = 'RETAIL'; $defColl = 'Latin1_General_CI_AS'; $lingua = 'it-IT'
    $sqlGia = @(Istanze).Count -gt 0
    $ipScelta = $null; $infoIp = $null
    if ($ruolo -eq 'P') {
        if (LeggiGoogle) { $r = ChiamaGoogle (@{ tipo = 'leggiprofilo'; pc = $env:COMPUTERNAME }) 60; if ($r -and $r.Trim().StartsWith('{')) { try { $mod = $r | ConvertFrom-Json } catch { } } }
        $fm = Join-Path $env:LOGDIR 'profilo_sql.txt'
        if (-not $mod -and $env:CARTELLA_BAT) { $x = Join-Path $env:CARTELLA_BAT 'profilo_sql.txt'; if (Test-Path -LiteralPath $x) { $fm = $x } }
        if (-not $mod -and (Test-Path -LiteralPath $fm)) { try { $mod = Get-Content -LiteralPath $fm -Raw | ConvertFrom-Json } catch { } }
        if ($mod) { if ($mod.Istanza) { $defIst = [string]$mod.Istanza }; if ($mod.Collation) { $defColl = [string]$mod.Collation }; if ($mod.Lingua) { $lingua = [string]$mod.Lingua }; if ([string]$mod.Porta -match '^\d+$') { $porta = [string]$mod.Porta } }
        if (-not $sqlGia) {
            if ($mod) { Write-Host ('   SQL come il negozio ' + $mod.Negozio + ' (modello del ' + $mod.Data + '): INVIO = uguale') }
            else { Write-Host '   SQL: nessun modello (opzione 6 > 4 su un negozio che funziona), propongo le impostazioni normali' }
            $x = ''
            while ($x -notmatch '^[A-Za-z][A-Za-z0-9_]{0,15}$') { $x = (ChiediTesto '   Nome dell istanza SQL' $defIst 'NUOVO_ISTANZA').ToUpper() }
            Metti 'NUOVO_ISTANZA' $x
            Metti 'NUOVO_COLLATION' (ChiediTesto '   Collation (ordinamento) di SQL: lascia quella proposta' $defColl 'NUOVO_COLLATION')
            $x = ''
            while ($x.Length -lt 8 -or $x.Contains('"')) {
                $x = ChiediPassword '   Password per l utente sa di SQL (almeno 8 caratteri, con maiuscole, numeri e simboli, senza virgolette)' 'NUOVO_SAPW'
                if ($x.Length -lt 8) { Write-Host '       Troppo corta' } elseif ($x.Contains('"')) { Write-Host '       Senza virgolette (")' }
                if (($x.Length -lt 8 -or $x.Contains('"')) -and $env:NUOVO_SAPW) { Write-Host '       NUOVO_SAPW non va bene: mi fermo'; return }
            }
            Metti 'NUOVO_SAPW' $x
        }
        $defDb = ($negozio -replace '[^A-Za-z0-9_]', '').ToUpper()
        $x = ''
        while ($x -notmatch '^[A-Za-z][A-Za-z0-9_]{0,63}$') { $x = (ChiediTesto '   Nome del database del negozio' $defDb 'NUOVO_DATABASE').ToUpper() }
        Metti 'NUOVO_DATABASE' $x
        # IP fisso: anche questo adesso
        $infoIp = InfoRete
        if ($infoIp -and -not $infoIp.Dhcp -and -not (RouterRisponde $infoIp)) {
            Write-Host ('   IP fisso ' + $infoIp.Ip + ' ma il router ' + $infoIp.Gw + ' non risponde: il PC e stato spostato in un altra rete (es. dall ufficio al negozio)?')
            if (Conferma '   Rimetto l IP automatico e poi scegli quello fisso nuovo?' 'NUOVO_IP_RESET') {
                $infoIp = RimettiAutomatico $infoIp.Idx
                if ($infoIp) { Write-Host ('       IP automatico: ' + $infoIp.Ip + ', router ' + $infoIp.Gw) } else { Write-Host '       Il router non da un IP automatico: controlla cavo/VPN' }
            }
        }
        if ($infoIp -and $infoIp.Dhcp) { $ipScelta = ScegliIp $infoIp 'NO = lascialo automatico'; Metti 'NUOVO_IPFISSO' $ipScelta }
    }
    if ($confermato -or $daTest) { break }
    Write-Host ''
    Write-Host '   ---------- CONTROLLA ----------'
    Write-Host ('   Ruolo:      ' + $(if ($ruolo -eq 'P') { 'PRINCIPALE (ha il database)' } else { 'SECONDARIO, usa il database di ' + $principale }))
    Write-Host ('   Negozio:    ' + $negozio)
    Write-Host ('   Nome PC:    ' + $nomePc + $(if ($nomePc -ine $attuale) { '   (adesso si chiama ' + $attuale + ': cambia dopo il riavvio)' } else { '' }))
    Write-Host ('   Utente:     ' + $utente + '   (password: scritta due volte, non si vede)')
    if ($ruolo -eq 'P') {
        if (-not $sqlGia) { Write-Host ('   SQL:        istanza ' + $env:NUOVO_ISTANZA + ', ' + $env:NUOVO_COLLATION + $(if ($porta -ne '1433') { ', porta ' + $porta } else { '' })) }
        Write-Host ('   Database:   ' + $env:NUOVO_DATABASE)
        if ($ipScelta) { Write-Host ('   IP fisso:   ' + $(if ($ipScelta -match '^\d') { $ipScelta } else { 'no, resta automatico' })) }
    }
    Write-Host '   -------------------------------'
    $confermato = Conferma '   E tutto giusto? (N = rifai le domande)' 'NUOVO_CONFERMA'
    if (-not $confermato) { Togli; Write-Host '' }
} while (-not $confermato)
$pwRete = [string]$pwRete

# salvo le risposte: se serve il riavvio, dopo basta dire S (password protette da Windows, solo questo utente su questo PC)
try {
    $h = [ordered]@{}
    $h['NUOVO_RUOLO'] = $ruolo; $h['NUOVO_NEGOZIO'] = $negozio; $h['NUOVO_NOMEPC'] = $nomePc; $h['NUOVO_UTENTE'] = $utente; $h['NUOVO_PRINCIPALE'] = $principale
    $h['NUOVO_PASSWORD'] = ConvertTo-SecureString $pwRete -AsPlainText -Force | ConvertFrom-SecureString
    foreach ($k in 'NUOVO_ISTANZA', 'NUOVO_COLLATION', 'NUOVO_DATABASE', 'NUOVO_IPFISSO') { $h[$k] = [string][Environment]::GetEnvironmentVariable($k) }
    if ($env:NUOVO_SAPW) { $h['NUOVO_SAPW'] = ConvertTo-SecureString $env:NUOVO_SAPW -AsPlainText -Force | ConvertFrom-SecureString }
    ($h | ConvertTo-Json -Compress) | Set-Content -LiteralPath $fRisp -Encoding ASCII
} catch { }
Set-Content -LiteralPath (Join-Path $env:LOGDIR 'negozio.txt') -Value $negozio -Encoding ASCII
Write-Host ''
Write-Host '   Ho tutte le risposte: adesso faccio tutto da solo (anche 30-60 minuti). Puoi lasciare il PC.'
$rinominato = ($pend -ine $attuale)
$serveRiavvio = $false
$risultati = New-Object System.Collections.Generic.List[string]
function Fatto($cosa, $esito) { $risultati.Add('   ' + $esito.PadRight(5) + $cosa); Write-Host ('       ' + $esito + ' - ' + $cosa) }

# 0) nome del PC per primo: SQL va installato quando il PC ha gia il nome giusto (vale dopo il riavvio)
Write-Host ''
Write-Host '   --- Nome del PC ---'
if ($attuale -ieq $nomePc -and -not $rinominato) { Fatto ('Il PC si chiama gia ' + $nomePc) 'OK' }
elseif ($attuale -ieq $nomePc) {
    # prima era stato scelto un altro nome (non ancora attivo): lo annullo, il PC resta col nome di adesso
    Set-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName' -Name ComputerName -Value $attuale
    Set-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' -Name 'NV Hostname' -Value $attuale
    $rinominato = $false
    Fatto ('Cambio nome in ' + $pend + ' annullato: il PC resta ' + $attuale) 'OK'
}
elseif ($pend -ieq $nomePc) { Fatto ('Nome ' + $nomePc + ' gia impostato: vale dopo il riavvio') '!!'; $rinominato = $true }
else {
    try { Rename-Computer -NewName $nomePc -Force -ErrorAction Stop -WarningAction SilentlyContinue; Fatto ('Nome cambiato in ' + $nomePc + ': vale dopo il riavvio') '!!'; $rinominato = $true }
    catch { Fatto ('Nome non cambiato: ' + $_.Exception.Message) 'NO' }
}

# 1) ora italiana
Write-Host ''
Write-Host '   --- 1) Ora italiana ---'
try { Set-TimeZone -Id 'W. Europe Standard Time' -ErrorAction Stop; Set-Service w32time -StartupType Automatic; Start-Service w32time; & w32tm /config /manualpeerlist:"it.pool.ntp.org time.windows.com" /syncfromflags:manual /update | Out-Null; & w32tm /resync /nowait | Out-Null; Fatto 'Fuso orario Italia e sincronizzazione ora' 'OK' } catch { Fatto ('Ora: ' + $_.Exception.Message) 'NO' }

# 2) rete del negozio: privata, i PC si vedono, condivisione file
Write-Host ''
Write-Host '   --- 2) Rete del negozio (1-3 minuti, aspetta) ---'
foreach ($c in @(Get-NetConnectionProfile)) { if ($c.NetworkCategory -ne 'DomainAuthenticated') { Set-NetConnectionProfile -InterfaceIndex $c.InterfaceIndex -NetworkCategory Private } }
foreach ($sv in 'LanmanServer', 'LanmanWorkstation', 'FDResPub', 'fdPHost', 'SSDPSRV', 'upnphost') { Set-Service -Name $sv -StartupType Automatic; Start-Service -Name $sv }
Enable-NetFirewallRule -Group '@FirewallAPI.dll,-32752'
Enable-NetFirewallRule -Group '@FirewallAPI.dll,-28502'
Get-NetFirewallRule -DisplayName 'Negozio - Ping' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName 'Negozio - Ping' -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -Action Allow -Profile Any | Out-Null
$priv = @(Get-NetConnectionProfile | Where-Object { $_.NetworkCategory -eq 'Private' }).Count
Fatto ('Rete privata (' + $priv + ' schede), PC visibili, condivisione file e ping aperti') $(if ($priv -gt 0) { 'OK' } else { 'NO' })

# 3) utente della rete del negozio, negli Amministratori
Write-Host ''
Write-Host ('   --- 3) Utente ' + $utente + ' ---')
try {
    $sec = ConvertTo-SecureString $pwRete -AsPlainText -Force
    if (Get-LocalUser -Name $utente -ErrorAction SilentlyContinue) { Set-LocalUser -Name $utente -Password $sec -PasswordNeverExpires $true -ErrorAction Stop; Enable-LocalUser -Name $utente }
    else { New-LocalUser -Name $utente -Password $sec -PasswordNeverExpires -AccountNeverExpires -Description 'Rete del negozio (manutenzione_negozi)' -ErrorAction Stop | Out-Null }
    $adm = (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-544')).Translate([System.Security.Principal.NTAccount]).Value.Split('\')[-1]
    if (-not (Get-LocalGroupMember -SID 'S-1-5-32-544' | Where-Object { $_.Name -like ('*\' + $utente) })) {
        # (Get-LocalGroupMember a volte non legge il gruppo: se l utente c era gia va bene lo stesso)
        try { Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $utente -ErrorAction Stop } catch { if ([string]$_.FullyQualifiedErrorId -notmatch 'MemberExists') { throw } }
    }
    Fatto ('Utente ' + $utente + ' nel gruppo ' + $adm + ', password che non scade') 'OK'
} catch {
    $m = $_.Exception.Message
    if ($_.Exception.GetType().Name -match 'InvalidPassword') { $m = 'Windows non accetta la password (troppo corta o semplice, o contiene il nome utente: usa almeno 8 caratteri con maiuscole, numeri e un simbolo)' }
    Fatto ('Utente ' + $utente + ': ' + $m + '. Rilancia l opzione 10 con un altra password') 'NO'
}

# 4) principale: C condiviso per l utente del negozio + porte di SQL
if ($ruolo -eq 'P') {
    Write-Host ''
    Write-Host '   --- 4) Condivisione di C per gli altri PC del negozio ---'
    try {
        $acc = $attuale + '\' + $utente
        if (-not (Get-LocalUser -Name $utente -ErrorAction SilentlyContinue)) { throw ('prima deve esistere l utente ' + $utente + ' (vedi sopra)') }
        $sh = Get-SmbShare -Name 'C' -ErrorAction SilentlyContinue
        if (-not $sh) { New-SmbShare -Name 'C' -Path 'C:\' -FullAccess $acc -ErrorAction Stop | Out-Null }
        elseif ($sh.Path -ne 'C:\') { throw ('esiste gia una condivisione C che punta a ' + $sh.Path) }
        else { Grant-SmbShareAccess -Name 'C' -AccountName $acc -AccessRight Full -Force -ErrorAction Stop | Out-Null }
        Fatto ('\\' + $nomePc + '\C condiviso per ' + $utente) 'OK'
    } catch { Fatto ('Condivisione C: ' + $_.Exception.Message) 'NO' }
    foreach ($r in @('Negozio - SQL TCP 1433', 'Negozio - SQL Browser UDP 1434')) { Get-NetFirewallRule -DisplayName $r -ErrorAction SilentlyContinue | Remove-NetFirewallRule }
    New-NetFirewallRule -DisplayName 'Negozio - SQL TCP 1433' -Direction Inbound -Protocol TCP -LocalPort 1433 -Action Allow -Profile Any | Out-Null
    New-NetFirewallRule -DisplayName 'Negozio - SQL Browser UDP 1434' -Direction Inbound -Protocol UDP -LocalPort 1434 -Action Allow -Profile Any | Out-Null
    Fatto 'Firewall: SQL porta 1433 e SQL Browser 1434 aperti' 'OK'
}

# 5) AnyDesk
Write-Host ''
Write-Host '   --- 5) AnyDesk ---'
$dl = Join-Path $env:LOGDIR 'download'
New-Item -ItemType Directory -Force -Path $dl | Out-Null
$adExe = @((Join-Path ${env:ProgramFiles(x86)} 'AnyDesk\AnyDesk.exe'), (Join-Path $env:ProgramFiles 'AnyDesk\AnyDesk.exe')) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($adExe) { Fatto 'AnyDesk gia installato' 'OK' }
elseif ($env:NUOVO_SALTA_ANYDESK) { Fatto 'AnyDesk saltato (test)' '--' }
else {
    $ad = Join-Path $dl 'AnyDesk.exe'
    if (Scarica 'https://download.anydesk.com/AnyDesk.exe' $ad 'AnyDesk') {
        $dest = Join-Path ${env:ProgramFiles(x86)} 'AnyDesk'
        $rc = Avvia $ad @('--install', ('"' + $dest + '"'), '--start-with-win', '--create-desktop-icon', '--silent')
        Start-Sleep -Seconds 10
        $adExe = Join-Path $dest 'AnyDesk.exe'
        if (Test-Path -LiteralPath $adExe) { Fatto 'AnyDesk installato, parte con Windows' 'OK' } else { Fatto ('AnyDesk non installato (codice ' + $rc + ')') 'NO' }
    } else { Fatto 'AnyDesk: download non riuscito' 'NO' }
}
$idAd = IdAnyDesk
if (-not $idAd -and $adExe) { try { $idAd = ([string](& $adExe --get-id | Out-String)).Trim() } catch { } }
if ($idAd) { Write-Host ('       ID AnyDesk: ' + $idAd) }

# 5b) altri programmi di base del negozio (solo se mancano)
Write-Host ''
Write-Host '   --- 5b) Chrome, TeamViewer, WinRAR ---'
# aspetta solo il programma di installazione, non quello che lui fa partire dopo (TeamViewer resta acceso)
function AvviaSolo($exe, $argomenti, $minuti) {
    $p = Start-Process -FilePath $exe -ArgumentList $argomenti -WorkingDirectory $dl -PassThru -WindowStyle Hidden
    if (-not $p) { return -1 }
    $null = $p.Handle
    if (-not $p.WaitForExit($minuti * 60000)) { return -2 }
    return $p.ExitCode
}
function ProgrammaBase($nome, $percorsi, $url, $file, $firma, $argomenti, [switch]$msi) {
    if (@($percorsi | Where-Object { $_ -and (Test-Path -LiteralPath $_) }).Count -gt 0) { Fatto ($nome + ' gia installato') 'OK'; return }
    if ($env:NUOVO_SALTA_PROGRAMMI) { Fatto ($nome + ' saltato (test)') '--'; return }
    if (-not $url) { Fatto ($nome + ': non trovo il link per scaricarlo (manca Internet?), installalo a mano') 'NO'; return }
    $f = Join-Path $dl $file
    if (-not (Scarica $url $f $firma)) { Fatto ($nome + ': download non riuscito, installalo a mano') 'NO'; return }
    Write-Host ('       Installo ' + $nome + '...')
    if ($msi) { $rc = AvviaSolo 'msiexec.exe' (@('/i', ('"' + $f + '"')) + $argomenti) 15 } else { $rc = AvviaSolo $f $argomenti 15 }
    Start-Sleep -Seconds 5
    if (@($percorsi | Where-Object { $_ -and (Test-Path -LiteralPath $_) }).Count -gt 0) { Fatto ($nome + ' installato') 'OK'; Log ('PC nuovo: ' + $nome + ' installato') }
    elseif ($rc -eq -2) { Fatto ($nome + ': installazione ferma da 15 minuti, controlla a mano') 'NO' }
    else { Fatto ($nome + ' non installato (codice ' + $rc + ')') 'NO' }
}
$pf86 = ${env:ProgramFiles(x86)}
ProgrammaBase 'Google Chrome' @((Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'), (Join-Path $pf86 'Google\Chrome\Application\chrome.exe')) 'https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi' 'chrome.msi' 'Google' @('/qn', '/norestart') -msi
ProgrammaBase 'TeamViewer' @((Join-Path $env:ProgramFiles 'TeamViewer\TeamViewer.exe'), (Join-Path $pf86 'TeamViewer\TeamViewer.exe')) 'https://download.teamviewer.com/download/TeamViewer_Setup_x64.exe' 'TeamViewer_Setup_x64.exe' 'TeamViewer' @('/S')
# WinRAR: il nome del file cambia a ogni versione, lo leggo dalla pagina ufficiale (italiano se c e)
$urlRar = $null
$rarExe = @((Join-Path $env:ProgramFiles 'WinRAR\WinRAR.exe'), (Join-Path $pf86 'WinRAR\WinRAR.exe'))
if (-not (@($rarExe | Where-Object { Test-Path -LiteralPath $_ }).Count) -and -not $env:NUOVO_SALTA_PROGRAMMI) {
    try {
        $pag = (Invoke-WebRequest -Uri 'https://www.rarlab.com/download.htm' -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop).Content
        foreach ($suf in 'it', '') {
            $v = @([regex]::Matches($pag, ('rar/winrar-x64-(\d{3,4})' + $suf + '\.exe')) | ForEach-Object { [int]$_.Groups[1].Value } | Sort-Object -Descending)
            if ($v.Count -gt 0) { $urlRar = 'https://www.rarlab.com/rar/winrar-x64-' + $v[0] + $suf + '.exe'; break }
        }
    } catch { }
}
if ($urlRar) { Write-Host ('       WinRAR: ' + $urlRar) }
ProgrammaBase 'WinRAR' $rarExe $urlRar 'winrar.exe' 'win\.rar' @('/S')

# 6) .NET Framework 3.5 (lo chiedono molti programmi di cassa)
Write-Host ''
Write-Host '   --- 6) .NET Framework 3.5 ---'
$nf = Get-WindowsOptionalFeature -Online -FeatureName NetFx3
if (-not $nf) { $nf = Get-WindowsFeature -Name NET-Framework-Core }
if ($nf -and ([string]$nf.State -eq 'Enabled' -or $nf.Installed)) { Fatto '.NET 3.5 gia attivo' 'OK' }
elseif ($env:NUOVO_SALTA_NET35) { Fatto '.NET 3.5 saltato (test)' '--' }
else {
    Write-Host '       Lo attivo (scarica da Windows Update, qualche minuto)...'
    try { Enable-WindowsOptionalFeature -Online -FeatureName NetFx3 -All -NoRestart -ErrorAction Stop | Out-Null; Fatto '.NET 3.5 attivato' 'OK' }
    catch { Fatto ('.NET 3.5 non attivato: ' + $_.Exception.Message + ' (riprova dopo, serve Internet)') 'NO' }
}

# 7) SQL Server sul principale (modello e risposte gia presi all inizio)
if ($ruolo -eq 'P') {
    Write-Host ''
    Write-Host '   --- 7) SQL Server 2025 Express ---'
    if ($mod) { Write-Host ('       Modello: negozio ' + $mod.Negozio + ' (PC ' + $mod.PC + ', ' + $mod.Data + '): istanza ' + $mod.Istanza + ', ' + $mod.Collation + ', porta ' + $mod.Porta) }
    else { Write-Host '       Nessun modello (opzione 6 > 4 su un negozio che funziona): uso le impostazioni normali' }
    $gia = @(Istanze)
    if ($gia.Count -gt 0) {
        $istanza = $gia[0].Nome
        Fatto ('SQL Server gia installato: ' + $istanza + ' (' + $gia[0].Versione + ' ' + $gia[0].Edizione + ')') 'OK'
        # SQL installato prima di cambiare il nome del PC: SQL ricorda ancora il nome vecchio, lo sistemo
        if (-not $rinominato) {
            $cn = Connetti $gia[0] $true $false
            if ($cn) {
                try {
                    $vecchio = [string](SqlValore $cn 'SELECT @@SERVERNAME')
                    $giusto = [string](SqlValore $cn "SELECT CONVERT(nvarchar(256), SERVERPROPERTY('ServerName'))")
                    if ($vecchio -and $giusto -and $vecchio -ine $giusto) {
                        SqlEsegui $cn ("EXEC sp_dropserver N'" + $vecchio.Replace("'", "''") + "'") 60
                        SqlEsegui $cn ("EXEC sp_addserver N'" + $giusto.Replace("'", "''") + "', 'local'") 60
                        $cn.Close(); $cn = $null
                        $sv = 'MSSQL$' + $istanza; if ($istanza -eq 'MSSQLSERVER') { $sv = 'MSSQLSERVER' }
                        Restart-Service -Name $sv -Force
                        Fatto ('SQL ricordava il nome vecchio del PC (' + $vecchio + '): sistemato in ' + $giusto) 'OK'
                        Log ('PC nuovo: nome in SQL da ' + $vecchio + ' a ' + $giusto)
                    }
                } catch { Fatto ('Nome del PC dentro SQL: ' + $_.Exception.Message) 'NO' }
                if ($cn) { $cn.Close() }
            }
        }
    } elseif ($rinominato) {
        Fatto ('SQL non installato: prima RIAVVIA il PC (il nome nuovo ' + $nomePc + ' vale dopo il riavvio), poi rilancia l opzione 10') '!!'
    } else {
        $istanza = ''
        while ($istanza -notmatch '^[A-Za-z][A-Za-z0-9_]{0,15}$') { $istanza = (ChiediTesto '       Nome dell istanza SQL' $defIst 'NUOVO_ISTANZA').ToUpper() }
        $collation = ChiediTesto '       Collation (ordinamento) di SQL' $defColl 'NUOVO_COLLATION'
        $saPw = ''
        while ($saPw.Length -lt 8 -or $saPw.Contains('"')) {
            $saPw = ChiediPassword '       Password per l utente sa di SQL (almeno 8 caratteri, con maiuscole, numeri e simboli, senza virgolette)' 'NUOVO_SAPW'
            if ($saPw.Length -lt 8) { Write-Host '       Troppo corta' } elseif ($saPw.Contains('"')) { Write-Host '       Senza virgolette (")' }
            if (($saPw.Length -lt 8 -or $saPw.Contains('"')) -and $env:NUOVO_SAPW) { Write-Host '       NUOVO_SAPW non va bene: mi fermo'; return }
        }
        $libero = LiberoC
        # dischi NVMe su Windows 11 con settori oltre 4 KB: SQL si installa ma non parte (errore -2061893606). Correzione ufficiale Microsoft + riavvio
        $settore = SettoreDisco
        $kSet = 'HKLM:\SYSTEM\CurrentControlSet\Services\stornvme\Parameters\Device'
        if ($libero -lt 8) { Fatto ('SQL non installato: servono 8 GB liberi su C, ce ne sono ' + $libero) 'NO' }
        elseif ($settore -gt 4096 -and -not ([string]((Get-ItemProperty -LiteralPath $kSet -Name ForcedPhysicalSectorSizeInBytes -ErrorAction SilentlyContinue).ForcedPhysicalSectorSizeInBytes) -match '4095')) {
            try {
                if (-not (Test-Path -LiteralPath $kSet)) { New-Item -Path $kSet -Force -ErrorAction Stop | Out-Null }
                New-ItemProperty -LiteralPath $kSet -Name ForcedPhysicalSectorSizeInBytes -PropertyType MultiString -Value @('* 4095') -Force -ErrorAction Stop | Out-Null
                Log ('PC nuovo: disco con settori da ' + $settore + ' byte, messa la correzione Microsoft per SQL (ForcedPhysicalSectorSizeInBytes)')
                Fatto ('SQL non installato ancora: il disco ha settori da ' + $settore + ' byte (SQL non partirebbe). Messa la correzione Microsoft: RIAVVIA il PC e rilancia l opzione 10') '!!'
                $serveRiavvio = $true
            } catch { Fatto ('SQL non installato: il disco ha settori da ' + $settore + ' byte e non riesco a mettere la correzione: ' + $_.Exception.Message) 'NO' }
        }
        else {
            $ssei = Join-Path $dl 'SQL2025-SSEI-Expr.exe'
            # SQL in una lingua diversa da quella di Windows non si installa (errore 0x84C4000E): in quel caso SQL in inglese, poi lingua predefinita come il modello
            $linguaMedia = $lingua
            $uiOs = @((Get-UICulture).Name, [Globalization.CultureInfo]::InstalledUICulture.Name) | Select-Object -Unique
            if ($lingua -ne 'en-US' -and $uiOs -notcontains $lingua) { $linguaMedia = 'en-US'; Write-Host ('       Windows e in ' + ($uiOs -join '/') + ': SQL in ' + $lingua + ' qui non si installa. Installo SQL in inglese e poi metto la lingua ' + $lingua + ' come predefinita') }
            $setup = $null
            if ($env:NUOVO_SETUP_SQL) { $setup = $env:NUOVO_SETUP_SQL }
            elseif (Scarica 'https://download.microsoft.com/download/7ab8f535-7eb8-4b16-82eb-eca0fa2d38f3/SQL2025-SSEI-Expr.exe' $ssei) {
                $media = Join-Path $dl ('sql2025_' + $linguaMedia)
                New-Item -ItemType Directory -Force -Path $media | Out-Null
                Write-Host ('       Scarico SQL Server 2025 Express (' + $linguaMedia + ', circa 300 MB)...')
                $rc = Avvia $ssei @('/ACTION=Download', ('/MEDIAPATH=' + $media), '/MEDIATYPE=Core', ('/LANGUAGE=' + $linguaMedia), '/QUIET')
                $pkg = Get-ChildItem -LiteralPath $media -Recurse -File | Where-Object { $_.Name -like 'SQLEXPR*.exe' } | Select-Object -First 1
                if ($pkg) {
                    $estr = Join-Path $media 'estratto'
                    Write-Host '       Estraggo i file di installazione...'
                    $null = Avvia $pkg.FullName @('/q', ('/x:' + $estr))
                    if (Test-Path -LiteralPath (Join-Path $estr 'setup.exe')) { $setup = Join-Path $estr 'setup.exe' }
                }
            }
            if (-not $setup) { Fatto 'SQL: download o estrazione non riusciti (manca Internet?)' 'NO' }
            else {
                Write-Host ('       Installo SQL Server 2025 Express, istanza ' + $istanza + ' (10-20 minuti, NON spegnere)...')
                $arg = @('/Q', '/ACTION=Install', '/FEATURES=SQLENGINE', ('/INSTANCENAME=' + $istanza), ('/SQLSYSADMINACCOUNTS="' + (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-544')).Translate([System.Security.Principal.NTAccount]).Value + '"'),
                    '/SECURITYMODE=SQL', ('/SAPWD="' + $saPw + '"'), ('/SQLCOLLATION=' + $collation), '/TCPENABLED=1', '/NPENABLED=0',
                    '/SQLSVCSTARTUPTYPE=Automatic', '/BROWSERSVCSTARTUPTYPE=Automatic', '/IACCEPTSQLSERVERLICENSETERMS', '/UPDATEENABLED=False')
                $rc = Avvia $setup $arg (Split-Path $setup)
                $saPw = $null
                $ok = @(Istanze | Where-Object { $_.Nome -eq $istanza }).Count -gt 0
                if ($ok -and ($rc -eq 0 -or $rc -eq 3010)) { Fatto ('SQL Server 2025 Express installato: ' + $nomePc + '\' + $istanza + ', ' + $collation + ', utente sa attivo') 'OK'; Log ('PC nuovo: SQL ' + $istanza + ' installato') }
                else { Fatto ('SQL: installazione NON riuscita (codice ' + $rc + '). Dettagli: C:\Program Files\Microsoft SQL Server\170\Setup Bootstrap\Log\Summary.txt') 'NO' }
                if ($ok -and ($rc -eq 0 -or $rc -eq 3010) -and $linguaMedia -ne $lingua) {
                    $cnL = $null
                    try {
                        $nl = (New-Object Globalization.CultureInfo $lingua).Parent.EnglishName
                        $cnL = Connetti (@(Istanze | Where-Object { $_.Nome -eq $istanza })[0]) $false $false
                        $lid = SqlValore $cnL ("SELECT langid FROM sys.syslanguages WHERE alias = N'" + $nl.Replace("'", "''") + "'")
                        $lnome = SqlValore $cnL ("SELECT name FROM sys.syslanguages WHERE alias = N'" + $nl.Replace("'", "''") + "'")
                        if ($null -eq $lid -or [string]$lid -eq '') { throw ('lingua ' + $nl + ' non trovata in SQL') }
                        SqlEsegui $cnL ("EXEC sp_configure 'default language', " + [int]$lid + "; RECONFIGURE; ALTER LOGIN [sa] WITH DEFAULT_LANGUAGE = [" + $lnome + "]") 60
                        Fatto ('Lingua predefinita di SQL: ' + $lnome + ' (come il modello, date e messaggi uguali agli altri negozi)') 'OK'
                    } catch { Fatto ('Lingua predefinita di SQL non messa: ' + $_.Exception.Message + ' (in SSMS: Proprieta del server > Avanzate > Lingua predefinita)') 'NO' }
                    if ($cnL) { $cnL.Close() }
                }
            }
        }
    }
    # porta fissa per gli altri PC + SQL Browser
    $i = @(Istanze | Where-Object { -not $istanza -or $_.Nome -eq $istanza }) | Select-Object -First 1
    if ($i) {
        $istanza = $i.Nome
        $kt = $i.Chiave + '\MSSQLServer\SuperSocketNetLib\Tcp'
        $cambiato = $false
        if ((Get-ItemProperty -LiteralPath $kt).Enabled -ne 1) { Set-ItemProperty -LiteralPath $kt -Name Enabled -Value 1; $cambiato = $true }
        $ka = $kt + '\IPAll'
        $ia = Get-ItemProperty -LiteralPath $ka
        if ([string]$ia.TcpPort -ne $porta -or [string]$ia.TcpDynamicPorts) { Set-ItemProperty -LiteralPath $ka -Name TcpPort -Value $porta; Set-ItemProperty -LiteralPath $ka -Name TcpDynamicPorts -Value ''; $cambiato = $true }
        $svc = 'MSSQL$' + $istanza
        if ($istanza -eq 'MSSQLSERVER') { $svc = 'MSSQLSERVER' }
        if ($cambiato) { Write-Host '       Riavvio SQL per la porta fissa...'; Restart-Service -Name $svc -Force }
        Set-Service SQLBrowser -StartupType Automatic; Start-Service SQLBrowser
        Start-Sleep -Seconds 3
        Fatto ('SQL ascolta sulla porta ' + $porta + ' (fissa), SQL Browser attivo') $(if (RispondePorta '127.0.0.1' $porta) { 'OK' } else { 'NO' })
        # firewall acceso: apro la porta vera (anche se non e 1433) e il programma di SQL, cosi le casse entrano senza spegnere il firewall
        $fwOk = $true
        try {
            if ($porta -ne '1433') { Get-NetFirewallRule -DisplayName ('Negozio - SQL TCP ' + $porta) -ErrorAction SilentlyContinue | Remove-NetFirewallRule; New-NetFirewallRule -DisplayName ('Negozio - SQL TCP ' + $porta) -Direction Inbound -Protocol TCP -LocalPort $porta -Action Allow -Profile Any -ErrorAction Stop | Out-Null }
            foreach ($x in @(@('SQL Server', $i.Exe), @('SQL Browser', (PercorsoServizio 'SQLBrowser')))) {
                if ($x[1] -and (Test-Path -LiteralPath $x[1])) { Get-NetFirewallRule -DisplayName ('Negozio - ' + $x[0]) -ErrorAction SilentlyContinue | Remove-NetFirewallRule; New-NetFirewallRule -DisplayName ('Negozio - ' + $x[0]) -Direction Inbound -Program $x[1] -Action Allow -Profile Any -ErrorAction Stop | Out-Null }
            }
        } catch { $fwOk = $false }
        Fatto ('Firewall: SQL aperto per le altre casse (porta ' + $porta + ' e programma SQL), il firewall puo restare acceso') $(if ($fwOk) { 'OK' } else { 'NO' })
        # database del negozio (come "Nuovo database" in SSMS: impostazioni normali, nome del negozio)
        $defDb = ($negozio -replace '[^A-Za-z0-9_]', '').ToUpper()
        $nomeDb = ''
        while ($nomeDb -notmatch '^[A-Za-z][A-Za-z0-9_]{0,63}$') { $nomeDb = (ChiediTesto '       Nome del database del negozio' $defDb 'NUOVO_DATABASE').ToUpper() }
        $cn = Connetti $i $true $false
        if (-not $cn) { Fatto ('Database ' + $nomeDb + ': non riesco a collegarmi a SQL, crealo da SSMS') 'NO' }
        else {
            try {
                if ([int](SqlValore $cn ("SELECT COUNT(*) FROM sys.databases WHERE name = N'" + $nomeDb + "'")) -gt 0) { Fatto ('Database ' + $nomeDb + ' gia presente: non toccato') 'OK' }
                else { SqlEsegui $cn ('CREATE DATABASE [' + $nomeDb + ']') 300; Fatto ('Database ' + $nomeDb + ' creato') 'OK'; Log ('PC nuovo: database ' + $nomeDb + ' creato') }
            } catch { Fatto ('Database ' + $nomeDb + ': ' + $_.Exception.Message) 'NO' }
            $cn.Close()
        }
    }
    # SSMS
    if (@(ElencoSSMS | Where-Object { E22 $_ }).Count -gt 0) { Fatto 'SSMS 22 gia installato' 'OK' }
    elseif ($env:NUOVO_SALTA_SSMS) { Fatto 'SSMS saltato (test)' '--' }
    else {
        $bs = Join-Path $dl 'vs_SSMS.exe'
        if (Scarica 'https://aka.ms/ssms/22/release/vs_SSMS.exe' $bs) {
            Write-Host '       Installo SSMS 22 (10-20 minuti)...'
            $rc = Avvia $bs @('--quiet', '--wait', '--norestart')
            if ($rc -eq 0 -or $rc -eq 3010) { Fatto 'SSMS 22 installato' 'OK' } else { Fatto ('SSMS non installato (codice ' + $rc + ')') 'NO' }
        } else { Fatto 'SSMS: download non riuscito' 'NO' }
    }
}

# 8) principale: IP fisso (gli altri PC, la stampante e la cassa lo trovano sempre allo stesso indirizzo). Risposta gia data all inizio
$ipFisso = ''
if ($ruolo -eq 'P') {
    Write-Host ''
    Write-Host '   --- IP fisso ---'
    $info = InfoRete
    if (-not $info) { Fatto 'IP fisso: nessuna scheda di rete collegata al router' 'NO' }
    elseif (-not $info.Dhcp) { $ipFisso = $info.Ip; Fatto ('IP gia fisso: ' + $info.Ip + ' (router ' + $info.Gw + ')') $(if (RouterRisponde $info) { 'OK' } else { 'NO' }) }
    else {
        if (-not $ipScelta) { $ipScelta = ScegliIp $info 'NO = lascialo automatico' }
        if ($ipScelta -eq 'NO') { Fatto ('IP lasciato automatico (' + $info.Ip + ')') '--' }
        elseif ($ipScelta -eq 'ERR') { Fatto 'IP fisso non messo: indirizzo non valido' 'NO' }
        else {
            $r = MettiIpFisso $info $ipScelta
            if ($r.Ok) { $ipFisso = $ipScelta; Fatto $r.Testo 'OK' } else { Fatto $r.Testo 'NO' }
        }
    }
}

# 9) secondario: credenziali per il principale e prove di collegamento
if ($ruolo -eq 'S') {
    Write-Host ''
    Write-Host ('   --- 8) Collegamento con il PC principale ' + $principale + ' ---')
    & cmdkey.exe /delete:$principale | Out-Null
    & cmdkey.exe /add:$principale /user:($principale + '\' + $utente) /pass:$pwRete | Out-Null
    Fatto ('Utente e password del principale ricordati da Windows') 'OK'
    $vede = Test-Connection -ComputerName $principale -Count 2 -Quiet
    Fatto ('Il principale ' + $principale + ' risponde in rete') $(if ($vede) { 'OK' } else { 'NO' })
    # utente e password provati davvero sul principale (come farebbe Esplora risorse)
    $unc = '\\' + $principale + '\C'
    $giusti = $false; $perche2 = ''
    if ($vede) {
        & net.exe use $unc /delete /y 2>&1 | Out-Null
        $o = @(& net.exe use $unc ('/user:' + $principale + '\' + $utente) $pwRete 2>&1 | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -and $_ -notmatch 'RemoteException' })
        if ($LASTEXITCODE -eq 0) { $giusti = $true; & net.exe use $unc /delete /y 2>&1 | Out-Null } else { $perche2 = ' (' + ($o -join ' ') + ')' }
    }
    Fatto ('Il principale accetta utente ' + $utente + ' e password' + $perche2) $(if ($giusti) { 'OK' } else { 'NO' })
    $share = $false; $perche = ''
    try { $null = @(Get-ChildItem -LiteralPath ('\\' + $principale + '\C\') -Force -ErrorAction Stop | Select-Object -First 1); $share = $true } catch { $perche = ' (' + $_.Exception.Message.Trim() + ')' }
    Fatto ('Apre \\' + $principale + '\C' + $perche) $(if ($share) { 'OK' } else { 'NO' })
    $ipP = ''; try { $ipP = [string](@([System.Net.Dns]::GetHostAddresses($principale) | Where-Object { $_.AddressFamily -eq 'InterNetwork' })[0]) } catch { }
    SalvaPrincipale $principale $ipP 1433
    $sqlOk = RispondePorta $principale 1433
    Fatto ('SQL del principale raggiungibile (porta 1433)') $(if ($sqlOk) { 'OK' } else { 'NO' })
    if (-not $vede) { Write-Host '       -> Il principale non risponde: e acceso? stesso cavo/rete? nome giusto? (prova con l IP)' }
    elseif (-not $giusti) { Write-Host '       -> Lo vedo ma non accetta utente/password: sul principale lancia l opzione 10 con lo STESSO utente e password' }
    elseif (-not $share) { Write-Host '       -> Utente e password giusti ma C non si apre da solo: riavvia questo PC e riprova (o apri \\principale\C una volta da Esplora risorse)' }
    if ($vede -and -not $sqlOk) { Write-Host '       -> SQL non risponde: sul principale SQL e acceso? opzione 10 fatta (apre la porta 1433)?' }
}

Remove-Item -LiteralPath $dl -Recurse -Force

# 10) riepilogo (anche sul desktop, senza password)
$ip = @(Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { $_.IPAddress }) -join ', '
$righe = @(('PC NUOVO - ' + $negozio + ' - ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')), '',
    ('Ruolo:        ' + $(if ($ruolo -eq 'P') { 'PRINCIPALE (database)' } else { 'SECONDARIO, usa il database di ' + $principale })),
    ('Nome PC:      ' + $nomePc + $(if ($rinominato) { '  (dopo il riavvio)' } else { '' })),
    ('IP:           ' + $ip + $(if ($ipFisso) { '   (fisso: ' + $ipFisso + ')' } else { '' })), ('AnyDesk:      ' + $idAd), ('Utente rete:  ' + $utente + ' (Amministratori) - password: quella scelta, non salvata qui'))
$serveRiavvio = $serveRiavvio -or $rinominato
$sqlQui = ($ruolo -ne 'P') -or (@(Istanze).Count -gt 0)
if (-not $sqlQui) { $righe += 'SQL Server:   non ancora installato' }
elseif ($ruolo -eq 'P') { $righe += @(('Database:     ' + $nomeDb), ('SQL Server:   ' + $nomePc + '\' + $istanza + '   porta ' + $porta + '   (per TeamSystem: ' + $nomePc + ',' + $porta + ')'), ('Collation:    ' + $(if ($collation) { $collation } else { 'vedi SSMS' })), 'Utente SQL:   sa (password: quella scelta, non salvata qui)', ('Cartella:     \\' + $nomePc + '\C')) }
$passi = @()
$rispS = $(if ($serveRiavvio) { ' e rispondi S' } else { '' })
if ($serveRiavvio) { $passi += 'RIAVVIA il PC' }
if (-not $sqlQui) { $passi += ('rilancia l opzione 10' + $rispS + ': SQL non e ancora installato') }
elseif ($ruolo -eq 'P' -and $rinominato) { $passi += 'rilancia l opzione 10 e rispondi S: mette il nome nuovo del PC anche dentro SQL' }
elseif (@($risultati | Where-Object { $_ -match '^\s+NO' }).Count) { $passi += ('sistema le righe con NO e rilancia l opzione 10' + $rispS) }
$passi += @('installa TS Retail, stampante Epson, Paypod', 'poi FAI TUTTO (opzione 1) come in tutti i negozi')
$righe += @('', 'Esito:') + @($risultati) + @('', 'Adesso:')
for ($k = 0; $k -lt $passi.Count; $k++) { $righe += ('  ' + ($k + 1) + ') ' + $passi[$k]) }
# Il "come prima" del ripristino (9 > 4) per il firewall e quello del PC appena preparato, non quello di Windows
# appena installato: cosi un ripristino non chiude mai le porte che servono agli altri PC del negozio
if (-not (Get-ScheduledTask -TaskName 'Controllo giornaliero')) {
    $fw = Join-Path $env:LOGDIR 'backup_originale\firewall.wfw'
    if (Test-Path -LiteralPath (Split-Path $fw)) { Remove-Item -LiteralPath $fw -Force; & netsh.exe advfirewall export $fw | Out-Null }
}
$fr = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) ('PC nuovo - ' + $nomePc + '.txt')
$righe | Set-Content -LiteralPath $fr -Encoding UTF8
$pwRete = $null
Write-Host ''
Write-Host '=================================================='
$righe | ForEach-Object { Write-Host ('   ' + $_) }
Write-Host '=================================================='
Write-Host ('   Questo riepilogo e anche sul desktop: ' + $fr)
Log ('PC nuovo (' + $(if ($ruolo -eq 'P') { 'principale' } else { 'secondario di ' + $principale }) + ') negozio ' + $negozio + ', nome ' + $nomePc + ': ' + (@($risultati | Where-Object { $_ -match '^\s+NO' }).Count) + ' passaggi NO')
# risposte salvate solo se serve il riavvio (dopo basta dire S); se no le cancello
if ($serveRiavvio) {
    Write-Host ''
    Write-Host '   Le risposte sono salvate: se dopo il riavvio rilanci l opzione 10 rispondi S, senza riscrivere niente.'
    if (-not $AUTO -and -not $daTest) {
        if (Chiedi '   Riavvio il PC adesso?' $true) {
            Log 'PC nuovo: riavvio chiesto alla fine dell opzione 10'
            & shutdown.exe /r /t 15 /c 'Riavvio per il PC nuovo: poi rilancia l opzione 10' | Out-Null
            Write-Host '   Il PC si riavvia tra 15 secondi.'
        }
    }
} else { Remove-Item -LiteralPath $fRisp -Force }
#FINE_NUOVOPC

#INIZIO_AVVIOGESTIONE
$importanti = 'TeamSystem|TSRetail|TS Retail|Epson|AnyDesk|SecurityHealth|Defender|Paypod|CPI|Realtek|igfx|Intel|SQL'
while ($true) {
    $l = @(VociAvvio)
    if ($l.Count -eq 0) { Write-Host '   Nessun programma parte con Windows'; break }
    Write-Host ''
    Write-Host ('   Trovati ' + $l.Count + ' programmi che partono con Windows (utente: ' + $env:USERNAME + '):')
    $i = 1
    foreach ($x in $l) {
        $st = 'Disattivato'
        if ($x.Attivo) { $st = 'Attivo     ' }
        $nota = ''
        if (($x.Nome + ' ' + $x.Comando) -match $importanti) { $nota = '   (!) meglio lasciarlo attivo' }
        Write-Host ('   ' + ([string]$i).PadLeft(2) + ') [' + $st + '] ' + $x.Nome + $nota)
        $cmd = $x.Comando
        if ($cmd.Length -gt 75) { $cmd = $cmd.Substring(0, 72) + '...' }
        Write-Host ('          ' + $cmd)
        $i++
    }
    Write-Host ''
    if ($AUTO) { break }
    # Butta via eventuali INVIO premuti prima (se no la domanda passerebbe da sola)
    try { $Host.UI.RawUI.FlushInputBuffer() } catch { }
    Write-Host '   Scrivi i numeri da cambiare (Attivo <-> Disattivato), es: 2,5'
    $r = Read-Host '   oppure premi solo INVIO per finire'
    if (-not $r) { break }
    foreach ($t in ($r -split '[,; ]+')) {
        if ($t -notmatch '^\d+$' -or [int]$t -lt 1 -or [int]$t -gt $l.Count) { if ($t) { Write-Host ('   Numero non valido: ' + $t) }; continue }
        $x = $l[[int]$t - 1]
        ImpostaAvvio $x (-not $x.Attivo)
        $esito = 'ATTIVATO'
        if ($x.Attivo) { $esito = 'DISATTIVATO' }
        Write-Host ('   -> ' + $x.Nome + ': ' + $esito)
        Log ('Avvio automatico ' + $esito + ': ' + $x.Nome)
    }
}
Write-Host '   Le modifiche valgono dal prossimo avvio di Windows.'
#FINE_AVVIOGESTIONE

#INIZIO_PULIZIA
# $giorni > 0: solo file piu vecchi di $giorni giorni. I file temporanei recenti li usa chi e aperto adesso
# (la cassa resta aperta anche di notte, quando FAI TUTTO parte da solo dopo un aggiornamento)
function Svuota($cartella, [int]$giorni = 0) {
    if (-not $cartella -or -not (Test-Path -LiteralPath $cartella)) { return }
    if ($giorni -le 0) { Get-ChildItem -LiteralPath $cartella -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; return }
    $lim = (Get-Date).AddDays(-$giorni)
    Get-ChildItem -LiteralPath $cartella -Recurse -Force -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $lim } | Remove-Item -Force -ErrorAction SilentlyContinue
    Get-ChildItem -LiteralPath $cartella -Recurse -Force -Directory -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending |
        Where-Object { $_.LastWriteTime -lt $lim -and -not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue | Select-Object -First 1) } |
        Remove-Item -Force -ErrorAction SilentlyContinue
}
$prima = LiberoC
Write-Host '       File temporanei di Windows e di tutti gli utenti (piu vecchi di 2 giorni)...'
Svuota (Join-Path $env:SystemRoot 'Temp') 2
foreach ($u in Get-ChildItem -LiteralPath (Join-Path $env:SystemDrive 'Users') -Directory -Force) {
    Svuota (Join-Path $u.FullName 'AppData\Local\Temp') 2
    Remove-Item -Path (Join-Path $u.FullName 'AppData\Local\Microsoft\Windows\Explorer\thumbcache_*.db') -Force
}
Write-Host '       Cache di Windows Update...'
if (AggiornamentiOccupati) {
    Write-Host '       Windows sta aggiornando o aspetta un riavvio: la cache la lascio stare'
} else {
    Stop-Service -Name wuauserv, bits -Force
    Svuota (Join-Path $env:SystemRoot 'SoftwareDistribution\Download')
    Start-Service -Name bits, wuauserv
}
Delete-DeliveryOptimizationCache -Force
Write-Host '       Rapporti errori e file di crash...'
foreach ($w in 'ReportArchive', 'ReportQueue', 'Temp') { Svuota (Join-Path $env:ProgramData ('Microsoft\Windows\WER\' + $w)) }
Remove-Item -LiteralPath (Join-Path $env:SystemRoot 'MEMORY.DMP') -Force
Svuota (Join-Path $env:SystemRoot 'Minidump')
Svuota (Join-Path $env:SystemRoot 'LiveKernelReports')
Write-Host '       Log vecchi di Windows (piu di 7 giorni)...'
Get-ChildItem -LiteralPath (Join-Path $env:SystemRoot 'Logs\CBS') -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item -Force
Write-Host '       Cestino di tutti i dischi...'
Clear-RecycleBin -Force
foreach ($d in Get-PSDrive -PSProvider FileSystem) {
    if ($d.Free -ne $null -and $d.Root -match '^[A-Z]:\\$') { Remove-Item -LiteralPath (Join-Path $d.Root '$Recycle.Bin') -Recurse -Force }
}
& ipconfig /flushdns | Out-Null
$wo = Join-Path $env:SystemDrive 'Windows.old'
if (Test-Path -LiteralPath $wo) {
    $gb = [math]::Round(((Get-ChildItem -LiteralPath $wo -Recurse -Force -File | Measure-Object Length -Sum).Sum) / 1GB, 1)
    Write-Host ('       Trovata la cartella Windows.old (' + $gb + ' GB): si elimina da Impostazioni > Sistema > Archiviazione > File temporanei')
}
$dopo = LiberoC
Write-Host ('       Spazio liberato: ' + [math]::Round($dopo - $prima, 2) + ' GB   (libero ora su C: ' + $dopo + ' GB)')
$nome = if ($PULIZIA_AUTO) { 'Pulizia automatica' } else { 'Pulizia disco' }
Log ($nome + ': liberati ' + [math]::Round($dopo - $prima, 2) + ' GB')
#FINE_PULIZIA

#INIZIO_SQLCU
$MU = '7971f918-a847-4430-9279-4a52d1efe18d'
$lista = @(Istanze)
if ($lista.Count -eq 0) { Write-Host '       Nessun SQL Server su questo PC'; return }
foreach ($i in $lista) { Write-Host ('       ' + $i.Nome + ' versione attuale: ' + $i.Patch) }
AvvisaCasseCollegate

# Microsoft Update acceso solo per questa ricerca, poi torna com era
$giaAttivo = $false
$riavvio = $false
try {
    $sm = New-Object -ComObject Microsoft.Update.ServiceManager
    $sm.ClientApplicationID = 'Manutenzione negozi'
    $giaAttivo = [bool](@($sm.Services) | Where-Object { $_.ServiceID -eq $MU })
    if (-not $giaAttivo) { [void]$sm.AddService2($MU, 7, '') }
    $ses = New-Object -ComObject Microsoft.Update.Session
    $ses.ClientApplicationID = 'Manutenzione negozi'
    $se = $ses.CreateUpdateSearcher()
    $se.ServerSelection = 3
    $se.ServiceID = $MU
    Write-Host '       Cerco aggiornamenti per SQL Server (qualche minuto)...'
    $res = $se.Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
    # Windows installa UN solo aggiornamento SQL per volta: scelgo il CU piu recente
    # (contiene gia tutte le correzioni di sicurezza), altrimenti l aggiornamento di sicurezza
    $trovati = @()
    foreach ($u in $res.Updates) {
        if ($u.Title -match 'SQL Server' -and $u.Title -notmatch 'Management Studio') {
            Write-Host ('       Trovato: ' + $u.Title + '  (' + [math]::Round($u.MaxDownloadSize / 1MB) + ' MB)')
            $num = 0
            if ($u.Title -match '\bCU\)?\s*(\d+)') { $num = 1000 + 10 * [int]$Matches[1] }
            if ($u.Title -match 'Security') { $num += 5 }
            $trovati += [pscustomobject]@{ U = $u; Peso = $num }
        }
    }
    $coll = New-Object -ComObject Microsoft.Update.UpdateColl
    if ($trovati.Count -gt 0) {
        $scelto = ($trovati | Sort-Object Peso -Descending | Select-Object -First 1).U
        [void]$coll.Add($scelto)
        if ($trovati.Count -gt 1) { Write-Host ('       Installo solo il piu completo: ' + $scelto.Title + ' (gli altri sono gia inclusi)') }
    }
    if ($coll.Count -eq 0) {
        Write-Host '       SQL Server e gia aggiornato: nessun aggiornamento da installare'
    } elseif (Chiedi '       Installo questi aggiornamenti? Prima faccio il backup dei database.' $true) {
        $tuttiOk = $true
        Write-Host '       Backup di sicurezza dei database...'
        foreach ($i in $lista) {
            $cn = Connetti $i $true $false
            if ($cn) { if (-not (BackupDatabase $cn 'prima_aggiornamento')) { $tuttiOk = $false }; $cn.Close() } else { $tuttiOk = $false }
        }
        if (-not $tuttiOk -and -not (Chiedi '       Backup NON riuscito. Continuare SENZA backup? (sconsigliato)' $false)) {
            Write-Host '       Aggiornamento annullato'
        } else {
            for ($n = 0; $n -lt $coll.Count; $n++) { if (-not $coll.Item($n).EulaAccepted) { $coll.Item($n).AcceptEula() } }
            Write-Host '       Scarico gli aggiornamenti...'
            $d = $ses.CreateUpdateDownloader(); $d.Updates = $coll; [void]$d.Download()
            Write-Host '       Installo (SQL si ferma e riparte da solo, 5-20 minuti, NON spegnere)...'
            $ins = $ses.CreateUpdateInstaller(); $ins.Updates = $coll
            $ir = $ins.Install()
            for ($n = 0; $n -lt $coll.Count; $n++) {
                $rcode = $ir.GetUpdateResult($n).ResultCode
                $esito = 'stato ' + $rcode
                if ($rcode -eq 2) { $esito = 'OK' } elseif ($rcode -eq 3) { $esito = 'OK con avvisi' } elseif ($rcode -eq 4) { $esito = 'NON riuscito' } elseif ($rcode -eq 5) { $esito = 'annullato' }
                Write-Host ('       ' + $esito + ': ' + $coll.Item($n).Title)
                Log ('Aggiornamento SQL ' + $esito + ': ' + $coll.Item($n).Title)
            }
            if ($ir.RebootRequired) { $riavvio = $true }
        }
    } else { Write-Host '       Non installati' }
} catch { Write-Host ('       ERRORE: ' + $_.Exception.Message) }
finally {
    if (-not $giaAttivo) { try { (New-Object -ComObject Microsoft.Update.ServiceManager).RemoveService($MU) } catch { } }
}
foreach ($i in @(Istanze)) { Write-Host ('       ' + $i.Nome + ' versione ora: ' + $i.Patch) }
if ($giaAttivo) { Write-Host '       Microsoft Update era gia acceso su questo PC (come prima): Windows Update puo aggiornare SQL anche da solo.' } else { Write-Host '       Gli aggiornamenti automatici di SQL restano SPENTI (come prima).' }
if ($riavvio) { Write-Host '   FATTO - serve un RIAVVIO per completare' } else { Write-Host '   FATTO' }
#FINE_SQLCU

#INIZIO_PULIZIAJOB
# Pulizia automatica settimanale (creata da manutenzione_negozi.bat): disco + componenti Windows ogni 30 giorni
$env:LOG = Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')
$PULIZIA_AUTO = $true
Log 'Pulizia automatica notturna: inizio'
#FINE_PULIZIAJOB

#INIZIO_DISMJOB
$f = Join-Path $PSScriptRoot 'ultima_pulizia_componenti.txt'
if ((Test-Path -LiteralPath $f) -and ((Get-Item -LiteralPath $f).LastWriteTime -gt (Get-Date).AddDays(-30))) {
    Log 'Pulizia automatica: componenti Windows gia puliti negli ultimi 30 giorni'
} elseif (AggiornamentiOccupati) {
    Log 'Pulizia automatica: componenti Windows rimandati alla settimana dopo (aggiornamenti in corso o riavvio in attesa)'
} else {
    & Dism.exe /Online /Cleanup-Image /StartComponentCleanup /Quiet /NoRestart | Out-Null
    $c = $LASTEXITCODE
    if ($c -eq 0 -or $c -eq 3010) { Set-Content -LiteralPath $f -Value (Get-Date -Format 'dd/MM/yyyy HH:mm'); Log 'Pulizia automatica: componenti Windows OK' }
    else { Log ('Pulizia automatica: componenti Windows errore ' + $c + ' (non grave, riprova la settimana dopo)') }
}
#FINE_DISMJOB
#INIZIO_RIPARAJOB
# Una volta a settimana: controlla e ripara i file di Windows (DISM + SFC)
$f = Join-Path $PSScriptRoot 'ultima_riparazione.txt'
$fc = Join-Path $PSScriptRoot 'ultima_pulizia_componenti.txt'
if ((Test-Path -LiteralPath $f) -and ((Get-Item -LiteralPath $f).LastWriteTime -gt (Get-Date).AddDays(-6))) {
    Log 'Riparazione Windows: gia fatta questa settimana'
} elseif ((Test-Path -LiteralPath $fc) -and ((Get-Item -LiteralPath $fc).LastWriteTime -gt (Get-Date).AddHours(-6))) {
    Log 'Riparazione Windows: rimandata alla settimana dopo (stanotte c era gia la pulizia dei componenti)'
} elseif (AggiornamentiOccupati) {
    Log 'Riparazione Windows: rimandata alla settimana dopo (aggiornamenti in corso o riavvio in attesa)'
} else {
    Log 'Riparazione Windows: inizio (DISM + SFC)'
    $inizio = Get-Date
    & Dism.exe /Online /Cleanup-Image /RestoreHealth /Quiet /NoRestart | Out-Null
    $d = $LASTEXITCODE
    & sfc.exe /scannow | Out-Null
    $e = EsitoRiparazione $inizio $d
    if (-not $e.Ok) { Avviso 'File di Windows danneggiati' $e.Testo }
}
#FINE_RIPARAJOB
#INIZIO_AVVIOJOB
# Attivita "Avvio PC" (creata da manutenzione_negozi.bat): all accensione e alle 10:30
# manda il segnale di accensione a Google e controlla che i dispositivi in rete rispondano
$env:LOG = Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')
# file dell ufficio da sostituire all accensione: sono andati al loro posto?
try { ControllaFileInAttesa } catch { }
$lista = @(LeggiDispositivi)
# cassa secondaria: senza il PC principale (database) TS Retail non parte
$pp = Principale
if ($pp) { $lista += [pscustomobject]@{ Nome = 'PC principale ' + $pp.Nome; Ip = $pp.Ip; Porta = $pp.Porta; Sql = $true } }
$segnale = -not (LeggiGoogle)
$attesa = 20
if ($env:AVVIO_ATTESA) { $attesa = [int]$env:AVVIO_ATTESA }
$fine = (Get-Date).AddMinutes($attesa)
$mancano = $lista
while ($true) {
    if (-not $segnale) {
        $p = DatiPC
        $p['tipo'] = 'accensione'
        $r = ChiamaGoogle $p 30
        if ($r -and $r.Trim().StartsWith('OK')) { $segnale = $true }
    }
    $mancano = @($mancano | Where-Object { -not $(if ($_.Sql) { RispondePorta $_.Ip $_.Porta } else { DispositivoRisponde $_ }) })
    if (($segnale -and $mancano.Count -eq 0) -or (Get-Date) -ge $fine) { break }
    Start-Sleep 60
}
if (-not $segnale) { Log ('Segnale di accensione NON arrivato a Google: ' + $script:ErroreGoogle) }
if ($lista.Count -gt 0) {
    $righe = foreach ($d in $lista) { $d.Nome + ' (' + $d.Ip + '): ' + $(if ($mancano -contains $d) { 'NON RISPONDE' } else { 'OK' }) }
    Set-Content -LiteralPath (Join-Path $PSScriptRoot 'ultimo_controllo_dispositivi.txt') -Value (@(Get-Date -Format 'dd/MM/yyyy HH:mm') + @($righe))
    if ($mancano.Count -eq 0) { Log ('Dispositivi in rete: rispondono tutti (' + $lista.Count + ')') }
    foreach ($d in $mancano) {
        Log ('Dispositivi in rete: ' + $d.Nome + ' (' + $d.Ip + ') NON RISPONDE')
        if ($d.Sql) {
            Avviso ('Non risponde: ' + $d.Nome) ('Questa cassa non raggiunge il database sul PC principale ' + $d.Nome + ' (' + $d.Ip + ' porta ' + $d.Porta + ', controllato per ' + $attesa + ' minuti): TS Retail qui non puo lavorare. ' + $(if (RispondePing $d.Ip) { 'Il PC principale e acceso: guarda se SQL e partito e se il firewall e a posto (su quel PC: opzione 2).' } else { 'Il PC principale non risponde: e spento o fuori rete?' })) 0.9
            continue
        }
        Avviso ('Non risponde: ' + $d.Nome) ($d.Nome + ' (' + $d.Ip + ') non risponde in rete (controllato per ' + $attesa + ' minuti). Controlla che sia acceso e che il cavo di rete sia attaccato, anche allo switch o al router. Se invece funziona, forse ha cambiato indirizzo IP: aggiornalo con l opzione 3 (dispositivi).') 0.9
    }
}
#FINE_AVVIOJOB
#INIZIO_FILEJOB
# Attivita "File dall ufficio" (creata da manutenzione_negozi.bat): ogni notte alle 01:30
# scarica i file messi nella cartella Drive "File per i negozi" e li mette sul desktop (cartella "File ufficio")
# Attivita "File dall ufficio subito" (stesso file, con la parola subito): ogni 15 minuti, cartella SUBITO, max 50 MB
$env:LOG = Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')
if ($args -contains 'subito') {
    # dall 01:00 alle 04:30 lavora gia quella della notte
    $h = (Get-Date).TimeOfDay
    if ($h -ge (New-TimeSpan -Hours 1) -and $h -lt (New-TimeSpan -Hours 4 -Minutes 30) -and -not $env:FILE_SUBITO) { return }
    if (-not $env:FILE_SUBITO) { Start-Sleep -Seconds (Get-Random -Minimum 0 -Maximum 120) }
    ScaricaFileUfficio -subito
    return
}
# i 22 PC non partono tutti nello stesso minuto
if (-not $env:FILE_SUBITO) { Start-Sleep -Seconds (Get-Random -Minimum 0 -Maximum 1200) }
ScaricaFileUfficio
#FINE_FILEJOB
#INIZIO_AVVIOATTIVITA
Write-Host ('       Mattino: ' + (AttivitaAvvio))
#FINE_AVVIOATTIVITA
#INIZIO_DISPOSITIVI
# Opzione 3 (dispositivi): elenco dei dispositivi da controllare ogni mattina
$f = Join-Path $env:LOGDIR 'dispositivi.txt'
function Mostra {
    $lista = @(LeggiDispositivi)
    Write-Host ''
    Write-Host '   Dispositivi controllati ogni mattina:'
    if ($lista.Count -eq 0) { Write-Host '     (nessuno)' }
    $n = 0
    foreach ($d in $lista) {
        $n++
        $p = ''
        if ($d.Porta) { $p = ' porta ' + $d.Porta }
        Write-Host ('     ' + $n + ') ' + $d.Nome + ' - ' + $d.Ip + $p + ' - ' + $(if (DispositivoRisponde $d) { 'risponde' } else { 'NON RISPONDE' }))
    }
    $lista
}
function Cerca {
    Write-Host ''
    Write-Host '   Cerco i dispositivi nella rete del negozio (10 secondi)...'
    $v = @(VicinidiRete)
    if ($v.Count -eq 0) { Write-Host '     nessun dispositivo trovato'; return }
    $ts = @{}; foreach ($x in @(ApparecchiCassa)) { $ts[$x.Ip] = $x.Porta }
    foreach ($x in $v) { Write-Host ('     ' + $x.Ip.PadRight(16) + $x.Mac.PadRight(19) + $x.Nota + $(if ($ts[$x.Ip]) { '   <-- TS Retail parla con lui (porta ' + $ts[$x.Ip] + ')' } else { '' })) }
    Write-Host '     (EPSON = stampante Epson; gli altri si riconoscono dall IP scritto nelle impostazioni o sul dispositivo)'
}
$manuale = ($env:AUTO -ne '1')
if ($manuale) {
    Write-Host ''
    Write-Host '--- POS, stampante fiscale e Paypod di QUESTA cassa ---'
    Write-Host '   Servono per il controllo di ogni mattina e per sapere da dove viene il problema quando la cassa si blocca.'
    Write-Host '   Serve solo l indirizzo IP di ognuno (e scritto nelle impostazioni di TS Retail).'
    # quelli che so gia trovare da solo (impostazioni di TS Retail e di EpsonFpMate, con chi parla TS Retail): basta dire S
    Write-Host '   Un momento, guardo quali conosco gia...'
    foreach ($x in @(ApparecchiCassa | Where-Object { $_.Tipo } | Sort-Object { @('POS carte', 'Stampante fiscale').IndexOf($_.Tipo) -lt 0 }, Tipo)) {
        $c = ComeRisponde $x.Ip
        Write-Host ''
        Write-Host ('   ' + $x.Tipo + ': ' + $(if ($x.Da) { $x.Da + ' ' + $x.Ip } else { 'TS Retail parla con ' + $x.Ip }) + $(if ($x.Porta) { ' porta ' + $x.Porta } else { '' }) + $(if ($c) { ' (in rete c e)' } else { '. ATTENZIONE: adesso in rete non risponde' }))
        if (([string](Read-Host '   Lo metto in elenco? (S/N)')).Trim().ToUpper() -ne 'S') { continue }
        $nome = $x.Tipo; $k = 2; while (@(LeggiDispositivi | Where-Object { $_.Nome -eq $nome }).Count) { $nome = $x.Tipo + ' ' + $k; $k++ }
        Add-Content -LiteralPath $f -Value ($nome + '|' + $x.Ip + '|' + $(if ($c) { '' } else { $x.Porta }))
        Log ('Dispositivi in rete: aggiunto ' + $nome + ' (' + $x.Ip + '), trovato da solo')
    }
}
if (-not $manuale) { [void](Mostra); Cerca }
while ($manuale) {
    $lista = @(Mostra)
    Write-Host ''
    Write-Host '   C = cerca in rete   A = aggiungi   T = togli   INVIO = fine'
    $s = ([string](Read-Host '   Scelta')).Trim().ToUpper()
    if ($s -eq '') { break }
    if ($s -eq 'C') { Cerca }
    elseif ($s -eq 'A') {
        $n = ([string](Read-Host '     Che cosa e?  1 = POS (bancomat)   2 = Stampante fiscale   3 = Cassa automatica Paypod   4 = altro')).Trim()
        $nome = @{ '1' = 'POS carte'; '2' = 'Stampante fiscale'; '3' = 'Cassa automatica Paypod' }[$n]
        if (-not $nome) { $nome = $(if ($n -match '^\d*$') { ([string](Read-Host '     Nome')).Trim() } else { $n }) -replace '\|', '-' }
        # lo stesso nome due volte non aiuta: aggiungo un numero
        if (@($lista | Where-Object { $_.Nome -eq $nome }).Count) { $k = 2; while (@($lista | Where-Object { $_.Nome -eq ($nome + ' ' + $k) }).Count) { $k++ }; $nome += ' ' + $k }
        $prop = @(ApparecchiCassa)
        if ($prop.Count) {
            Write-Host '     TS Retail parla con questi apparecchi, non ancora in elenco:'
            for ($k = 0; $k -lt $prop.Count; $k++) { Write-Host ('       ' + ($k + 1) + ') ' + $prop[$k].Ip + '  porta ' + $prop[$k].Porta + $(if ($prop[$k].Tipo) { '  (sembra: ' + $prop[$k].Tipo + ')' } else { '' })) }
        }
        $ip = ([string](Read-Host ('     Indirizzo IP (es. 192.168.1.50)' + $(if ($prop.Count) { ' oppure il numero qui sopra' } else { '' })))).Trim()
        if ($ip -match '^\d{1,2}$' -and [int]$ip -ge 1 -and [int]$ip -le $prop.Count) { $ip = $prop[[int]$ip - 1].Ip }
        $x = $null
        if (-not $nome -or $ip -notmatch '^\d+\.\d+\.\d+\.\d+$' -or -not [System.Net.IPAddress]::TryParse($ip, [ref]$x)) { Write-Host '     Nome o IP non valido, non aggiunto'; continue }
        $gia = @($lista | Where-Object { $_.Ip -eq $ip }) | Select-Object -First 1
        if ($gia) { Write-Host ('     ' + $ip + ' e gia in elenco: ' + $gia.Nome); continue }
        $porta = ''
        $c = ComeRisponde $ip
        if ($c -eq 'ping') { Write-Host '     Risponde al ping: OK' }
        elseif ($c) { Write-Host '     In rete c e (al ping non risponde: e normale, molti POS sono impostati cosi): OK' }
        else {
            Write-Host '     Non risponde al ping, provo le porte piu comuni...'
            foreach ($pt in @(@($prop | Where-Object { $_.Ip -eq $ip -and $_.Porta } | ForEach-Object { [int]$_.Porta }) + @(80, 443, 9100, 8080, 8000, 10000, 4000, 5000) | Select-Object -Unique)) { if (RispondePorta $ip $pt) { $porta = [string]$pt; break } }
            if ($porta) { Write-Host ('     Risponde sulla porta ' + $porta + ': OK, uso questa') }
            elseif (([string](Read-Host '     Non risponde. E acceso e collegato? Lo aggiungo lo stesso? (S/N)')).Trim().ToUpper() -ne 'S') { continue }
        }
        Add-Content -LiteralPath $f -Value ($nome + '|' + $ip + '|' + $porta)
        Log ('Dispositivi in rete: aggiunto ' + $nome + ' (' + $ip + ')')
    }
    elseif ($s -eq 'T') {
        $k = 0
        if ([int]::TryParse(([string](Read-Host '     Numero da togliere')).Trim(), [ref]$k) -and $k -ge 1 -and $k -le $lista.Count) {
            $tolto = $lista[$k - 1]
            $resto = @($lista | Where-Object { $_ -ne $tolto } | ForEach-Object { $_.Nome + '|' + $_.Ip + '|' + $_.Porta })
            if ($resto.Count -gt 0) { Set-Content -LiteralPath $f -Value $resto } else { Remove-Item -LiteralPath $f -Force }
            Log ('Dispositivi in rete: tolto ' + $tolto.Nome + ' (' + $tolto.Ip + ')')
        }
    }
}
Write-Host ''
$x = PosTsRetail; $y = @(LeggiDispositivi | Where-Object { (TipoDispositivo $_.Nome) -eq 'POS' })
if ($x -and $y.Count -and @($y | ForEach-Object { $_.Ip }) -notcontains $x.Ip) { Write-Host ('   ATTENZIONE: in elenco il POS e ' + (@($y | ForEach-Object { $_.Ip }) -join ', ') + ', ma nelle impostazioni di TS Retail e ' + $x.Ip + ': uno dei due e sbagliato.') }
if (Get-NetFirewallRule -DisplayName 'Negozio - *') { $null = RegolaDispositivi }
Write-Host ('   ' + (AttivitaAvvio))
#FINE_DISPOSITIVI
#INIZIO_GOOGLE
# Opzione 3 (Google): collegamento con lo script Google del riepilogo (web app)
$f = Join-Path $env:LOGDIR 'google.txt'
$att = LeggiGoogle
Write-Host ''
Write-Host ('   Collegamento attuale: ' + $(if ($att) { $att } else { 'nessuno' }))
$nuovo = [string]$env:GOOGLE_URL
if (-not $nuovo -and $env:AUTO -ne '1') {
    Write-Host '   Incolla il link della web app di Google (finisce con /exec).'
    $nuovo = [string](Read-Host '   Link (INVIO = salta / lascia com e, NO = togli il collegamento)')
}
$nuovo = $nuovo.Trim()
if ($nuovo.ToUpper() -eq 'NO') {
    Remove-Item -LiteralPath $f -Force
    Log 'Collegamento con Google tolto'
    Write-Host '   Collegamento tolto.'
} elseif ($nuovo) {
    if ($nuovo -notmatch '^https?://\S+$') { Write-Host '   Link non valido, non salvato.' }
    else {
        Set-Content -LiteralPath $f -Value $nuovo -Encoding ASCII
        Log ('Collegamento con Google impostato: ' + $nuovo)
    }
}
if (LeggiGoogle) {
    $p = DatiPC
    $p['tipo'] = 'prova'
    $r = ChiamaGoogle $p 60
    if ($r -and $r.Trim().StartsWith('OK')) { Write-Host ('   Prova: Google risponde (' + $r.Trim() + ')') }
    else { Write-Host ('   Prova: Google NON risponde - ' + $script:ErroreGoogle + ' ' + [string]$r) }
}
Write-Host ('   ' + (AttivitaAvvio))
#FINE_GOOGLE
#INIZIO_CONTATORI
$r = RiparaContatori
Write-Host ('       ' + $(if ($r.Ok) { 'OK - ' } else { 'ATTENZIONE - ' }) + $r.Testo)
#FINE_CONTATORI
#INIZIO_VERIFICA
$r = Verifica
Write-Host ''
foreach ($x in $r) { Write-Host ('   [' + $x.Esito.PadRight(2) + '] ' + $x.Voce.PadRight(30) + ' ' + $x.Dettaglio) }
$no = @($r | Where-Object { $_.Esito -eq 'NO' })
$nn = @($r | Where-Object { $_.Esito -eq '--' })
Write-Host ''
if ($no.Count -eq 0) { Write-Host ('   RISULTATO: tutto a posto (' + @($r | Where-Object { $_.Esito -eq 'OK' }).Count + ' OK, ' + $nn.Count + ' da fare o non ancora eseguiti)') }
else { Write-Host ('   RISULTATO: ' + $no.Count + ' cose da sistemare (le righe con NO)') }
Log ('Verifica: ' + $(if ($no.Count -eq 0) { 'tutto a posto' } else { [string]$no.Count + ' da sistemare - ' + ((@($no | ForEach-Object { $_.Voce + ': ' + $_.Dettaglio })) -join ' | ') }))
#FINE_VERIFICA
#INIZIO_RIPARA
# Opzione 5: legge il risultato di DISM + SFC appena eseguiti
$da = [datetime]::ParseExact($env:RIPARA_INIZIO, 'yyyy-MM-dd HH:mm:ss', $null)
$e = EsitoRiparazione $da ([int]$env:RIPARA_DISM)
Write-Host ''
if ($e.Ok) { Write-Host ('       RISULTATO: ' + $e.Testo) } else { Write-Host ('       ATTENZIONE: ' + $e.Testo) }
#FINE_RIPARA
#INIZIO_SETTIMANA
# Riassunto della settimana nel log: aggiornamenti di Windows e antivirus
try {
    $cerca = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
    $tot = $cerca.GetTotalHistoryCount()
    $storia = @()
    if ($tot -gt 0) { $storia = @($cerca.QueryHistory(0, [math]::Min($tot, 200)) | Where-Object { $_.Operation -eq 1 -and $_.Date.ToLocalTime() -gt (Get-Date).AddDays(-7) -and $_.Title -notmatch 'KB2267602' }) }
    if ($storia.Count -eq 0) { Log 'Settimana: nessun aggiornamento di Windows installato' }
    foreach ($u in $storia) {
        $e = switch ($u.ResultCode) { 2 { 'OK' } 3 { 'OK con avvisi' } 4 { 'ERRORE' } 5 { 'annullato' } default { 'non finito' } }
        Log ('Settimana: aggiornamento Windows del ' + $u.Date.ToLocalTime().ToString('dd/MM HH:mm') + ' ' + $e + ' - ' + $u.Title)
    }
} catch { Log 'Settimana: storico aggiornamenti di Windows non leggibile' }
try {
    $st = Get-MpComputerStatus
    if ($st) {
        $min = @(Get-MpThreatDetection | Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddDays(-7) })
        $q = if ($st.QuickScanEndTime) { $st.QuickScanEndTime.ToString('dd/MM HH:mm') } else { 'mai' }
        Log ('Settimana: antivirus attivo=' + $st.RealTimeProtectionEnabled + ', ultimo controllo veloce ' + $q + ', minacce trovate ' + $min.Count)
    }
} catch { }
Log 'Pulizia automatica notturna: fine'
#FINE_SETTIMANA

#INIZIO_SCHERMO
# Copia nel log il testo della finestra (da sopra fino al cursore)
try {
    $ui = $Host.UI.RawUI
    $fine = $ui.CursorPosition.Y
    $w = $ui.BufferSize.Width
    if ($fine -ge 1 -and $w -ge 1) {
        $celle = $ui.GetBufferContents((New-Object System.Management.Automation.Host.Rectangle 0, 0, ($w - 1), $fine))
        $righe = New-Object System.Collections.Generic.List[string]
        $sb = New-Object System.Text.StringBuilder
        for ($y = 0; $y -le $fine; $y++) {
            [void]$sb.Clear()
            for ($x = 0; $x -lt $w; $x++) { $cella = $celle.GetValue($y, $x); [void]$sb.Append($cella.Character) }
            $righe.Add($sb.ToString().TrimEnd())
        }
        $testa = '---------- Tutto quello che c' + [char]39 + 'era sullo schermo (' + (Get-Date -Format 'dd/MM/yyyy HH:mm') + ') ----------'
        Add-Content -LiteralPath $env:LOG -Value (@($testa) + @($righe) + @('---------- fine schermo ----------', ''))
    }
} catch { }
#FINE_SCHERMO

#INIZIO_STATOSQL
$t = Get-ScheduledTask -TaskName 'Manutenzione SQL'
if (-not $t -and @(Istanze).Count -eq 0) { '   Qui non serve: su questo PC non c e SQL, il database e sul PC principale' }
else {
    if ($t) { '   Prossima: ' + ('{0:dd/MM/yyyy HH:mm}' -f ($t | Get-ScheduledTaskInfo).NextRunTime) } else { '   NON IMPOSTATA (opzione 1, FAI TUTTO)' }
    $u = UltimaSQL
    if (-not $u) { '   Ultima: non ancora eseguita' } else {
        '   Ultima: ' + $u.Data + '  ->  ' + $u.Esito
        foreach ($r in $u.Righe) { '     ' + $r }
    }
    '   SQL in dettaglio:'
    foreach ($x in @(DettagliSql)) { '     ' + $x }
}
'   PC in dettaglio:'
foreach ($x in @(DettagliPC)) { '     ' + $x }
$cr = @(CrashCassa 7)
'   Ultimi 7 giorni: spegnimenti improvvisi ' + (SpegnimentiImprovvisi 7) + ', chiusure per errore di TS Retail ' + $cr.Count
foreach ($e in @($cr | Select-Object -First 3)) { '     ' + $e.TimeCreated.ToString('dd/MM HH:mm') + ' evento ' + $e.Id }
$rw = UltimaRiparazione
if ($rw) { '   File di Windows (DISM + SFC): ' + $rw.Data + ' - ' + $rw.Testo } else { '   File di Windows (DISM + SFC): non ancora controllati (opzione 5, o da sola ogni settimana)' }
$sc = ScartoOra
if ($null -ne $sc) { '   Ora del PC: scarto ' + [math]::Round($sc, 1) + ' secondi (servizio ' + (Get-Service W32Time).Status + ')' } else { '   Ora del PC: scarto non misurato (servizio ' + (Get-Service W32Time).Status + ')' }
$ld = @(LeggiDispositivi)
if ($ld.Count -eq 0) { '   Dispositivi in rete: non configurati (opzione 3 (dispositivi))' }
foreach ($d in $ld) { '   Dispositivo: ' + $d.Nome + ' (' + $d.Ip + ') ' + $(if (DispositivoRisponde $d) { 'risponde' } else { 'NON RISPONDE' }) }
$idAd = IdAnyDesk
'   AnyDesk ID: ' + $(if ($idAd) { $idAd } else { 'non trovato' })
'   Collegamento con Google: ' + $(if (LeggiGoogle) { 'collegato' } else { 'non collegato (opzione 3 (Google))' })
$ad = @(Get-Service -Name 'AnyDesk*')
if ($ad.Count -eq 0) { '   AnyDesk: servizio non trovato' } else { foreach ($s in $ad) { '   AnyDesk: ' + $s.Name + ' ' + $s.Status + ' (avvio ' + $s.StartType + ')' } }
#FINE_STATOSQL

#INIZIO_EMAILSETUP
# Imposta l'email di questo PC: account Gmail, indirizzo avvisi, nome del negozio, password per le app
function ImpostaEmail {
    $d = CartellaManutenzione
    $j = Join-Path $d 'email.json'
    $vecchio = $null
    if (Test-Path -LiteralPath $j) { $vecchio = Get-Content -LiteralPath $j -Raw | ConvertFrom-Json }
    $cfg = LeggiEmail
    if ($env:EMAIL_SOLO_SE_MANCA -eq '1' -and $cfg) {
        Write-Host ('       Gia impostata: negozio ' + $cfg.Negozio + ', avvisi a ' + $cfg.Avvisi + '   (per cambiare: opzione 3 (email))')
        return
    }
    $account = [string]$env:EMAIL_ACCOUNT
    if (-not $account -and $vecchio) { $account = [string]$vecchio.Account }
    while ($account -notmatch '^[^@\s]+@(gmail|googlemail)\.com$') { $account = ([string](Read-Host '   Indirizzo Gmail che manda le email (es. negozi.report@gmail.com)')).Trim() }
    $avvisi = [string]$env:EMAIL_AVVISI
    if (-not $avvisi -and $vecchio) { $avvisi = [string]$vecchio.Avvisi }
    while ($avvisi -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') { $avvisi = ([string](Read-Host '   Indirizzo dove mandare gli avvisi')).Trim() }
    $neg = ''
    if ($vecchio) { $neg = [string]$vecchio.Negozio }
    # se e un PC nuovo, il nome scritto nell opzione 10
    $fn = Join-Path $d 'negozio.txt'
    if (-not $neg -and (Test-Path -LiteralPath $fn)) { $neg = ([string](Get-Content -LiteralPath $fn -TotalCount 1)).Trim() }
    if ($neg) {
        $r = ([string](Read-Host ('   Nome del negozio: ' + $neg + '   (INVIO = giusto, oppure scrivi quello nuovo)'))).Trim()
        if ($r) { $neg = $r }
    }
    while (-not $neg) { $neg = ([string](Read-Host '   Nome del negozio (es. Imbonati)')).Trim() }
    $haPw = [bool]($cfg -and $cfg.Account -eq $account)
    $pw = ''
    while ($true) {
        try { $Host.UI.RawUI.FlushInputBuffer() } catch { }
        if ($haPw) { $s = Read-Host '   Password per le app di Gmail (INVIO = tieni quella salvata)' -AsSecureString }
        else { $s = Read-Host '   Password per le app di Gmail (16 lettere, non si vede mentre scrivi)' -AsSecureString }
        $pw = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)) -replace '\s', ''
        if (-not $pw -and $haPw) { break }
        if ($pw.Length -eq 16) { break }
        Write-Host '   La password per le app ha 16 lettere (gli spazi non contano). Riprova.'
    }
    SalvaEmail $account $avvisi $neg $pw
    Log ('Email impostata: negozio ' + $neg + ', account ' + $account + ', avvisi a ' + $avvisi)
    $cfg = LeggiEmail
    if (-not $cfg) { Write-Host '   ERRORE - impostazioni email non salvate'; Log 'ERRORE salvataggio impostazioni email'; return }
    Write-Host '   Mando una email di prova...'
    $a = "`r`n"
    $corpo = 'Email di prova dal PC ' + $env:COMPUTERNAME + ' del negozio ' + $neg + '.' + $a + $a + 'Se la ricevi, gli avvisi e il report settimanale di questo negozio funzionano.'
    if (InviaEmail $cfg $avvisi ('[PROVA] ' + $neg + ' - ' + $env:COMPUTERNAME + ' - le email funzionano') $corpo $null 1) {
        Write-Host ('   OK - email di prova mandata a ' + $avvisi + '  (se non la vedi, guarda nello spam)')
        Log 'Email di prova inviata'
    } else {
        Write-Host '   ERRORE - email di prova NON mandata:'
        Write-Host ('   ' + $script:ErroreEmail)
        if ($script:ErroreEmail -match 'non accetta la password') { Write-Host '   -> rifai con l opzione 3 (email) e scrivi di nuovo la password per le app (16 lettere).' }
        elseif ($script:ErroreEmail -match 'non raggiunge|non riesce a parlare') { Write-Host '   -> controlla internet del negozio, o chiedi di aprire la porta 587 verso smtp.gmail.com nel router/VPN.' }
        Log ('Email di prova NON inviata: ' + $script:ErroreEmail)
    }
}
ImpostaEmail
#FINE_EMAILSETUP

#INIZIO_STATOEMAIL
$cfg = LeggiEmail
if ($cfg) { '   Impostata: negozio ' + $cfg.Negozio + ', account ' + $cfg.Account + ', avvisi a ' + $cfg.Avvisi } else { '   NON impostata (opzione 3 (email))' }
$t = Get-ScheduledTask -TaskName 'Controllo giornaliero'
if ($t) { '   Controllo giornaliero: prossimo ' + ('{0:dd/MM/yyyy HH:mm}' -f ($t | Get-ScheduledTaskInfo).NextRunTime) } else { '   Controllo giornaliero: NON impostato (opzione 3 (email))' }
#FINE_STATOEMAIL

#INIZIO_SPEGNIJOB
# Spegnimento notturno (creato da manutenzione_negozi.bat): non spegne mai a meta di un aggiornamento, di una riparazione o della manutenzione
$env:LOG = Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')
function LavoriInCorso {
    @(Get-CimInstance Win32_Process | Where-Object {
        $_.ProcessId -ne $PID -and (
            $_.Name -match '^(dism|dismhost|sfc|wusa|tiworker|scenarioengine)\.exe$' -or
            [string]$_.ExecutablePath -match '\\Setup Bootstrap\\' -or
            [string]$_.CommandLine -match 'manutenzione_negozi[^\\"]*\.bat"?\s+\d' -or
            [string]$_.CommandLine -match '(pulizia_settimanale|manutenzione_sql|ripristino_sql|controllo_giornaliero)\.ps1')
    } | ForEach-Object { $_.Name } | Sort-Object -Unique)
}
$inizio = Get-Date
$max = 120
if ($env:SPEGNI_MAX_MINUTI) { $max = [int]$env:SPEGNI_MAX_MINUTI }
$aspettato = $false
while ($true) {
    $l = @(LavoriInCorso)
    if ($l.Count -eq 0) { break }
    if (((Get-Date) - $inizio).TotalMinutes -ge $max) { Log ('Spegnimento notturno SALTATO: dopo ' + $max + ' minuti sta ancora lavorando ' + ($l -join ', ') + ' (non spengo a meta)'); exit 0 }
    if (-not $aspettato) { Log ('Spegnimento notturno: aspetto, sta lavorando ' + ($l -join ', ')); $aspettato = $true }
    Start-Sleep -Seconds 60
}
if ($aspettato) { Log ('Spegnimento automatico notturno dopo ' + [int]((Get-Date) - $inizio).TotalMinutes + ' minuti di attesa') } else { Log 'Spegnimento automatico notturno' }
if ($env:SPEGNI_PROVA) { Log 'Spegnimento simulato (prova)'; exit 0 }
& shutdown.exe /s /f /t 0
#FINE_SPEGNIJOB
#INIZIO_CONTROLLOJOB
# Controllo giornaliero (creato da manutenzione_negozi.bat): se trova un problema manda un avviso per email
$env:LOG = Join-Path $PSScriptRoot ('log_' + $env:COMPUTERNAME + '.txt')
$cont = RiparaContatori
$pr = @(ControllaAccessoRemoto) + @(ControllaOra) + @(Controlli)
# regole del firewall che bloccano la cassa (qualcuno ha toccato "Annulla"): le tolgo e lo dico
$tolte = @(TogliRegoleCheBloccano)
if ($tolte.Count) { $pr += [pscustomobject]@{ Chiave = 'Il firewall bloccava la cassa'; Testo = ('Qualcuno ha toccato "Annulla" nella domanda del firewall di Windows: bloccava ' + (@($tolte | ForEach-Object { Split-Path $_.Programma -Leaf } | Select-Object -Unique) -join ', ') + '. L ho gia sistemato, non serve fare niente.') } }
if (-not $cont.Ok) { $pr += [pscustomobject]@{ Chiave = 'Contatori prestazioni'; Testo = ('I contatori delle prestazioni di Windows ' + $cont.Testo + '.') } }
if ($pr.Count -eq 0) { Log 'Controllo giornaliero: tutto OK' }
foreach ($x in $pr) {
    Log ('Controllo giornaliero: ' + $x.Chiave + ' - ' + $x.Testo)
    Avviso $x.Chiave $x.Testo
}
RiepilogoProblemi
# cassa secondaria: il registratore ha riconosciuto il PC principale dopo FAI TUTTO, adesso il controllo del mattino serve
if ((Principale) -and -not (Get-ScheduledTask -TaskName 'Avvio PC') -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'avvio.ps1'))) { Log ('Controllo del mattino: ' + (AttivitaAvvio)) }
$null = OttimizzaNet
ControllaAggiornamento
#FINE_CONTROLLOJOB

#INIZIO_REPORT
# Report della settimana: va all'account Gmail dei negozi, che manda un riepilogo unico di tutti i negozi
function MandaReport {
    $cfg = LeggiEmail
    if (-not $cfg) { Log 'Report settimanale: email non impostata (opzione 3 (email))'; return }
    $a = "`r`n"
    $pr = @(Controlli)
    $u = UltimaSQL
    $sqlTxt = 'mai eseguita'
    if ($u) { $sqlTxt = $u.Data + ' - ' + $u.Esito }
    if ($u -and -not $u.Ok) { $pr += [pscustomobject]@{ Chiave = 'Manutenzione SQL'; Testo = $u.Esito } }
    $db = @(); $sqlVer = @()
    foreach ($x in @(DatabaseSpazio)) {
        $sqlVer += ('SQL ' + $x.Istanza.Versione + ' ' + $x.Istanza.Patch)
        foreach ($d in @($x.Database)) {
            $s = $d.Nome + ' ' + [math]::Round($d.MB / 1024, 1) + ' GB'
            if ($x.Limite -gt 0) { $s += ' (' + $d.Perc + '%)' }
            $db += $s
        }
    }
    $dischi = @(Get-PhysicalDisk | ForEach-Object { [string]$_.MediaType + ' ' + [string]$_.HealthStatus })
    $libero = [math]::Round((Get-PSDrive C).Free / 1GB)
    $idAd = IdAnyDesk
    $ggl = 'non collegato (opzione 3 (Google))'
    if (LeggiGoogle) { $ggl = 'collegato' }
    $ud = UltimiDispositivi
    $udTxt = 'non configurati (opzione 3 (dispositivi))'
    if ($ud) {
        $udTxt = ($ud.Righe -join ', ') + ' (controllo del ' + $ud.Data + ')'
        $giu = @($ud.Righe | Where-Object { $_ -match 'NON RISPONDE' })
        if ($ud.Recente -and $giu.Count -gt 0) { $pr += [pscustomobject]@{ Chiave = 'Dispositivi in rete'; Testo = ('All ultimo controllo non rispondevano: ' + ($giu -join ', ')) } }
    }
    $sc = ScartoOra
    $oraTxt = 'non misurato (internet?)'
    if ($null -ne $sc) { $oraTxt = 'scarto ' + [math]::Round($sc, 1) + ' secondi' }
    if ($null -ne $sc -and $sc -gt 120) { $pr += [pscustomobject]@{ Chiave = 'Ora del PC sbagliata'; Testo = ('L ora del PC e sbagliata di ' + [math]::Round($sc) + ' secondi.') } }
    $rw = UltimaRiparazione
    $rwTxt = 'non ancora fatta'
    if ($rw) { $rwTxt = $rw.Data + ' - ' + $rw.Testo }
    if ($rw -and $rw.Recente -and -not $rw.Ok) { $pr += [pscustomobject]@{ Chiave = 'File di Windows danneggiati'; Testo = $rw.Testo } }
    $improvvisi = SpegnimentiImprovvisi 7
    if ($improvvisi -ge 2) { $pr += [pscustomobject]@{ Chiave = 'PC spento di colpo'; Testo = ('Negli ultimi 7 giorni il PC si e spento senza chiudere Windows ' + $improvvisi + ' volte (mancanza di corrente, presa o ciabatta staccata, PC spento dal pulsante o bloccato). E un rischio per il database della cassa: controlla presa e ciabatta e valuta un gruppo di continuita (UPS).') } }
    $crash = @(CrashCassa 7)
    $crashTxt = 'nessuna'
    if ($crash.Count -gt 0) { $crashTxt = [string]$crash.Count + ' (ultima ' + $crash[0].TimeCreated.ToString('dd/MM HH:mm') + ')' }
    if ($crash.Count -ge 3) { $pr += [pscustomobject]@{ Chiave = 'TS Retail si chiude per errore'; Testo = ('Negli ultimi 7 giorni TS Retail (RunPortal) si e chiuso per errore ' + $crash.Count + ' volte. Guarda il Visualizzatore eventi (Registri di Windows > Applicazione) e, se continua, segnalalo a TeamSystem.') } }
    $pb = @(LeggiProblemi (Get-Date).AddDays(-7))
    if ($pb.Count) { $pr += [pscustomobject]@{ Chiave = 'Problemi della cassa'; Testo = ([string]$pb.Count + ' in 7 giorni, causa probabile: ' + (@($pb | Group-Object Colpa | Sort-Object Count -Descending | Select-Object -First 5 | ForEach-Object { $_.Name + ' ' + $_.Count }) -join ', ') + '. Elenco sul PC: opzione 4, poi 5; per TeamSystem: opzione 4, poi 4') } }
    $notti = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1074; StartTime = (Get-Date).AddDays(-7) } | Where-Object { [string]$_.Properties[0].Value -match 'shutdown\.exe' } | ForEach-Object { $_.TimeCreated.Date } | Sort-Object -Unique).Count
    $aggTxt = 'nessuno'
    try {
        $cerca = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
        $tot = $cerca.GetTotalHistoryCount()
        if ($tot -gt 0) {
            $h = @($cerca.QueryHistory(0, [math]::Min($tot, 200)) | Where-Object { $_.Operation -eq 1 -and $_.Date.ToLocalTime() -gt (Get-Date).AddDays(-7) -and $_.Title -notmatch 'KB2267602' })
            $err = @($h | Where-Object { $_.ResultCode -eq 4 }).Count
            if ($h.Count -gt 0) { $aggTxt = [string]($h.Count - $err) + ' installati, ' + $err + ' con errore' }
            if ($err -gt 0) { $pr += [pscustomobject]@{ Chiave = 'Aggiornamenti Windows'; Testo = ([string]$err + ' aggiornamenti non installati per errore') } }
        }
    } catch { $aggTxt = 'non leggibile' }
    $avTxt = 'non disponibile'
    $st = Get-MpComputerStatus
    if ($st) {
        $q = 'mai'
        if ($st.QuickScanEndTime) { $q = $st.QuickScanEndTime.ToString('dd/MM HH:mm') }
        $avTxt = 'tempo reale ' + $(if ($st.RealTimeProtectionEnabled) { 'attivo' } else { 'SPENTO' }) + ', ultimo controllo ' + $q
    }
    $ver = ''
    $fv = Join-Path (CartellaManutenzione) 'versione.txt'
    if (Test-Path -LiteralPath $fv) { $ver = ([string](Get-Content -LiteralPath $fv -Raw)).Trim() }
    $stato = 'OK'
    if ($pr.Count -gt 0) { $stato = 'ATTENZIONE' }
    $ipc = InfoPC
    $dati = [pscustomobject]@{
        negozio = $cfg.Negozio; pc = $env:COMPUTERNAME; stato = $stato
        hardware = $ipc.Breve; requisiti = $ipc.Requisiti
        problemi = @($pr | ForEach-Object { $_.Chiave + ': ' + $_.Testo })
        sql = $sqlTxt; versioneSql = ($sqlVer -join ', '); database = ($db -join ', ')
        disco = ($dischi -join ', '); liberoC = $libero; notti = $notti
        spegnimentiImprovvisi = $improvvisi; chiusureCassa = $crash.Count; fileWindows = $rwTxt; dispositivi = $udTxt; ora = $oraTxt; anydesk = $idAd; google = $ggl
        aggiornamenti = $aggTxt; antivirus = $avTxt; versione = $ver
    }
    $testo = @(
        ('Report settimanale - ' + $cfg.Negozio + ' (' + $env:COMPUTERNAME + ')'),
        ('Data: ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')),
        ('Stato: ' + $stato),
        '',
        'Problemi:'
    )
    if ($pr.Count -eq 0) { $testo += '  nessuno' } else { foreach ($x in $pr) { $testo += ('  - ' + $x.Chiave + ': ' + $x.Testo) } }
    $testo += @(
        '',
        ('Manutenzione SQL: ' + $sqlTxt),
        ('SQL Server: ' + ($sqlVer -join ', ')),
        ('Database: ' + ($db -join ', ')),
        ('Disco: ' + ($dischi -join ', ') + ' - libero su C: ' + $libero + ' GB'),
        ('Notti con spegnimento automatico: ' + $notti + ' su 7'),
        ('Spegnimenti improvvisi (7 giorni): ' + $improvvisi),
        ('Chiusure per errore di TS Retail (7 giorni): ' + $crashTxt),
        ('Problemi della cassa registrati (7 giorni): ' + $(if ($pb.Count) { [string]$pb.Count } else { 'nessuno' }))
    ) + @(@(RiassuntoProblemi $pb) + @(RigheAttese (Get-Date).AddDays(-7)) | ForEach-Object { '    ' + $_ }) + @(
        ('File di Windows (DISM + SFC, ogni settimana): ' + $rwTxt),
        ('Dispositivi in rete: ' + $udTxt),
        ('AnyDesk ID: ' + $(if ($idAd) { $idAd } else { 'non trovato' })),
        ('Collegamento con Google (aggiornamento automatico): ' + $ggl),
        ('Ora del PC: ' + $oraTxt),
        ('Aggiornamenti Windows (7 giorni): ' + $aggTxt),
        ('Antivirus: ' + $avTxt),
        ('Versione file manutenzione: ' + $ver),
        '',
        'PC in dettaglio:'
    )
    foreach ($x in @($ipc.Righe)) { $testo += ('  ' + $x) }
    $testo += @(
        '',
        'SQL in dettaglio (solo lettura):'
    )
    foreach ($x in @(DettagliSql)) { $testo += ('  ' + $x) }
    $testo += @(
        '',
        'In allegato le ultime righe del log.',
        '',
        ('DATI=' + ($dati | ConvertTo-Json -Compress -Depth 3))
    )
    $all = Join-Path (CartellaManutenzione) ('log_settimana_' + $env:COMPUTERNAME + '.txt')
    if ($env:LOG -and (Test-Path -LiteralPath $env:LOG)) { Get-Content -LiteralPath $env:LOG -Tail 400 | Set-Content -LiteralPath $all -Encoding UTF8 }
    $ogg = '[REPORT] ' + $cfg.Negozio + ' | ' + $env:COMPUTERNAME + ' | ' + $stato + ' | ' + (Get-Date -Format 'dd/MM/yyyy')
    if (InviaEmail $cfg $cfg.Account $ogg ($testo -join $a) $all 3) { Log ('Report settimanale inviato: ' + $stato) }
    else { Log ('Report settimanale NON inviato: ' + $script:ErroreEmail) }
    Remove-Item -LiteralPath $all -Force
}
MandaReport
#FINE_REPORT

#INIZIO_EMAILFINE
# Dopo FAI TUTTO: manda il risultato per email
$cfg = LeggiEmail
if ($cfg) {
    $a = "`r`n"
    $pr = @(Controlli)
    $testa = '[OK]'
    if ($pr.Count -gt 0) { $testa = '[ATTENZIONE]' }
    $corpo = 'Manutenzione completa (FAI TUTTO) finita sul PC ' + $env:COMPUTERNAME + ' del negozio ' + $cfg.Negozio + '.' + $a + $a
    if ($pr.Count -gt 0) { $corpo += 'Problemi trovati:' + $a + (($pr | ForEach-Object { '  - ' + $_.Chiave + ': ' + $_.Testo }) -join $a) + $a + $a }
    $f = Join-Path (CartellaManutenzione) 'ultimo_stato.txt'
    if (Test-Path -LiteralPath $f) { $corpo += (Get-Content -LiteralPath $f) -join $a }
    if (InviaEmail $cfg $cfg.Avvisi ($testa + ' ' + $cfg.Negozio + ' - ' + $env:COMPUTERNAME + ' - manutenzione completa finita') $corpo $null 1) { Write-Host ('       Email con il risultato mandata a ' + $cfg.Avvisi); Log 'Email con il risultato di FAI TUTTO inviata' }
    else { Write-Host ('       Email non mandata: ' + $script:ErroreEmail); Log ('Email risultato FAI TUTTO NON inviata: ' + $script:ErroreEmail) }
}
#FINE_EMAILFINE

#INIZIO_COPIA
# Schermo touch: il menu mostra un tastierino (TASTIERINO=1 sempre, 0 mai)
if ($env:AUTO -ne '1' -and $env:TASTIERINO -ne '0') {
    $touch = ($env:TASTIERINO -eq '1')
    if (-not $touch) { try { $u = Add-Type -Name TouchSiNo -Namespace Negozio -PassThru -MemberDefinition '[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);'; $m = $u::GetSystemMetrics(94); $touch = (($m -band 0x80) -ne 0 -and ($m -band 3) -ne 0) } catch { } }
    if ($touch) { Set-Content -LiteralPath (Join-Path $env:TEMP 'negozio_touch.flag') -Value 'si' }
}
# Tiene una copia del file in C:\Manutenzione: se questa versione e piu nuova la sostituisce
$dest = Join-Path $env:LOGDIR 'manutenzione_negozi.bat'
if ([IO.Path]::GetFullPath($env:SELF) -ieq [IO.Path]::GetFullPath($dest)) { exit 0 }
$vDest = ''
if (Test-Path -LiteralPath $dest) {
    $r = Select-String -LiteralPath $dest -Pattern '^set .VERSIONE=([^"]*)' | Select-Object -First 1
    if ($r) { $vDest = $r.Matches[0].Groups[1].Value }
}
$qui = ValoreVersione $env:VERSIONE
$la = ValoreVersione $vDest
if ($la -gt $qui) {
    Write-Host ''
    Write-Host ('   ATTENZIONE: questo file e la versione ' + $env:VERSIONE + ', ma in ' + $env:LOGDIR + ' c e la ' + $vDest + ' (piu nuova).')
    Write-Host ('   Meglio chiudere e aprire: ' + $dest)
    Log ('Aperta una versione vecchia (' + $env:VERSIONE + ') da ' + $env:SELF + ': in ' + $dest + ' c e la ' + $vDest)
    exit 2
}
if ($qui -gt $la -or -not (Test-Path -LiteralPath $dest)) {
    try {
        Copy-Item -LiteralPath $env:SELF -Destination $dest -Force -ErrorAction Stop
        Write-Host ('   Copia del programma salvata in ' + $dest + '  (versione ' + $env:VERSIONE + ')')
        Log ('Copia del programma salvata in ' + $dest + ' (versione ' + $env:VERSIONE + ')')
    } catch { Write-Host ('   Copia in ' + $dest + ' non riuscita: ' + $_.Exception.Message) }
}
exit 0
#FINE_COPIA

#INIZIO_DIAGPRIMA
# Prima diagnosi automatica: una volta sola nella vita del PC, il giorno dopo FAI TUTTO alle 10 (negozio aperto)
$segno = Join-Path $env:LOGDIR 'diagnosi_automatica.txt'
if (Test-Path -LiteralPath $segno) {
    Write-Host ('       Gia fatta o programmata: ' + ([string](Get-Content -LiteralPath $segno -Raw)).Trim())
} else {
    $quando = (Get-Date).Date.AddDays(1).AddHours(10)
    if ((Get-Date).Hour -lt 6) { $quando = (Get-Date).Date.AddHours(10) }
    try {
        $az = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $env:LOGDIR 'diagnosi.ps1') + '"')
        $tr = New-ScheduledTaskTrigger -Once -At $quando
        $pr = New-ScheduledTaskPrincipal -UserId (NomeSystem) -LogonType ServiceAccount -RunLevel Highest
        $im = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 20)
        Register-ScheduledTask -TaskName 'Diagnosi PC' -Action $az -Trigger $tr -Principal $pr -Settings $im -Force -ErrorAction Stop | Out-Null
        # se il PC si spegne o si riavvia durante la diagnosi, all accensione continua da sola
        $az2 = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $env:LOGDIR 'diagnosi.ps1') + '" riprendi')
        Register-ScheduledTask -TaskName 'Diagnosi PC riprendi' -Action $az2 -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $pr -Settings $im -Force | Out-Null
        Set-Content -LiteralPath $segno -Value ('programmata per il ' + $quando.ToString('dd/MM/yyyy') + ' alle 10:00')
        Write-Host ('       OK - programmata per il ' + $quando.ToString('dd/MM/yyyy') + ' dalle 10:00 alle 22:00: il risultato arriva per email')
        Log ('Prima diagnosi programmata per il ' + $quando.ToString('dd/MM/yyyy') + ' alle 10:00')
    } catch { Write-Host ('       ERRORE - prima diagnosi non programmata: ' + $_.Exception.Message); Log ('ERRORE programmazione prima diagnosi: ' + $_.Exception.Message) }
}
#FINE_DIAGPRIMA

#INIZIO_BLOCCOWU
$b = Join-Path $env:LOGDIR 'backup_originale'
$fr = Join-Path $b 'registro.xml'
$vb = @(VociBloccoWU)
# backup di una versione vecchia del file: aggiungo questi valori (ancora originali) prima di cambiarli
if (Test-Path -LiteralPath $fr) {
    $reg = @(Import-Clixml -LiteralPath $fr)
    $mancano = @(@(VociBloccoWU -tutte) | Where-Object { $v = $_; -not ($reg | Where-Object { $_.Path -eq $v[0] -and $_.Name -eq $v[1] }) })
    if ($mancano.Count -gt 0) { $reg += @(FotoRegistro $mancano); $reg | Export-Clixml -LiteralPath $fr }
}
foreach ($v in $vb) {
    $tipo = 'DWord'; if ($v.Count -gt 3) { $tipo = $v[3] }
    if (-not (Test-Path -LiteralPath $v[0])) { New-Item -Path $v[0] -Force | Out-Null }
    New-ItemProperty -LiteralPath $v[0] -Name $v[1] -Value $v[2] -PropertyType $tipo -Force | Out-Null
}
$fisso = @($vb | Where-Object { $_[1] -eq 'TargetReleaseVersionInfo' })
if (VersioneFinita) {
    # versione senza piu aggiornamenti di sicurezza: tolgo il blocco messo prima (l originale resta nella copia per l opzione 9, poi 4)
    $wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    foreach ($n in 'TargetReleaseVersion', 'ProductVersion', 'TargetReleaseVersionInfo') { Remove-ItemProperty -LiteralPath $wu -Name $n -Force -ErrorAction SilentlyContinue }
    $dvf = [string](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion
    Write-Host ('      ATTENZIONE - Windows 11 ' + $dvf + ' non riceve piu aggiornamenti di sicurezza: NON la blocco, Windows Update la porta alla versione nuova (di notte)')
    Log ('Windows Update: versione ' + $dvf + ' finita, non bloccata (passa alla versione nuova)')
}
if ($fisso.Count -gt 0) { Write-Host ('      OK - Windows resta su ' + (@($vb | Where-Object { $_[1] -eq 'ProductVersion' })[0][2]) + ' ' + $fisso[0][2] + ': niente nuove versioni da sole') }
Write-Host '      OK - i driver non li cambia piu Windows Update (solo aggiornamenti di sicurezza)'
if ($fisso.Count -gt 0) { Log ('Windows Update: versione bloccata su ' + $fisso[0][2] + ', driver esclusi') } else { Log 'Windows Update: driver esclusi' }
#FINE_BLOCCOWU

#INIZIO_VELOCE
# Ottimizzazioni prese da AtlasOS e Chris Titus, solo quelle sicure per una cassa
$b = Join-Path $env:LOGDIR 'backup_originale'
# Se il backup originale e di una versione vecchia del file, aggiungo questi valori (ancora originali) prima di cambiarli
$fr = Join-Path $b 'registro.xml'
if (Test-Path -LiteralPath $fr) {
    $reg = @(Import-Clixml -LiteralPath $fr)
    $mancano = @(VociVeloci | Where-Object { $v = $_; -not ($reg | Where-Object { $_.Path -eq $v[0] -and $_.Name -eq $v[1] }) })
    if ($mancano.Count -gt 0) { $reg += @(FotoRegistro $mancano); $reg | Export-Clixml -LiteralPath $fr }
}
$fa = Join-Path $b 'attivita_extra.xml'
if ((Test-Path -LiteralPath $b) -and -not (Test-Path -LiteralPath $fa)) { @(FotoAttivita) | Export-Clixml -LiteralPath $fa }
$ft = Join-Path $b 'teredo.txt'
if ((Test-Path -LiteralPath $b) -and -not (Test-Path -LiteralPath $ft)) { $tc = Get-NetTeredoConfiguration; if ($tc) { Set-Content -LiteralPath $ft -Value ([string]$tc.Type) } }
# Servizio AI di Windows 11 (WSAIFabricSvc): resta installato ma parte solo se serve, cosi non tiene occupata memoria
$ai = Get-CimInstance Win32_Service -Filter "Name='WSAIFabricSvc'"
$fs = Join-Path $b 'servizi.xml'
if ($ai -and (Test-Path -LiteralPath $fs)) {
    $sv = @(Import-Clixml -LiteralPath $fs)
    if (-not ($sv | Where-Object { $_.Name -eq 'WSAIFabricSvc' })) { $sv += [pscustomobject]@{ Name = 'WSAIFabricSvc'; StartMode = $ai.StartMode; Delayed = [bool]$ai.DelayedAutoStart; State = $ai.State }; $sv | Export-Clixml -LiteralPath $fs }
}
if ($ai -and $ai.StartMode -eq 'Auto') { & sc.exe config WSAIFabricSvc start= demand | Out-Null; Write-Host '       - servizio AI di Windows (WSAIFabricSvc) parte solo quando serve' }

foreach ($v in @(VociVeloci)) {
    $tipo = 'DWord'; if ($v.Count -gt 3) { $tipo = $v[3] }
    if (-not (Test-Path -LiteralPath $v[0])) { New-Item -Path $v[0] -Force | Out-Null }
    New-ItemProperty -LiteralPath $v[0] -Name $v[1] -Value $v[2] -PropertyType $tipo -Force | Out-Null
}
# Teredo (tunnel IPv6 su Internet): non serve, la rete del negozio e le cartelle condivise usano IPv4
Set-NetTeredoConfiguration -Type Disabled
# Svuota l'elenco dei programmi rallentati dal Fault Tolerant Heap (es. la cassa dopo qualche blocco)
& rundll32.exe 'fthsvc.dll,FthSysprepSpecialize'
# Outlook e Dev Home non si reinstallano da soli
foreach ($k in 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate', 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate') { Remove-Item -LiteralPath $k -Recurse -Force }
$spente = 0
foreach ($t in @(AttivitaVeloci)) {
    $d = DividiAttivita $t
    if (Get-ScheduledTask -TaskPath $d[0] -TaskName $d[1]) { Disable-ScheduledTask -TaskPath $d[0] -TaskName $d[1] | Out-Null; $spente++ }
}
Write-Host '       - programmi che si erano bloccati (es. la cassa) non piu rallentati'
Write-Host '       - priorita al programma aperto sullo schermo'
Write-Host '       - i programmi di avvio partono subito, senza attesa'
Write-Host '       - Store: niente aggiornamenti automatici delle app'
Write-Host '       - ricerca di Start solo sul PC (niente Bing)'
Write-Host '       - Assistente compatibilita programmi e segnalazione errori spenti'
Write-Host '       - meno scritture sul disco (ultimo accesso dei file)'
Write-Host '       - cronologia attivita, posizione, pubblicita e raccolta digitazione spente'
Write-Host '       - Edge senza pubblicita, suggerimenti e invio dati (Edge resta installato)'
Write-Host '       - Bloc Num acceso all avvio, niente finestra Tasti permanenti, Termina attivita sulla barra'
Write-Host '       - Esplora file piu veloce nelle cartelle grandi, niente schermata di blocco'
Write-Host '       - Teredo spento, Sensore memoria spento (la pulizia la fa gia questo file)'
Write-Host '       - Windows non cambia piu da solo la stampante predefinita'
Write-Host '       - niente finestra AutoPlay quando si mette una chiavetta'
Write-Host '       - Copilot, Recall e Click to Do spenti, niente pubblicita in Start e Impostazioni'
Write-Host '       - copia automatica del registro di sistema (per recuperare il PC se si rovina)'
Write-Host ('       - ' + $spente + ' attivita di raccolta dati spente')
Log ('Ottimizzazioni extra (da AtlasOS e Chris Titus) applicate, attivita di raccolta dati spente: ' + $spente)
#FINE_VELOCE
