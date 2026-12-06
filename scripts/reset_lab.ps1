# reset_lab.ps1 - hentikan & bersihkan lab
$ErrorActionPreference = "SilentlyContinue"
Write-Host "Menghentikan Juice Shop..." -ForegroundColor Cyan
docker rm -f juiceshop
Write-Host "[OK] Juice Shop dihentikan & dihapus (kontainer --rm, data bersih saat dibuat ulang)." -ForegroundColor Green
Write-Host "Ollama tetap berjalan di system tray; boleh dibiarkan atau keluar manual lewat ikon tray."
