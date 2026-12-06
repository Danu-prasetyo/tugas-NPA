# Tugas NPA — Otomasi Red Team & Blue Team dengan AI Lokal

> Studi kasus **OWASP Juice Shop** menggunakan **Shell-GPT + Ollama (`llama3.2:3b`)**
> Mata kuliah *Network Programming & Administration* — **Danu Prasetyo_250401020163**

Repositori ini mendokumentasikan simulasi otomasi keamanan berbantuan AI lokal: **Red Team** menemukan & membuktikan kerentanan, **Blue Team** mendeteksi & memperbaikinya. Model AI dijalankan **lokal** (gratis, privat) via Ollama dan dihubungkan ke terminal lewat Shell-GPT. Seluruhnya berjalan di lab terisolasi (`localhost` / Docker) milik sendiri.

> ⚠️ **Etika & Legal** — Semua pengujian dilakukan terhadap OWASP Juice Shop (aplikasi yang memang dibuat untuk latihan) di `localhost` milik sendiri. Teknik di sini untuk pembelajaran **pertahanan**. Jangan pernah menguji sistem pihak lain tanpa izin tertulis.

---

## Komponen

| Komponen | Peran |
|---|---|
| OWASP Juice Shop (Docker) | Target latih (memetakan ke OWASP Top 10) |
| Ollama + `llama3.2:3b` | Model AI lokal (gratis, luring, privat) |
| Shell-GPT (`sgpt`) | Jembatan terminal ↔ model AI |
| Wireshark | Analisis lalu lintas (sisi Blue Team) |

## 📁 Struktur Repositori

```
tugas-NPA/
├── README.md        
├── Tugas.md         
├── docs/            
├── images/          
└── scripts/         
```

---

## Setup Lab

