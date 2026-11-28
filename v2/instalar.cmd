@echo off
setlocal
pushd "%~dp0" || exit /b 1
if not defined LOCALAPPDATA goto error
if not exist "ruedas\*.whl" goto error
if exist "%LOCALAPPDATA%\Programs\Python\Python312\python.exe" (
  set "pythonV2=%LOCALAPPDATA%\Programs\Python\Python312\python.exe"
) else (
  set "pythonV2=python.exe"
)
set "versionV2="
where py.exe >nul 2>&1 && set "pythonV2=py.exe" && set "versionV2=-3.12"
"%pythonV2%" %versionV2% -I -c "import platform, struct, sys; sys.exit(sys.version_info[:2] != (3, 12) or platform.machine().upper() not in ('AMD64', 'X86_64') or struct.calcsize('P') != 8)"
if errorlevel 1 (
  echo Instala Python 3.12 x64 y vuelve a ejecutar este archivo.
  goto error
)
set "instalacionV2=%LOCALAPPDATA%\GeneradorAsignacionesV2App"
set "entornoV2=%instalacionV2%\entorno-%RANDOM%-%RANDOM%"
mkdir "%entornoV2%" || goto error
"%pythonV2%" %versionV2% -I -m venv "%entornoV2%" || goto error
"%entornoV2%\Scripts\python.exe" -I -m pip --isolated install --no-index --no-cache-dir --find-links "%CD%\ruedas" generador-asignaciones-v2 || goto error
"%entornoV2%\Scripts\python.exe" -I -m pip check || goto error
powershell.exe -NoProfile -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "$shellV2 = New-Object -ComObject WScript.Shell;" ^
  "$escritorioV2 = $shellV2.SpecialFolders.Item('Desktop');" ^
  "if ($env:GENERADOR_V2_DESTINO_ACCESO) { $escritorioV2 = $env:GENERADOR_V2_DESTINO_ACCESO };" ^
  "$accesoV2 = $shellV2.CreateShortcut((Join-Path $escritorioV2 'Generador de Asignaciones V2.lnk'));" ^
  "$accesoV2.TargetPath = Join-Path $env:entornoV2 'Scripts\pythonw.exe';" ^
  "$accesoV2.Arguments = '-I -m generador_asignaciones_v2';" ^
  "$accesoV2.WorkingDirectory = $env:instalacionV2; $accesoV2.Save()" || goto error
echo Instalacion completada. Abre Generador de Asignaciones V2 en el escritorio.
popd
if not defined GENERADOR_V2_DESTINO_ACCESO pause
exit /b 0

:error
echo No se pudo instalar la V2. Revisa los mensajes anteriores.
popd
if not defined GENERADOR_V2_DESTINO_ACCESO pause
exit /b 1
