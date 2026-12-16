@echo off
rem Instalar.bat - abre el instalador grafico de dev-env (doble clic).
rem Funciona dentro del repo o descargado suelto: en ese caso instala Git (winget)
rem y clona el repo en %USERPROFILE%\dev-env antes de abrir el instalador.
setlocal
set "REPO_URL=https://github.com/JesusZacarias/dev-env.git"
set "GUI=installer\DevEnvInstaller.ps1"

set "REPO=%~dp0"
if exist "%REPO%%GUI%" goto :run

set "REPO=%USERPROFILE%\dev-env\"
if exist "%REPO%%GUI%" goto :update

where git >nul 2>nul
if errorlevel 1 goto :installgit
goto :clone

:installgit
echo Instalando Git con winget...
where winget >nul 2>nul
if errorlevel 1 (
  echo No se encontro winget. Instala "App Installer" desde Microsoft Store y vuelve a abrir este archivo.
  pause
  exit /b 1
)
winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
set "PATH=%PATH%;%ProgramFiles%\Git\cmd"
where git >nul 2>nul
if errorlevel 1 (
  echo Git se instalo pero no se encuentra. Cierra esta ventana y vuelve a abrir Instalar.bat.
  pause
  exit /b 1
)

:clone
echo Descargando dev-env en %REPO% ...
git clone "%REPO_URL%" "%REPO:~0,-1%"
if errorlevel 1 (
  echo No se pudo clonar %REPO_URL%. Revisa la conexion e intentalo de nuevo.
  pause
  exit /b 1
)
goto :run

:update
echo Actualizando dev-env en %REPO% ...
git -C "%REPO:~0,-1%" pull --ff-only

:run
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%REPO%%GUI%"
exit /b 0
