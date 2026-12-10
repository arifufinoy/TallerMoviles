@echo off
REM Genera los archivos de plataforma que faltan (no sobrescribe los del taller)
cd /d "%~dp0"
echo === flutter create ===
call flutter create --org com.tuinstituto --project-name fitness_tracker --platforms android .
echo === flutter pub get ===
call flutter pub get
echo === flutter analyze ===
call flutter analyze
echo === flutter test ===
call flutter test
echo.
echo Listo. Conecta el celular y ejecuta: flutter run
echo Para el APK: flutter build apk --release
pause
