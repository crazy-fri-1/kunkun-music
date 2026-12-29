@echo off
setlocal
REM Local release APK builder for Windows.
REM - Repo keeps the official gradle-wrapper URL so GitHub CI works unchanged.
REM - Uses cached Gradle distribution and --no-pub to avoid local proxy 502 on pub.dev.
REM - Forces IPv4 for Java networking to avoid IPv6 connect timeouts.
cd /d "%~dp0\.."

set "FLUTTER=E:\flutter_sdk\flutter\bin\flutter.bat"
if not exist "%FLUTTER%" set "FLUTTER=flutter"

set "JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true"

echo [1/2] Building release APK using cached dependencies (--no-pub)...
call "%FLUTTER%" build apk --release --no-pub --android-skip-build-dependency-validation
if errorlevel 1 (
  echo.
  echo Build failed. If dependencies were changed and missing locally,
  echo run "flutter pub get" once with working network, then re-run this script.
  exit /b 1
)

echo [2/2] Copying versioned APK...
set "VER=unknown"
for /f "tokens=2 delims=: " %%a in ('findstr /b "version:" pubspec.yaml') do set "VER=%%a"
set "OUT=build\app\outputs\flutter-apk"
copy /y "%OUT%\app-release.apk" "%OUT%\kunkun_music_v%VER%_release.apk" >nul
echo.
echo Done: %cd%\%OUT%\kunkun_music_v%VER%_release.apk
endlocal
