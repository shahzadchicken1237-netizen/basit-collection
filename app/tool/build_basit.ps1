# Basit Collections — Play Store ke liye AAB (aur testing ke liye APK)
# Chalane ka tareeqa (app folder se):  powershell -ExecutionPolicy Bypass -File tool\build_basit.ps1
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
flutter build appbundle --release --flavor basit --dart-define=BRAND=basit
flutter build apk --release --flavor basit --dart-define=BRAND=basit
Write-Host ""
Write-Host "AAB: build\app\outputs\bundle\basitRelease\app-basit-release.aab" -ForegroundColor Green
Write-Host "APK: build\app\outputs\flutter-apk\app-basit-release.apk" -ForegroundColor Green
