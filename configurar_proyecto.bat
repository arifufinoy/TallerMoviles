@echo off
REM Fitness Tracker v2: genera archivos de plataforma, codigo Pigeon y verifica
cd /d "%~dp0"
echo === flutter create (solo crea lo que falta) ===
call flutter create --org com.tuinstituto --project-name fitness_tracker --platforms android .
echo === flutter pub get ===
call flutter pub get
echo === Pigeon: genera DeviceApi.g.kt y device_api.g.dart ===
call dart run pigeon --input pigeons/device_api.dart
echo === flutter analyze ===
call flutter analyze
echo === flutter test ===
call flutter test
echo.
echo Listo. Para probar: flutter run   ^|   APK: flutter build apk --release
pause
