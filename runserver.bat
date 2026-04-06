@echo off
setlocal EnableExtensions
cd /d "%~dp0"

set "MYSQLD=D:\fivem\xampp\mysql\bin\mysqld.exe"
set "MYSQLINI=D:\fivem\xampp\mysql\bin\my.ini"
set "MYSQL=D:\fivem\xampp\mysql\bin\mysql.exe"
set "MYSQLADMIN=D:\fivem\xampp\mysql\bin\mysqladmin.exe"
set "MYSQL_HOST=127.0.0.1"
set "MYSQL_PORT=3306"
set "MYSQL_USER=root"
set "MYSQL_DB=esx_ox"
set "MYSQL_BOOT_LOG=%~dp0db\mysql_boot.log"
set "MYSQL_WAIT_SECONDS=90"

echo Verifica database locale...

if not exist "%MYSQLD%" (
    echo ERRORE: file MySQL locale non trovato:
    echo   %MYSQLD%
    pause
    exit /b 1
)

if not exist "%MYSQLINI%" (
    echo ERRORE: file MySQL locale non trovato:
    echo   %MYSQLINI%
    pause
    exit /b 1
)

if not exist "%MYSQL%" (
    echo ERRORE: client MySQL non trovato:
    echo   %MYSQL%
    pause
    exit /b 1
)

if not exist "%MYSQLADMIN%" (
    echo ERRORE: mysqladmin non trovato:
    echo   %MYSQLADMIN%
    pause
    exit /b 1
)

if not exist "%~dp0db" mkdir "%~dp0db" >nul 2>&1

"%MYSQLADMIN%" -h%MYSQL_HOST% -P%MYSQL_PORT% -u%MYSQL_USER% ping --silent >nul 2>&1
if errorlevel 1 (
    tasklist /FI "IMAGENAME eq mysqld.exe" | find /I "mysqld.exe" >nul
    if errorlevel 1 (
        echo MySQL non pronto su %MYSQL_HOST%:%MYSQL_PORT%, avvio mysqld locale...
        start "SLC MySQL" /min cmd /c ""%MYSQLD%" --defaults-file="%MYSQLINI%" --console >> "%MYSQL_BOOT_LOG%" 2>&1"
    ) else (
        echo MySQL in avvio o non ancora pronto, attendo risposta...
    )
) else (
    echo MySQL risponde al ping, verifico il database %MYSQL_DB%...
)

powershell -NoProfile -Command ^
    "$deadline=(Get-Date).AddSeconds(%MYSQL_WAIT_SECONDS%);" ^
    "$ready=$false;" ^
    "do {" ^
    "  & '%MYSQLADMIN%' '-h%MYSQL_HOST%' '-P%MYSQL_PORT%' '-u%MYSQL_USER%' 'ping' '--silent' *> $null;" ^
    "  if ($LASTEXITCODE -eq 0) {" ^
    "    & '%MYSQL%' '-h%MYSQL_HOST%' '-P%MYSQL_PORT%' '-u%MYSQL_USER%' '-D' '%MYSQL_DB%' '-e' 'SELECT 1;' *> $null;" ^
    "    if ($LASTEXITCODE -eq 0) { $ready=$true; break }" ^
    "  }" ^
    "  Start-Sleep -Milliseconds 500" ^
    "} while ((Get-Date) -lt $deadline);" ^
    "if ($ready) { exit 0 } else { exit 1 }"

if errorlevel 1 (
    echo ERRORE: MySQL non e pronto per FiveM.
    echo Controlla:
    echo   %MYSQL_BOOT_LOG%
    echo   D:\fivem\xampp\mysql\data\mysql_error.log
    pause
    exit /b 1
)

echo Database pronto. Avvio FXServer...

if not exist "%~dp0artifacts\FXServer.exe" (
    echo FXServer.exe non trovato in artifacts.
    pause
    exit /b 1
)

"%~dp0artifacts\FXServer.exe" +exec server.cfg +set onesync on
pause