**Prasyarat:** [Ollama](https://ollama.com/download), [Docker Desktop](https://www.docker.com/products/docker-desktop), Python 3 (launcher `py`).

```powershell
cd scripts
powershell -ExecutionPolicy Bypass -File .\setup_lab.ps1
```

Script otomatis: cek prasyarat → `ollama pull llama3.2:3b` → pasang `shell-gpt[litellm]` → tulis konfigurasi `.sgptrc` (`ollama_chat/llama3.2:3b`, `REQUEST_TIMEOUT=300`) → jalankan Juice Shop di `localhost:3000` → verifikasi.

Verifikasi:

```powershell
powershell -ExecutionPolicy Bypass -File .\verify_lab.ps1
```

![Verifikasi setup lab](images/setup_verify.png)

---

## Reconnaissance

```powershell
curl.exe -sI http://localhost:3000 > headers.txt
Get-Content headers.txt | py -m sgpt "Dari header HTTP berikut, web server/framework apa yang dipakai?"
```

Header asli menunjukkan sidik jari **Node.js / Express + helmet** (`X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Permissions-Policy`, header kustom `X-Recruiting`, weak `ETag`). *Catatan: sgpt menebak "Nginx/Apache/PHP" — keliru; contoh keterbatasan AI yang dikoreksi manual.*

![Recon header](images/recon_headers.png)

---

## Red Team — 5 Kerentanan (OWASP Top 10)

### 1. SQL Injection pada Login — `A03: Injection`
Form login merangkai input ke kueri SQL, sehingga autentikasi dapat dilewati. Isi field **email** dengan payload berikut (password bebas):

```
' OR 1=1--
```

**Hasil:** login sebagai `admin@juice-sh.op` — challenge *Login Admin* solved.

![PoC1 SQLi](images/poc1_sqli.png)

### 2. Weak / Default Password — `A07: Auth Failures`
Sandi admin lemah dan mudah ditebak:

```
Email    : admin@juice-sh.op
Password : admin123
```

**Hasil:** login tanpa SQLi — challenge *Password Strength* solved.

![PoC2 Weak Password](images/poc2_weakpass.png)

### 3. Broken Access Control / IDOR — `A01`
ID keranjang (`bid`) dipercaya dari sisi klien. Ubah `bid` di **DevTools → Session Storage** ke angka lain, lalu buka *Your Basket*.

**Hasil:** keranjang milik user lain tampil — challenge *View Basket* solved.

![PoC3 IDOR](images/poc3_idor.png)

### 4. DOM-based XSS — `A03`
Input pencarian tidak di-encode. Masukkan payload uji (edukatif, hanya memunculkan dialog):

```html
<iframe src="javascript:alert(`xss`)">
```

**Hasil:** dialog `xss` tereksekusi — challenge *DOM XSS* solved.

![PoC4 dialog XSS](images/poc4_xss_dialog.png)
![PoC4 notifikasi](images/poc4_xss_notif.png)

### 5. Sensitive Data Exposure / Misconfiguration — `A02 / A05`
Direktori berkas publik terbuka di `http://localhost:3000/ftp`, memuat berkas sensitif (`acquisitions.md`, `incident-support.kdbx`, `package.json.bak`, dll).

**Hasil:** isi dokumen rahasia `acquisitions.md` terbaca — challenge *Confidential Document* solved.

![PoC5 listing /ftp](images/poc5_ftp_listing.png)
![PoC5 dokumen rahasia](images/poc5_ftp_confidential.png)

### Ringkasan Temuan

| # | Temuan | OWASP | Status |
|---|--------|-------|--------|
| 1 | SQL Injection login | A03 | ✅ Terbukti |
| 2 | Weak/default password | A07 | ✅ Terbukti |
| 3 | IDOR (View Basket) | A01 | ✅ Terbukti |
| 4 | DOM XSS | A03 | ✅ Terbukti |
| 5 | /ftp exposure + confidential doc | A02/A05 | ✅ Terbukti |

---

## Blue Team — Deteksi & Perbaikan

### Deteksi dengan Wireshark
Menangkap loopback lalu mengulang serangan login. Filter: `http.request.uri contains "login"`. Pada paket **POST /rest/user/login**, body JSON `{"email":"' OR 1=1--","password":"x"}` terbaca sebagai **teks polos** — payload & kredensial tidak terenkripsi (HTTP).

![Deteksi Wireshark](images/blue_wireshark_sqli.png)

### Perbaikan (Remediasi)

| Kerentanan | Perbaikan inti |
|---|---|
| SQL Injection | Prepared statement / parameterized query + validasi input |
| Weak password | Hash **bcrypt/argon2** + account lockout + **2FA (TOTP)** |
| IDOR | Cek kepemilikan objek di sisi server (default-deny) |
| DOM XSS | Output encoding sesuai konteks + **CSP** (helmet) |
| /ftp exposure | Keluarkan berkas sensitif dari web root, matikan directory listing |
| Transport | **HTTPS/TLS** + rate limiting Nginx |

---

## Temuan: Keterbatasan AI Lokal (3B)

Dari **6 kali** pemanfaatan `sgpt`, **keenamnya mengandung kesalahan** — bukti empiris bahwa model kecil mempercepat kerja namun **wajib diverifikasi manusia**:

| Konteks | Kesalahan AI | Koreksi |
|---|---|---|
| Klasifikasi SQLi | Disebut A4/A7 | **A03: Injection** |
| Hardening sandi | "Enkripsi TrueCrypt" | **Hashing** bcrypt/argon2 + MFA |
| Definisi IDOR | Sirkular/bertele-tele | Akses objek tanpa cek kepemilikan |
| Pencegahan XSS | Kode CSP halusinasi | Output encoding + CSP header |
| Direktori terekspos | Windows Firewall/GPO (salah konteks) | Hardening web app/route |
| Recon header | Tebak Nginx/Apache/PHP | Node/Express + helmet |

---

## Video PoC

YouTube: _https://youtu.be/21Ckb9LLckM_

---
