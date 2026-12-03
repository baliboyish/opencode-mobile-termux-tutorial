# OpenCode Mobile di HP yang sama dengan Termux

**Tujuan: menjalankan server OpenCode melalui Termux, lalu chat lewat [OpenCode Mobile](https://github.com/beppe2880/opencode-mobile)—tanpa PC dan tanpa root.**

[🇬🇧 English](README.md)

![OpenCode Mobile menampilkan sesi yang berjalan di HP](images/opencode-mobile-session.jpg)

App adalah client, bukan server. Memasang APK saja tidak menyalakan server OpenCode atau membuat password server. Login/API key provider AI juga **berbeda dari password server**.

```text
Satu HP Android
  OpenCode Mobile → http://127.0.0.1:4096
                           ↓
                Server OpenCode di Ubuntu/proot
                           ↓
                        Termux
```

`127.0.0.1` berarti **HP ini**, bukan laptop. Panduan ini khusus server yang berjalan di HP yang sama.

## Mulai cepat (TL;DR)

1. Install Termux dan `proot-distro` ([2.1](#21-siapkan-termux)).
2. Install OpenCode **2.0.27** di dalam Ubuntu ([2.2](#22-install-opencode-di-ubuntu)).
3. Buat password server privat ([2.3](#23-buat-password-privat-yang-tetap)) dan launcher ([2.4](#24-buat-launcher-server)).
4. Jalankan lalu pastikan `/api/info` menampilkan `2.0.27` ([2.5](#25-start-pertama-biarkan-error-terlihat)).
5. Tambahkan server di app dan uji chat sungguhan ([bagian 3](#3-sambungkan-app-dan-uji-chat-sungguhan)).
6. Pasang helper `oc-ctl` untuk start background, status, dan auto-start ([bagian 4](#4-agar-tetap-hidup-background-dan-reboot)).

## Pilih titik awalmu

- **Ingin mengelola HP dari laptop?** Lihat [bagian 8](#8-opsional-kontrol-termux-dari-laptop-lewat-tailscale-ssh).
- **Sudah punya server tetapi gagal connect?** Mulai dari [diagnosis](#1-diagnosis-sebelum-reinstall).
- **Mulai dari nol atau sudah terbukti API native tidak kompatibel?** Ikuti [setup](#2-install-setup-hp-yang-telah-diuji).
- **Dulu berhasil, sekarang reconnecting terus?** Baca [pemulihan](#5-reconnecting-dan-masalah-lain).
- **Ingin membawa sesi lama?** Baca [catatan migrasi](#6-opsional-sesi-lama-dan-backup) setelah koneksi baru berhasil.

## Versi teruji dan batasannya

| OpenCode Mobile | Server OpenCode | Lingkungan | Status | Diuji |
|---|---|---|---|---|
| [`v0.20.0`](https://github.com/beppe2880/opencode-mobile/releases/tag/v0.20.0) (terbaru) | `2.0.27` (Ubuntu/proot) | Android 14 (ARM64) | Berjalan normal | 2026-12 |
| [`v0.17.0`](https://github.com/beppe2880/opencode-mobile/releases/tag/v0.17.0) | `2.0.27` (Ubuntu/proot) | Android 14 (ARM64) | Berjalan normal | 2026-11 |
| `v0.17.0` | `2.0.0-android-termux.2` (native) | Android 14 (ARM64) | Tidak kompatibel (`/api/info` 404) | 2026-11 |

Setup HP awal memakai Android 14, OpenCode Mobile **v0.17.0** (juga terverifikasi tetap berjalan setelah update ke **v0.20.0**), dan server OpenCode **2.0.27** di Ubuntu/proot. Build native yang gagal adalah **2.0.0-android-termux.2** dari [guysoft/opencode-termux](https://github.com/guysoft/opencode-termux).

Ini **pasangan versi yang pernah berhasil**, bukan klaim bahwa semua versi lain gagal atau build native tidak akan diperbarui. Lihat [rilis app terbaru yang diuji](https://github.com/beppe2880/opencode-mobile/releases/tag/v0.20.0) dan, sebagai contoh, [versi schema yang dipatok v0.17.0](https://github.com/beppe2880/opencode-mobile/blob/v0.17.0/tools/api-gen/package.json). Rilis yang lebih baru dari yang diuji bisa mengubah kebutuhan server; cek tabel di atas dahulu. Jumlah endpoint yang sama **tidak** membuktikan kompatibilitas penuh: schema respons, method HTTP, dan event streaming juga berpengaruh.

Perintah revisi di bawah memperjelas setup dan menaruh data di luar Ubuntu. Belum diuji ulang secara independen dari instalasi HP yang benar-benar bersih; lakukan checkpoint, jangan langsung menganggap sukses. Targetnya `proot-distro` yang mendukung `login --bind` dan Ubuntu di ARM64.

## 1. Diagnosis sebelum reinstall

**Jalankan di Termux, bukan shell Ubuntu.** Kalau sedang di shell Ubuntu, jalankan `exit` dahulu. Jangan reinstall Ubuntu atau menghapus database saat diagnosis.

Kalau sudah memakai OpenCode native, cek:

```bash
opencode --version
opencode service status
```

Gunakan URL yang benar-benar ditampilkan service, atau URL server yang kamu jalankan manual. **4096 adalah port panduan ini; 28570 dahulu adalah port service satu perangkat, bukan default semua pengguna.** Perintah service native tidak mengelola proses Ubuntu `serve` terpisah yang dibuat di bawah.

Uji URL server yang sebenarnya:

```bash
SERVER_URL='http://127.0.0.1:4096'  # ubah kalau port servermu berbeda
curl -sS --connect-timeout 3 --max-time 10 \
  -o /dev/null -w 'HTTP %{http_code}\n' "$SERVER_URL/api/info"
```

| Hasil | Artinya | Langkah berikutnya |
|---|---|---|
| `000` disertai error curl | Tidak menerima respons HTTP; bukan kode status HTTP | Cek URL, port, proses, dan log server. Jangan langsung menyalahkan password. |
| `401` tanpa kredensial | Ada server yang merespons dan meminta autentikasi | Ulangi memakai password server di bawah. Ini belum membuktikan versinya. |
| `200` | Ada respons sukses | Baca isinya; pastikan OpenCode dan versi yang dimaksud. |
| `404` | URL/endpoint tidak tersedia | Periksa server, base URL, dan versi API, dengan autentikasi bila diperlukan. |

Pemeriksaan dengan autentikasi (curl meminta password; jangan tempel password ke issue):

```bash
curl -sS --connect-timeout 3 --max-time 10 \
  --user opencode "$SERVER_URL/api/info"
```

- **401 dengan username benar:** periksa password server; mungkin berubah setelah restart.
- **200 berisi informasi versi:** jangan reinstall. Periksa URL/password tersimpan di app, lalu uji chat.
- **404 pada server OpenCode yang dimaksud:** cek kompatibilitas. Di kasus kami, native `2.0.0-android-termux.2` menyediakan `/api/server`, tetapi belum `/api/info` yang dipakai probe app v0.17.0. Hasilnya **“Not found on the server.”** Request berautentikasi ke `/api/server` membantu mengenali API lama tersebut.

404 di tempat lain belum tentu disebabkan mismatch versi yang sama. `/api/info` yang bisa diakses juga belum membuktikan semua fitur app bekerja.

## 2. Install setup HP yang telah diuji

Gunakan jalur ini bila membutuhkan server baru atau API native sudah terbukti tidak kompatibel. **Tidak wajib punya OpenCode native atau agent AI sebelumnya.** Proot memungkinkan server Linux berjalan di Ubuntu melalui Termux; bukan mengganti Android dan tidak membutuhkan root.

**Sudah mengikuti edisi lama panduan ini?** Jangan menimpa `~/bin/oc-app-server` atau boot hook yang sudah ada dengan blok di bawah. Backup file-file itu dan data server lama dahulu, lalu rencanakan pergantian secara sengaja dengan server lama dihentikan. Edisi ini memakai direktori data dan file password berbeda; sesi/password lama tidak otomatis muncul di sana.

### 2.1 Siapkan Termux

Install [Termux dari F-Droid](https://f-droid.org/packages/com.termux/) atau [rilis GitHub Termux](https://github.com/termux/termux-app/releases). Add-on harus memiliki signature kompatibel; memakai sumber distribusi yang sama menghindari konflik signature. Siapkan beberapa GB ruang kosong. Lingkungan awal terpasang memakai sekitar 1,7 GB; ukuran download berbeda dari ukuran instalasi.

**Di Termux:**

```bash
pkg update
pkg install -y proot-distro curl procps
mkdir -p "$HOME/bin" "$HOME/.local/share/opencode-mobile"
proot-distro install ubuntu
```

Kalau Ubuntu sudah terpasang, **jangan dihapus**. Lanjutkan memakai container itu setelah mengecek isinya, atau gunakan container terpisah sesuai petunjuk versi `proot-distro` yang dipakai.

### 2.2 Install OpenCode di Ubuntu

**Masuk Ubuntu dari Termux:**

```bash
proot-distro login ubuntu
```

**Sekarang di dalam Ubuntu:**

```bash
apt-get update
apt-get install -y curl ca-certificates unzip git ripgrep
set -o pipefail
curl -fsSL https://opencode.ai/v2/install | bash -s -- \
  --version 2.0.27 --no-modify-path
/root/.opencode/bin/opencode --version
exit
```

Checkpoint: binary dengan path absolut itu harus melaporkan **2.0.27**. Kalau install gagal, berhenti di sini dan baca error-nya. Pakai installer **`/v2/install`** untuk setup V2 ini, bukan installer V1. Path eksplisit mencegah binary Termux lama tidak sengaja terpanggil lewat PATH bawaan.

### 2.3 Buat password privat yang tetap

**Kembali di Termux:**

```bash
umask 077
PASSWORD_FILE="$HOME/.local/share/opencode-mobile/server-password"
if [ ! -s "$PASSWORD_FILE" ]; then
  head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$PASSWORD_FILE"
fi
chmod 600 "$PASSWORD_FILE"
```

Password yang sudah ada tidak dibuat ulang. Simpan secara privat. Username server yang diuji ini adalah `opencode`.

### 2.4 Buat launcher serve

**Tempel seluruh blok di Termux.** Blok ini membuat file; tidak perlu membuka editor teks.

```bash
cat > "$HOME/bin/oc-app-server" <<'SCRIPT'
#!/data/data/com.termux/files/usr/bin/bash
set -eu
BASE="$HOME/.local/share/opencode-mobile"
mkdir -p "$BASE/data" "$BASE/config" "$BASE/state"
if [ ! -s "$BASE/server-password" ]; then
  echo 'Missing server-password. Complete setup step 2.3 first.' >&2
  exit 1
fi
exec proot-distro login --bind "$BASE:/oc-mobile" \
  --bind "$HOME:/termux-home" ubuntu -- env -i \
  HOME=/root TERM=xterm-256color \
  PATH=/root/.opencode/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  XDG_DATA_HOME=/oc-mobile/data \
  XDG_CONFIG_HOME=/oc-mobile/config \
  XDG_STATE_HOME=/oc-mobile/state \
  OPENCODE_SERVER_PASSWORD="$(cat "$BASE/server-password")" \
  bash -lc 'cd /termux-home && exec /root/.opencode/bin/opencode serve --hostname 127.0.0.1 --port 4096'
SCRIPT
chmod 700 "$HOME/bin/oc-app-server"
```

Setup ini sengaja memakai **data baru yang terpisah**. Database native lama dan database OpenCode Ubuntu yang sudah ada tidak disentuh. Data/config/state berada di `~/.local/share/opencode-mobile/` milik Termux, di-bind eksplisit menjadi `/oc-mobile` di Ubuntu. Project di home Termux tersedia sebagai `/termux-home`. Tool berjalan di **Linux/proot**, bukan shell native Termux.

### 2.5 Start pertama: biarkan error terlihat

**Di Termux:**

```bash
"$HOME/bin/oc-app-server"
```

Biarkan terminal ini berjalan. Harapannya muncul pesan listening di `http://127.0.0.1:4096`. Kalau port terpakai, periksa server yang sudah ada, jangan menyalakan satu lagi. Kalau `--bind` ditolak, cek `proot-distro login --help`; jangan diam-diam melewati penyimpanan persisten.

**Buka sesi Termux lain**, lalu verifikasi:

```bash
curl -sS --connect-timeout 3 --max-time 10 \
  --user "opencode:$(cat "$HOME/.local/share/opencode-mobile/server-password")" \
  http://127.0.0.1:4096/api/info
```

Checkpoint: JSON berisi `"version":"2.0.27"`. Kalau belum, baca output terminal pertama. Jangan lanjut sebelum sukses.

## 3. Sambungkan app dan uji chat sungguhan

Kalau belum terpasang, download APK dari [rilis terbaru yang diuji v0.20.0](https://github.com/beppe2880/opencode-mobile/releases/tag/v0.20.0) (v0.17.0 juga terverifikasi), lalu install di HP ini. Android mungkin meminta izin pemasangan APK dari browser/file manager. Rilis yang lebih baru dari yang diuji bisa punya kebutuhan server berbeda.

Tampilkan password secara privat di Termux:

```bash
cat "$HOME/.local/share/opencode-mobile/server-password"
echo
```

Di **OpenCode Mobile → tambah server manual**, isi:

| Field | Nilai |
|---|---|
| Server URL | `http://127.0.0.1:4096` |
| Username, jika ada | `opencode` |
| Password | Nilai yang ditampilkan tadi—bukan password GitHub atau provider AI |

Jangan tambahkan `/api/info` atau `/api` ke URL app. Pilih opsi password/manual, bukan opsi kode pairing sekali pakai. Scan QR tidak diperlukan untuk alur satu HP ini.

1. Simpan, lalu tunggu daftar sesi. Daftar kosong **normal untuk direktori data baru ini**.
2. Buat sesi; pilih model yang tersedia. Kalau membutuhkan login/billing, konfigurasi provider itu secara terpisah. Ketersediaan model gratis bisa berubah.
3. Kirim prompt aman, misalnya **“Balas OK saja; jangan jalankan tool.”**
4. Pastikan respons masuk dan pembaruan live bekerja.

**Berhasil berarti chat bekerja, bukan cuma label Connected.** Error kuota, login provider, atau billing tidak otomatis berarti koneksi server gagal.

## 4. Agar tetap hidup: background dan reboot

### Pasang helper (disarankan)

[`scripts/oc-ctl.sh`](scripts/oc-ctl.sh) mengelola server lewat `start`, `stop`, `restart`, `status`, `logs [N]`, dan `doctor`. Di Termux:

```bash
curl -fsSL https://raw.githubusercontent.com/baliboyish/opencode-mobile-termux-tutorial/main/scripts/oc-ctl.sh \
  -o "$HOME/bin/oc-ctl"
chmod 700 "$HOME/bin/oc-ctl"
"$HOME/bin/oc-ctl" docto
```

- `stop` menunggu sampai server benar-benar berhenti dan melepas wake lock; `restart` gagal dengan pesan jelas kalau proses lama tidak mau berhenti.
- `server.log` dirotasi di atas sekitar 5 MB. Password diberikan ke curl lewat stdin sehingga tidak muncul di `ps`.
- Override opsional (`PORT`, `PASSWORD_FILE`, `LOG_FILE`, `LAUNCHER`) ditaruh di `~/.config/oc-ctl.conf` (sintaks shell). Berguna kalau setup lamamu memakai path berbeda.

### Start background dan stop tanpa helpe

Sesudah uji foreground, tekan **Ctrl+C pada terminal server itu** untuk menghentikan server foreground. Lalu di Termux:

```bash
termux-wake-lock
nohup "$HOME/bin/oc-app-server" \
  >> "$HOME/.local/share/opencode-mobile/server.log" 2>&1 &
```

Jalankan **sekali**, bukan berulang saat menunggu startup. Verifikasi memakai curl berautentikasi dari langkah 2.5; ulangi setelah beberapa detik kalau masih startup. Kalau gagal, baca log:

```bash
tail -n 40 "$HOME/.local/share/opencode-mobile/server.log"
```

Untuk menghentikan **hanya perintah server manual yang dipakai panduan ini**:

```bash
if pkill -f '[o]pencode serve --hostname 127[.]0[.]0[.]1 --port 4096'; then
  echo 'Stop signal sent; check that the server is no longer reachable.'
else
  echo 'No matching process found; nothing stopped.'
fi
```

Pola ini bergantung pada perintah launcher yang tidak berubah. Bukan perintah umum untuk menghentikan semua instalasi OpenCode. Verifikasi setelahnya; jangan dipakai untuk diagnosis server yang sebenarnya sehat.

Kamu boleh meninggalkan layar app atau Termux: yang penting **server background**, bukan TUI yang terbuka. Force-stop Termux mematikan prosesnya. Swipe dari recents bisa mematikannya, tergantung ROM. Menutup TUI lain berbeda dari Ctrl+C pada proses `serve` foreground.

### Auto-start saat membuka Termux (opsional, tanpa Termux:Boot)

Kalau tidak ingin memasang Termux:Boot, kamu bisa membuat server otomatis menyala setiap kali Termux dibuka dengan menambahkan blok ini ke `~/.bashrc`. Blok ini memakai `oc-ctl start` yang mengecek apakah server sudah berjalan, sehingga membuka tab Termux tambahan tidak akan membuat proses ganda.

**Di Termux** (butuh helper yang dipasang di atas):

```bash
cat >> "$HOME/.bashrc" <<'EOF'

# Auto-start OpenCode Mobile server saat membuka Termux (jika belum berjalan)
if [[ $- == *i* ]] && [ -x "$HOME/bin/oc-ctl" ]; then
  # pgrep -x sshd >/dev/null 2>&1 || sshd   # hapus tanda # kalau memakai bagian 8
  "$HOME/bin/oc-ctl" start >/dev/null 2>&1 || echo "[oc-ctl] auto-start gagal; jalankan: ~/bin/oc-ctl logs"
fi
EOF
```

Setelah restart HP, cukup buka Termux sekali dan server otomatis menyala di background.

### Battery settings dan Termux:Boot opsional

- Atur **Settings → Apps → Termux → Battery → Unrestricted / izinkan aktivitas background** (nama berbeda per produsen).
- Wake lock membantu mencegah gangguan karena sleep; bukan jaminan Android tidak pernah membunuh proses dan bisa menambah konsumsi baterai.
- Untuk startup saat boot, install [Termux:Boot](https://f-droid.org/packages/com.termux.boot/) dari sumber kompatibel lalu **buka sekali**.

**Di Termux:**

```bash
mkdir -p "$HOME/.termux/boot"
cat > "$HOME/.termux/boot/oc-app-server" <<'SCRIPT'
#!/data/data/com.termux/files/usr/bin/sh
# pgrep -x sshd >/dev/null 2>&1 || sshd   # hapus tanda # kalau memakai bagian 8
"$HOME/bin/oc-ctl" start
SCRIPT
chmod 700 "$HOME/.termux/boot/oc-app-server"
```

Reboot, unlock HP, tunggu, lalu cek API dan chat. Sebagian ROM perlu izin auto-launch tambahan atau membuka Termux sekali. **Membuka Termux saja bukan jaminan universal bahwa hook berjalan.** Kalau gagal startup, periksa log dan jalankan perintah background manual setelah memastikan belum ada server hidup.

## 5. Reconnecting dan masalah lain

| Gejala | Yang diperiksa | Langkah berikutnya |
|---|---|---|
| “Not found on the server” | `/api/info` berautentikasi, versi server/base URL sebenarnya | Gunakan server yang dimaksud; pakai pasangan versi teruji bila API native tidak kompatibel. |
| Timeout, refused, atau curl `000` | URL/port sebenarnya, output foreground atau `server.log` | Perbaiki error startup yang muncul; start sekali bila mati. |
| `401` dengan kredensial | File password versus password tersimpan di app | Koreksi kredensial app. 401 tanpa kredensial memang diharapkan. |
| Reconnecting; API berautentikasi juga gagal | Proses, log, pengaturan baterai | Selesaikan kegagalan server/startup dahulu. |
| Reconnecting; `/api/info` berautentikasi sukses | Kredensial/versi app, koneksi event live, perubahan VPN/proxy | Buka ulang app dan coba lagi; kumpulkan error app dan log server jika berlanjut. API terjangkau belum menguji SSE/WebSocket. |
| `container 'ubuntu' is not installed` | `proot-distro list`; cek nama container dan penyimpanan | Container hilang/tidak dikenali. Telusuri sebelum reinstall. Reboot normal tidak semestinya menghapusnya. |
| Chat gagal tetapi app tetap connected | Pesan error provider/model | Perbaiki auth, ketersediaan, kuota atau billing provider—bukan reinstall Ubuntu. |
| Sesi lama tidak ada | Data terpisah atau server salah | Data baru memang disengaja. Jangan menimpa DB-nya; lihat bagian 6. |
| Port sudah terpakai | Server foreground/background yang sudah hidup | Verifikasi server itu. Jangan terus menyalakan proses baru. |

Kalau Ubuntu benar-benar harus dibuat ulang, backup data eksternal dahulu, install ulang Ubuntu/OpenCode, lalu gunakan kembali launcher dan password. **Jangan hapus `~/.local/share/opencode-mobile`.** Penyimpanan ini bertahan saat container dihapus, tetapi tidak saat data app Termux dihapus/uninstall atau HP hilang; tetap simpan backup terpisah. Jangan downgrade server memakai database yang sudah dimigrasi versi lebih baru.

Untuk issue, sertakan: versi app, versi server, versi HP/Android, error persis, URL **tanpa rahasia**, status HTTP berautentikasi, dan potongan log yang disensor. Jangan unggah file password, header Authorization, token, atau database lengkap.

## 6. Opsional: sesi lama dan backup

**Buat chat baru berhasil dahulu. Migrasi tidak diperlukan untuk connect.**

Build native lama di kasus kami memakai `opencode-android-termux.db`, bukan `opencode.db`. Nama/path DB berbeda menurut build dan channel. Pastikan sumber yang benar; jangan otomatis memilih `*.db` pertama. CLI lebih baru mungkin mendukung `opencode debug paths db`; cek help versi terpasang.

Sebelum migrasi:

1. Kenali versi serta path DB sumber dan tujuan.
2. Backup sumber memakai `.backup` SQLite (online-safe) atau export yang didukung. **Jangan** menyalin `.db` yang sedang aktif sambil mengabaikan WAL-nya.
3. Pastikan sumber ada **sebelum** membuka dengan sqlite3: jika tidak, sqlite3 membuat file kosong.
4. Stop server tujuan; backup data, config, dan state yang sudah ada. Jangan menghapus DB/WAL atau menimpa sesi baru.
5. Periksa dukungan migrasi antarversi, idealnya pada salinan percobaan. Verifikasi jumlah sesi dan chat setelahnya. Jangan anggap binary lama bisa membaca DB baru.

Contoh backup sumber, **hanya setelah path terverifikasi**, di Termux (`pkg install sqlite` jika diperlukan):

```bash
SRC="$HOME/.local/share/opencode/opencode-android-termux.db"
if [ -f "$SRC" ]; then
  BACKUP="$HOME/native-opencode-$(date +%Y%m%d-%H%M%S).db"
  sqlite3 "$SRC" ".backup '$BACKUP'"
  sqlite3 -readonly "$BACKUP" 'PRAGMA integrity_check;'
else
  echo 'Source DB not found. Stop and locate the real database.'
fi
```

Ini contoh backup, **bukan import otomatis atau jaminan kompatibilitas**. DB kosong yang valid juga bisa lolos integrity check; periksa pula sesi yang diharapkan memakai schema/export versi sumber.

## 7. Keamanan dan scope

- Bind server HP ke **127.0.0.1**, bukan `0.0.0.0`; jangan forward port-nya ke internet.
- Loopback bukan isolasi antar-app: app lokal lain mungkin bisa mengakses listener. Tetap aktifkan autentikasi.
- Jaga file password. Untuk rotasi, stop server, ganti file secara sengaja dengan rahasia acak baru, restart, lalu update app.
- Proot adalah lapisan kompatibilitas, **bukan sandbox keamanan**. Agent bisa mengakses file yang diekspos lewat bind; review izin tool.
- Bantuan AI opsional. Minta **diagnosis dahulu**, penjelasan perintah, dan persetujuan sebelum migrasi data atau mengganti container. Prompt agent bukan installer yang dijamin sukses.
- Kalau mengaktifkan SSH ([bagian 8](#8-opsional-kontrol-termux-dari-laptop-lewat-tailscale-ssh)), pakai autentikasi key saja dan biarkan hanya bisa dijangkau lewat Tailscale.
- Setup *server OpenCode* di PC/Windows/Tailscale di luar scope panduan satu HP ini. Lihat [panduan koneksi upstream app](https://github.com/beppe2880/opencode-mobile#connect-in-two-steps) untuk server remote.

## 8. Opsional: kontrol Termux dari laptop lewat Tailscale (SSH)

Ini memungkinkan kamu (atau tool di laptop) menjalankan perintah di Termux dari jauh, misalnya `oc-ctl status`. SSH server bawaan Tailscale tidak tersedia di Android, jadi pakai OpenSSH di Termux pada port **8022**. Kedua perangkat harus login ke tailnet yang sama.

**Di HP (Termux):**

```bash
pkg install -y openssh
passwd      # password sementara, hanya untuk menyalin key sekali
sshd        # mendengarkan di port 8022
```

**Di laptop:** buat key dan entri config SSH. Pakai IP Tailscale HP (`tailscale status`) atau nama MagicDNS-nya. Termux mengabaikan username SSH.

```bash
ssh-keygen -t ed25519 -f ~/.ssh/termux_ed25519
```

```text
# ~/.ssh/config
Host termux
    HostName <ip-tailscale-hp-atau-nama>
    Port 8022
    User termux
    IdentityFile ~/.ssh/termux_ed25519
    ServerAliveInterval 30
```

Salin public key (meminta password sementara satu kali):

```powershell
# Windows PowerShell
type $env:USERPROFILE\.ssh\termux_ed25519.pub | ssh termux "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

```bash
# Linux/macOS
ssh-copy-id -i ~/.ssh/termux_ed25519.pub -p 8022 termux@<ip-tailscale-hp-atau-nama>
```

Tes: `ssh termux "uname -a; ~/bin/oc-ctl status"`.

**Perketat (matikan login password)** setelah login key berhasil. Di Termux:

```bash
mkdir -p "$PREFIX/etc/ssh/sshd_config.d"
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPubkeyAuthentication yes\n' \
  > "$PREFIX/etc/ssh/sshd_config.d/10-key-only.conf"
sshd -t && { pkill -x sshd; sshd; }
```

Buka sesi SSH **baru** untuk memastikan login key masih berhasil sebelum menutup sesi yang sedang berjalan. Untuk membatalkan, hapus file itu lalu restart `sshd`.

**Auto-start sshd:** hapus tanda `#` pada baris `sshd` di snippet `~/.bashrc` dan Termux:Boot pada [bagian 4](#4-agar-tetap-hidup-background-dan-reboot). HP dan Termux harus tetap aktif (baterai diatur Unrestricted), kalau tidak koneksi putus.

**Cabut akses:** hapus baris key itu dari `~/.ssh/authorized_keys` di HP, atau jalankan `pkill -x sshd`.

Referensi: [troubleshooting OpenCode V2](https://opencode.ai/v2/docs/troubleshooting), [CLI V2](https://opencode.ai/v2/docs/cli), [OpenCode Mobile](https://github.com/beppe2880/opencode-mobile), [proot-distro](https://github.com/termux/proot-distro).
