# ============================================================
#  setup_lab.ps1
#  Lab NPA - Otomasi Red/Blue Team + AI (Ollama + Juice Shop)
#  Jalur: Ollama native Windows + Docker Desktop + Shell-GPT
#  Model: llama3.2:3b  (backend: ollama_chat via LiteLLM)
#  Jalankan:  powershell -ExecutionPolicy Bypass -File .\setup_lab.ps1
# ============================================================
$ErrorActionPreference = "Stop"
$MODEL = "llama3.2:3b"

function Step($n,$m){ Write-Host "`n==== [$n] $m ====" -ForegroundColor Cyan }
function Ok($m){   Write-Host "   [OK]  $m" -ForegroundColor Green }
function Warn($m){ Write-Host "   [!]   $m" -ForegroundColor Yellow }
function Die($m){  Write-Host "   [X]   $m" -ForegroundColor Red; exit 1 }

Step 1 "Cek prasyarat (Ollama, Docker, Python)"
if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) { Die "Ollama tidak ditemukan. Install: https://ollama.com/download" }
Ok "Ollama terpasang"
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Die "Docker tidak ditemukan. Install Docker Desktop." }
Ok "Docker terpasang"

# Python asli: utamakan launcher 'py' (hindari alias Microsoft Store)
$PY = $null
if (Get-Command py -ErrorAction SilentlyContinue) { & py --version *> $null; if ($LASTEXITCODE -eq 0) { $PY = "py" } }
if (-not $PY -and (Get-Command python -ErrorAction SilentlyContinue)) { & python --version *> $null; if ($LASTEXITCODE -eq 0) { $PY = "python" } }
if (-not $PY) { Die "Python asli tidak ditemukan. Install dari python.org (centang Add to PATH) atau matikan App execution aliases python.exe." }
Ok "Python ditemukan (perintah: $PY)"

Step 2 "Cek Docker daemon aktif"
& docker info *> $null
if ($LASTEXITCODE -ne 0) { Die "Docker Desktop belum jalan. Buka Docker Desktop, tunggu 'running', lalu ulangi." }
Ok "Docker daemon aktif"

Step 3 "Tarik model Ollama ($MODEL)"
& ollama pull $MODEL
if ($LASTEXITCODE -ne 0) { Die "Gagal menarik model $MODEL." }
Ok "Model $MODEL siap"

Step 4 "Pasang Shell-GPT (+ LiteLLM)"
& $PY -m pip install --upgrade "shell-gpt[litellm]"
if ($LASTEXITCODE -ne 0) { Die "Gagal memasang shell-gpt." }
& $PY -m pip show shell-gpt *> $null
if ($LASTEXITCODE -ne 0) { Die "shell-gpt tidak terdeteksi setelah instalasi." }
Ok "shell-gpt terpasang (interpreter: $PY)"

Step 5 "Tulis konfigurasi sgpt -> Ollama"
$cfgDir = Join-Path $HOME ".config\shell_gpt"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
$cfg = Join-Path $cfgDir ".sgptrc"
@"
DEFAULT_MODEL=ollama_chat/$MODEL
API_BASE_URL=http://localhost:11434
USE_LITELLM=true
OPENAI_API_KEY=ollama
OLLAMA_API_BASE=http://localhost:11434
REQUEST_TIMEOUT=300
"@ | Set-Content -Encoding ASCII $cfg
Ok "Config: $cfg"

# Daftarkan folder Scripts ke PATH user agar 'sgpt' dikenali di terminal baru
$scripts = & $PY -c "import sysconfig; print(sysconfig.get_path('scripts'))"
if ($scripts -and ($env:Path -notlike "*$scripts*")) {
  [Environment]::SetEnvironmentVariable("Path", $env:Path + ";" + $scripts, "User")
  Ok "PATH ditambah: $scripts (berlaku di terminal BARU)"
}

Step 6 "Jalankan OWASP Juice Shop (Docker, localhost:3000)"
& docker rm -f juiceshop *> $null
& docker run --rm -d -p 3000:3000 --name juiceshop bkimminich/juice-shop | Out-Null
if ($LASTEXITCODE -ne 0) { Die "Gagal menjalankan kontainer Juice Shop." }
Start-Sleep -Seconds 10
Ok "Kontainer juiceshop berjalan"

Step 7 "Verifikasi"
try { $r = Invoke-WebRequest -UseBasicParsing http://localhost:3000 -TimeoutSec 25; Ok "Juice Shop HTTP $($r.StatusCode)" }
catch { Warn "Juice Shop belum merespons; tunggu 10-20 detik, buka http://localhost:3000 manual." }
Write-Host "`n   Uji sgpt (model lokal, respons pertama bisa lambat):" -ForegroundColor Cyan
& $PY -m sgpt "balas satu kata saja: siap"
if ($LASTEXITCODE -ne 0) { Warn "Uji sgpt gagal. Cek Ollama aktif & isi $cfg." }

Write-Host "`n==== SELESAI ====" -ForegroundColor Green
Write-Host "Aplikasi : http://localhost:3000"
Write-Host "Score-bd : http://localhost:3000/#/score-board"
Write-Host "Pakai sgpt: 'sgpt ...' (terminal baru) atau '$PY -m sgpt ...'"
Write-Host "Reset    : powershell -ExecutionPolicy Bypass -File .\reset_lab.ps1"
