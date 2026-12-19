@ECHO OFF
REM ************************************************************
REM @file  webservice_update.cmd
REM @brief Script to update webservice files
REM
REM multiOTP - Strong two-factor authentication PHP class package
REM https://www\.multiOTP.net
REM 
REM Windows batch file for Windows Windows 7/8/8.1/10/11/2012(R2)/2016/2019/2022/2025
REM
REM @author    Andre Liechti, SysCo systemes de communication sa, <info@multiotp.net>
REM @version   5.10.5.3
REM @date      2026-12-19
REM @since     2013-08-09
REM @copyright (c) 2013-2026 SysCo systemes de communication sa
REM @copyright GNU Lesser General Public License
REM
REM
REM Description
REM
REM   webservice_update.cmd is a small script that will
REM     update PHP and nginx to the last versions.
REM
REM
REM Licence
REM
REM   Copyright (c) 2013-2026 SysCo systemes de communication sa
REM   SysCo (tm) is a trademark of SysCo systemes de communication sa
REM   (http://www.sysco.ch/)
REM   All rights reserved.
REM
REM   This file is part of the multiOTP project.
REM
REM
REM Change Log
REM
REM   2026-12-19 5.10.5.2 Initial release
REM
REM ************************************************************
SETLOCAL EnableDelayedExpansion

:: Admin rights
NET SESSION >nul 2>&1
if %errorlevel% neq 0 (
    ECHO Admin rights...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

:: Current folder
CD /d "%~dp0"

:: Configuration
SET "INSTALL_DIR=%~d0%~p0"
IF EXIST "%INSTALL_DIR%\webservice" SET "INSTALL_DIR=%~d0%~p0\webservice"
SET "SERVICE_NAME=multiOTPservice"

:: Nginx configuration
SET "NGINX_DOWNLOAD_PAGE=https://nginx.org/en/download.html"
SET "NGINX_FILES=nginx.exe conf\nginx.conf conf\mime.types conf\fastcgi_params conf\fastcgi.conf html\index.html html\50x.html"
SET "NGINX_PROTECTED=conf\nginx.conf"

:: PHP configuration
SET "PHP_BRANCH=8.5"
SET "PHP_ARCH=x64"
SET "PHP_DIR=%INSTALL_DIR%\php"
SET "PHP_INDEX_URL=https://downloads.php.net/~windows/releases/latest/"
SET "CACERT_URL=https://raw.githubusercontent.com/bagder/ca-bundle/refs/heads/master/ca-bundle.crt"
SET "PHP_FILES=libcrypto-@.dll libpq.dll libsasl.dll libssl-@.dll php.exe php8.dll php-cgi.exe php-win.exe ext\php_gd.dll ext\php_gmp.dll ext\php_ldap.dll ext\php_mbstring.dll ext\php_mysqli.dll ext\php_openssl.dll ext\php_pgsql.dll ext\php_sockets.dll"

:: Folders and files
SET "TEMP_NGINX_ZIP=%TEMP%\nginx-latest-%RANDOM%.zip"
SET "TEMP_NGINX_EXTRACT=%TEMP%\nginx_extract_%RANDOM%"
SET "TEMP_PHP_ZIP=%TEMP%\php-latest-%RANDOM%.zip"
SET "TEMP_PHP_EXTRACT=%TEMP%\php_extract_%RANDOM%"
SET "TEMP_CACERT=%TEMP%\cacert_%RANDOM%.pem"

FOR /f "delims=" %%i in ('powershell -NoProfile -Command "$p = Invoke-WebRequest -Uri '%NGINX_DOWNLOAD_PAGE%' -UseBasicParsing; $f = ($p.Links | Where-Object { $_.href -match 'nginx-[\d\.]+\.zip$' } | Select-Object -First 1).href; if ($f) { 'https://nginx.org' + $f }"') do set "NGINX_URL=%%i"

IF NOT DEFINED NGINX_URL (
    ECHO [ERROR] nginx download error.
    PAUSE
    EXIT /b 1
)
ECHO nginx URL: %NGINX_URL%

FOR /f "delims=" %%i in ('powershell -NoProfile -Command "$html = (Invoke-WebRequest -Uri '%PHP_INDEX_URL%' -UseBasicParsing).Content; if ($html -match 'php-%PHP_BRANCH%-nts-Win32-vs\d+-%PHP_ARCH%-latest\.zip') { $matches[0] }"') do set "PHP_ZIP_FILE=%%i"

IF NOT DEFINED PHP_ZIP_FILE (
    ECHO [ERROR] Branch %PHP_BRANCH% of PHP NTS %PHP_ARCH% not found.
    PAUSE
    EXIT /b 1
)
set "PHP_URL=%PHP_INDEX_URL%%PHP_ZIP_FILE%"
ECHO PHP URL: %PHP_URL%

curl.exe -f -L -s -S "%NGINX_URL%" -o "%TEMP_NGINX_ZIP%"
if %errorlevel% neq 0 (
    ECHO [ERROR] nginx download error.
    goto :CLEANUP_ERROR
)

curl.exe -f -L -s -S "%PHP_URL%" -o "%TEMP_PHP_ZIP%"
if %errorlevel% neq 0 (
    ECHO [ERROR] PHP download error.
    goto :CLEANUP_ERROR
)

curl.exe -f -L -s -S "%CACERT_URL%" -o "%TEMP_CACERT%"
if %errorlevel% neq 0 (
    ECHO [ERROR] cacert.pem download error.
    goto :CLEANUP_ERROR
)

MKDIR "%TEMP_NGINX_EXTRACT%"
tar -xf "%TEMP_NGINX_ZIP%" -C "%TEMP_NGINX_EXTRACT%"
if %errorlevel% neq 0 (
    ECHO [ERROR] nginx extraction error.
    goto :CLEANUP_ERROR
)

set "NGINX_SRC="
for /d %%D in ("%TEMP_NGINX_EXTRACT%\nginx-*") do set "NGINX_SRC=%%D"
if not defined NGINX_SRC (
    ECHO [ERROR] nginx root folder error.
    goto :CLEANUP_ERROR
)

MKDIR "%TEMP_PHP_EXTRACT%"
tar -xf "%TEMP_PHP_ZIP%" -C "%TEMP_PHP_EXTRACT%"
if %errorlevel% neq 0 (
    ECHO [ERROR] PHP extraction error.
    goto :CLEANUP_ERROR
)

SC QUERY "%SERVICE_NAME%" >nul 2>&1
if %errorlevel% equ 0 (
    net stop "%SERVICE_NAME%" >nul 2>&1
    timeout /t 2 /nobreak >nul
    ECHO %SERVICE_NAME% already stopped.
) else (
    ECHO [WARNING] "%SERVICE_NAME%" doesn't exists on this machine.
)

if not exist "%INSTALL_DIR%" MKDIR "%INSTALL_DIR%"

for %%F in (%NGINX_FILES%) do (
    if exist "%NGINX_SRC%\%%F" (
        set "SAVE_AS_ORG=0"
        for %%P in (%NGINX_PROTECTED%) do (
            if /i "%%F"=="%%P" (
                if exist "%INSTALL_DIR%\%%F" set "SAVE_AS_ORG=1"
            )
        )

        for %%D in ("%INSTALL_DIR%\%%F") do if not exist "%%~dpD" MKDIR "%%~dpD"

        if "!SAVE_AS_ORG!"=="1" (
            copy /y "%NGINX_SRC%\%%F" "%INSTALL_DIR%\%%F.org" >nul
            if !errorlevel! neq 0 (
                ECHO [ERROR] Unable to copy %%F.org.
            ) else (
                REM ECHO [PROTECTED] %%F kept, new file is renamed to %%F.org
            )
        ) else (
            copy /y "%NGINX_SRC%\%%F" "%INSTALL_DIR%\%%F" >nul
            if !errorlevel! neq 0 (
                ECHO [ERROR] Unable to replace %%F, file still locked.
            ) else (
                REM ECHO [OK] %%F
            )
        )
    ) else (
        ECHO [WARNING] nginx file not found: %%F
    )
)

if not exist "%INSTALL_DIR%\logs" MKDIR "%INSTALL_DIR%\logs"
if not exist "%INSTALL_DIR%\temp" MKDIR "%INSTALL_DIR%\temp"

if not exist "%PHP_DIR%" MKDIR "%PHP_DIR%"

for %%F in (%PHP_FILES%) do (
    set "PATTERN=%%F"
    set "PATTERN=!PATTERN:@=*!"
    set "FOUND=0"
    for %%M in ("%TEMP_PHP_EXTRACT%\!PATTERN!") do (
        if exist "%%~fM" (
            set "FOUND=1"
            set "REL_PATH=%%~fM"
            set "REL_PATH=!REL_PATH:%TEMP_PHP_EXTRACT%\=!"
            
            for %%D in ("%PHP_DIR%\!REL_PATH!") do if not exist "%%~dpD" MKDIR "%%~dpD"
            copy /y "%%~fM" "%PHP_DIR%\!REL_PATH!" >nul
            if !errorlevel! neq 0 (
                ECHO [ERROR] Unable to replace !REL_PATH!, file still locked.
            ) else (
                REM ECHO [OK] php\!REL_PATH!
            )
        )
    )
    if "!FOUND!"=="0" ECHO [WARNING] PHP file not found: !PATTERN!
)

if not exist "%PHP_DIR%\ext" MKDIR "%PHP_DIR%\ext"
COPY /y "%TEMP_CACERT%" "%PHP_DIR%\ext\cacert.pem" >nul
REM ECHO {OK] php\ext\cacert.pem

SC QUERY "%SERVICE_NAME%" >nul 2>&1
if %errorlevel% equ 0 (
    net start "%SERVICE_NAME%" >nul 2>&1
    if !errorlevel! equ 0 (
        REM ECHO Service %SERVICE_NAME% successfully started.
    ) else (
        ECHO [ERROR] Service "%SERVICE_NAME%" not started.
    )
)

call :CLEANUP_FILES

set "NGINX_EXE=%INSTALL_DIR%\nginx.exe"
set "PHP_EXE=%PHP_DIR%\php.exe"
set "NGINX_VER=unknown"
set "PHP_VER=unknown"

if exist "%NGINX_EXE%" (
    for /f "tokens=3" %%i in ('"%NGINX_EXE%" -v 2^>^&1') do set "NGINX_VER=%%i"
)
if exist "%PHP_EXE%" (
    for /f "delims=" %%i in ('powershell -NoProfile -Command "(Get-Item '%PHP_EXE%').VersionInfo.ProductVersion"') do set "PHP_VER=%%i"
)

ECHO.
ECHO ========================================================
ECHO Update done
ECHO - nginx: !NGINX_VER!
ECHO - PHP: PHP !PHP_VER! (%PHP_ARCH%)
ECHO - Folder: %INSTALL_DIR%
ECHO ========================================================

PAUSE
endlocal
exit /b 0

:: Cleanup
:CLEANUP_ERROR
call :CLEANUP_FILES
pause
endlocal
exit /b 1

:CLEANUP_FILES
del /q "%TEMP_NGINX_ZIP%" 2>nul
del /q "%TEMP_PHP_ZIP%" 2>nul
del /q "%TEMP_CACERT%" 2>nul
rmdir /s /q "%TEMP_NGINX_EXTRACT%" 2>nul
rmdir /s /q "%TEMP_PHP_EXTRACT%" 2>nul
exit /b 0
