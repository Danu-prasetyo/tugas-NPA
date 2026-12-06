# ============================================================
#  verify_lab.ps1
# ============================================================
Write-Host "==== VERIFY LAB ====" -ForegroundColor Cyan

Write-Host "`n[1] List Model Ollama:" -ForegroundColor Cyan
ollama list

Write-Host "`n[2] Check Container Status OWASP Juice Shop:" -ForegroundColor Cyan
docker ps --filter "name=juiceshop"

Write-Host "`n[3] Juice Shop (http://localhost:3000):" -ForegroundColor Cyan
try { $r = Invoke-WebRequest -UseBasicParsing http://localhost:3000 -TimeoutSec 15
      Write-Host ("   HTTP {0} OK" -f $r.StatusCode) -ForegroundColor Green }
catch { Write-Host "   tidak merespons" -ForegroundColor Yellow }

Write-Host "`n[4] Shell-GPT + Ollama (test model locally):" -ForegroundColor Cyan
py -m sgpt "balas satu kata saja: siap"

Write-Host "`n[5] sgpt Configuration:" -ForegroundColor Cyan
Get-Content "$env:USERPROFILE\.config\shell_gpt\.sgptrc"

Write-Host "`n==== SELESAI ====" -ForegroundColor Green
