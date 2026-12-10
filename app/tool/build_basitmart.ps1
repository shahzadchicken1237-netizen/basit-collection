# Basit Mart — Play Store ke liye AAB (aur testing ke liye APK)
# Chalane ka tareeqa (app folder se):  powershell -ExecutionPolicy Bypass -File tool\build_basitmart.ps1
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
flutter build appbundle --release --flavor basitmart --dart-define=BRAND=basitmart
flutter build apk --release --flavor basitmart --dart-define=BRAND=basitmart
Write-Host ""
Write-Host "AAB: build\app\outputs\bundle\basitmartRelease\app-basitmart-release.aab" -ForegroundColor Green
Write-Host "APK: build\app\outputs\flutter-apk\app-basitmart-release.apk" -ForegroundColor Green
