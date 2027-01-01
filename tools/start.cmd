@echo off
rem Builds the app from scratch and starts it. Made for a double click.
rem To use other data, name their folder in .test-artifacts: start.cmd sample-600
setlocal
cd /d "%~dp0..\app"

rem A running app locks its own files, so the build would fail.
tasklist /fi "imagename eq MovieTracker.exe" | "%SystemRoot%\System32\find.exe" /i "MovieTracker.exe" >nul
if not errorlevel 1 (
  echo MovieTracker is still running. Close it and try again.
  pause
  exit /b 1
)

rem Always from scratch: when a path is spelled c:\ once and C:\ the next time,
rem Flutter deletes its own generated files and the build fails with C1083.
call flutter clean >nul
call flutter build windows --release
if errorlevel 1 (
  echo The build failed, see above.
  pause
  exit /b 1
)
set "data=%~1"
if not defined data set "data=dev-data"
rem The default folder is inside of build and would be deleted every time.
start "" "build\windows\x64\runner\Release\MovieTracker.exe" --data-dir "%CD%\..\.test-artifacts\%data%"
