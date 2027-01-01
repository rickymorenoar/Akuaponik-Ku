# CLAUDE.md: Akuaponik Ku

Aplikasi Android (APK) untuk memantau dan mengendalikan akuaponik: hidroponik di atas, kolam ikan di bawah, pemberi makan otomatis, daya dari panel surya. Alat punya pembersih saringan otomatis. Dipakai untuk memelihara ikan sehari-hari. Satu aplikasi bisa mengelola banyak alat (ESP32), masing-masing untuk satu instalasi.

Nama aplikasi: **Akuaponik Ku**. Untuk semua jenis ikan air tawar, jadi jangan menyebut satu jenis ikan di teks aplikasi. Jadwal pakan dan batas sensor diatur per alat karena tiap ikan berbeda.

## Cara kerja dengan saya
- Jawab dalam Bahasa Indonesia yang santai dan jelas.
- Kerjakan satu fitur sampai jalan sebelum pindah ke fitur berikutnya.
- Sebelum menambah dependency baru, sebutkan alasannya.
- Cek dokumentasi resmi untuk versi terbaru. Jangan menebak nama API.
- Jangan bilang "sudah selesai" sebelum analyze, test, dan build lolos.
- Jelaskan singkat cara kerja kode yang dibuat. Saya harus paham supaya bisa merawatnya sendiri.
- Kalau sesuatu belum bisa dicoba di hardware, bilang terus terang.

## Urutan pengerjaan
1. Firmware lokal: pompa, pakan, pembersih saringan, pengaman. Tanpa internet.
2. API dan database, diuji dengan skrip alat tiruan.
3. Aplikasi untuk satu alat.
4. Banyak alat, riwayat, log, dan tidur jarak jauh.

## Struktur repo
```
mobile/     Flutter (Android)
web/        Next.js (App Router, TypeScript), hanya untuk API backend
firmware/   ESP32 (PlatformIO, framework Arduino)
docs/       kontrak API dan diagram kabel
```

## Arsitektur
```
ESP32  --HTTPS-->  Next.js API  <--HTTPS--  Flutter
                        |
                    TiDB
```
- ESP32 dan aplikasi tidak bicara langsung. Semua lewat API.
- Pakai REST dengan polling. ESP32 kirim data tiap 30 detik dan ambil perintah tiap 5 detik. Aplikasi refresh tiap 10 detik saat terbuka.
- Jangan pakai WebSocket atau MQTT kecuali diminta.

## Stack
| Bagian | Pilihan |
|---|---|
| State Flutter | Riverpod |
| Navigasi | go_router |
| HTTP | dio |
| Simpan token | flutter_secure_storage |
| Grafik | fl_chart |
| Backend | Next.js Route Handlers |
| Database | TiDB Cloud + Drizzle ORM (MySQL) |
| Validasi | zod |

## TiDB
- Database memakai TiDB Cloud (kompatibel MySQL) dengan Drizzle dialect MySQL. Tidak memakai Supabase atau PostgreSQL sama sekali.
- Aplikasi dan ESP32 tidak mengakses database langsung, semua lewat API.
- Connection string di `web/.env`, koneksi wajib TLS. Sediakan `.env.example` tanpa nilai asli.
- Data sensor dan log lebih dari 30 hari dihapus otomatis. Cek dokumentasi TiDB untuk fitur TTL.
- Cek dokumentasi resmi TiDB dan Drizzle untuk driver yang disarankan.

## Akun dan login
- Setiap orang daftar dan masuk dengan email dan password. Layar: Masuk dan Daftar akun, muncul setelah animasi masuk kalau belum ada sesi.
- Login dibuat sendiri di API. Password disimpan sebagai hash argon2 atau bcrypt, tidak pernah teks asli.
- Access token berumur pendek dan refresh token yang bisa dicabut. Rahasia penanda token ada di `web/.env`.
- Token disimpan di flutter_secure_storage dan diperbarui otomatis. Pengguna tidak perlu login tiap buka aplikasi.
- Tersedia tombol "Keluar". Saat keluar, notifikasi akun itu dibatalkan.
- Pengguna hanya bisa melihat dan mengendalikan alat miliknya.
- Batasi percobaan daftar dan masuk. Belum ada konfirmasi email dan lupa password di versi 1.

## Banyak alat dan pairing
- Saat pertama menyala, ESP32 membuat tiga nilai acak dan menyimpannya di NVS: `deviceId`, `deviceKey` (rahasia, tidak pernah ditampilkan), dan `pairingCode` (8 karakter).
- ESP32 mendaftar lewat `POST /api/device/register`. Server menyimpan hash dari key dan kode. `deviceId` yang sudah terdaftar tidak boleh ditimpa dengan key lain.
- Kode pairing tampil di LCD (atau Serial Monitor jika tanpa LCD). Pengguna mengetiknya di aplikasi lalu memberi nama alat, misalnya "Kolam Teras".
- Kode hanya bisa dipakai sekali. Alat yang sudah punya pemilik menolak klaim baru.
- Tahan tombol reset 5 detik untuk membuat kode baru. Kepemilikan lama dilepas saat ESP32 mendaftar ulang dengan `deviceKey` yang sama.
- Batasi percobaan pada endpoint register dan claim.
- Data, perintah, jadwal, dan pengaturan selalu terikat ke satu `deviceId`. Server wajib cek alat itu milik pengguna yang login.

## Wi-Fi
- Wi-Fi diatur lewat portal dari ESP32 (library WiFiManager), tidak ditulis di kode.
- ESP32 menyambung ulang otomatis. Anggap koneksi bisa putus kapan saja.

## Yang dikontrol dan dipantau
| Kontrol | Komponen |
|---|---|
| Pompa sirkulasi nyala/mati | relay + pompa 12V |
| Beri makan manual dan terjadwal | servo + RTC |
| Bersihkan saringan, otomatis dan manual | motor DC gear + driver + 2 limit switch |
| Tidurkan alat | deep sleep ESP32 |
| Buang air (opsional, setelah versi 1) | relay + solenoid valve |

Pantau: suhu air (DS18B20), kekeruhan, level air (float switch). DHT22 untuk udara bersifat opsional.

Aerator menyala terus dan tidak ikut mati saat alat tidur.

## Pembersih saringan
- Mulai jika kekeruhan melewati batas selama beberapa detik berturut-turut, bukan dari satu pembacaan.
- Sikat bergerak dari satu limit switch ke limit switch lain, lalu kembali.
- Jika limit switch tidak tercapai dalam batas waktu, matikan motor, catat log danger, dan jangan coba lagi sampai dicek.
- Beri jeda minimum antar pembersihan.
- Turbidity sensor memberi nilai relatif. Kalibrasi dengan air jernih dan air keruh, jangan tampilkan sebagai NTU tanpa kalibrasi.


## Tidur jarak jauh
- Perintah `sleep` dengan pilihan durasi 5, 15, 30, atau 60 menit. Maksimum 60 menit.
- Saat deep sleep, ESP32 tidak menerima perintah. Alat hanya bangun oleh timer atau tombol reset fisik. Tidak ada tombol "Bangunkan" di aplikasi.
- Jangan tidur saat pembersih saringan sedang bergerak atau level air kosong.
- Sebelum tidur: matikan pompa dan kunci pin relay dalam keadaan mati (gpio hold), kirim ack berisi waktu bangun, lalu tidur.
- Jika jadwal makan jatuh di dalam durasi tidur, ESP32 bangun lebih awal untuk memberi makan.
- Aplikasi meminta konfirmasi dengan menyebut bahwa pompa dan sensor berhenti, lalu menampilkan "Tidur sampai 22.10". Status ini bukan "offline".
- Jika tidak bangun 2 menit setelah waktunya, catat log warning.

## Log kejadian
Tiap log: `id`, `deviceId`, `level`, `code`, `message`, `createdAt`.

| Level | Arti | Contoh |
|---|---|---|
| danger | harus segera ditangani | air habis, suhu air melewati batas bahaya, pakan gagal |
| warning | perlu dicek | air keruh, sensor tidak terbaca, alat offline |
| safe | normal atau sudah pulih | air kembali penuh, pakan berhasil, alat online lagi |

- ESP32 mencatat kejadian saat keadaan berubah, bukan di setiap pembacaan.
- Saat offline, ESP32 menyimpan hingga 50 log terakhir dan mengirimnya setelah tersambung. `id` mencegah log dobel. Waktu diambil dari RTC.
- Log "alat offline" dibuat oleh server, karena ESP32 yang putus tidak bisa melapor.
- Aplikasi: layar log gabungan semua alat, tiap baris menampilkan nama alat, level, pesan, dan waktu. Bisa difilter per alat dan per level.
- Level selalu ditulis dengan teks dan ikon, tidak hanya warna.
- Batas suhu dan kekeruhan untuk warning dan danger bisa diatur per alat.
- Server menghapus log lebih dari 30 hari.

## Fitur versi 1 (urut pengerjaan)
0. Daftar akun, login, daftar alat, tambah alat dengan kode, ganti nama, hapus alat.
1. Dashboard per alat: suhu air, kekeruhan, level air, status pompa, waktu data terakhir.
2. Tombol nyala/mati pompa dan tombol bersihkan saringan.
3. Beri makan manual dan jadwal makan.
4. Riwayat suhu dan kekeruhan (24 jam dan 7 hari).
5. Pengaturan batas suhu dan kekeruhan, plus peringatan di dalam aplikasi.
6. Log kejadian per alat.
7. Tidurkan alat dari jarak jauh.

Notifikasi jadwal pakan lokal di HP masuk versi 1 (lihat bagian Notifikasi).

Di luar versi 1: push notification dari server, berbagi satu alat ke beberapa pengguna, buang air otomatis.

## Kontrak API
| Method | Path | Dipakai oleh |
|---|---|---|
| POST | /api/auth/register | Aplikasi |
| POST | /api/auth/login | Aplikasi |
| POST | /api/auth/refresh | Aplikasi |
| POST | /api/device/register | ESP32 |
| POST | /api/device/readings | ESP32 |
| GET | /api/device/commands | ESP32 |
| POST | /api/device/commands/:id/ack | ESP32 |
| GET | /api/device/config | ESP32 |
| GET | /api/devices | Aplikasi |
| POST | /api/devices/claim | Aplikasi |
| PATCH, DELETE | /api/devices/:deviceId | Aplikasi |
| GET | /api/devices/:deviceId/status | Aplikasi |
| GET | /api/devices/:deviceId/readings?range=24h atau 7d | Aplikasi |
| POST | /api/devices/:deviceId/commands | Aplikasi |
| GET, PUT | /api/devices/:deviceId/schedules | Aplikasi |
| GET, PUT | /api/devices/:deviceId/settings | Aplikasi |
| POST | /api/device/logs | ESP32 |
| GET | /api/logs?deviceId=&level= | Aplikasi |

- ESP32 wajib memverifikasi sertifikat HTTPS. Jangan pakai `setInsecure()`.
- ESP32 memakai header `X-Device-Id` dan `X-Device-Key`. Jadwal dan batas diambil lewat `/api/device/config`. Aplikasi memakai `Authorization: Bearer <token>` (lihat Akun dan login).
- Semua input divalidasi dengan zod. Format error: `{ "error": { "code", "message" } }`.
- Waktu disimpan dalam UTC, ditampilkan dalam WIB.

## Aturan keselamatan (wajib)
- Logika penting ada di ESP32 dan tetap jalan saat Wi-Fi atau server mati: jadwal makan (RTC DS3231), pembersih saringan, dan pompa mati otomatis saat air habis.
- Jika RTC belum dipasang, pakai NTP. Selama waktu belum valid, jangan jalankan jadwal dan catat warning.
- Simpan id perintah terakhir dan waktu makan terakhir di NVS, supaya restart tidak bikin pakan dobel.
- Saat baru menyala, semua relay dan motor dalam keadaan mati sebelum sensor terbaca.
- Float switch diberi debounce supaya pompa tidak nyala-mati berulang.
- Setiap perintah punya `id` dan `expiresAt`. Perintah kedaluwarsa dibuang, perintah dengan id sama tidak dijalankan dua kali. Ikan tidak boleh diberi makan dobel.
- Batasi jumlah pemberian makan manual per hari di server dan di ESP32.
- Aplikasi menampilkan "Menunggu alat" sampai ada ack. Jangan menampilkan sukses palsu.
- Data lebih tua dari 2 menit ditandai "Alat offline".
- Secret hanya di `.env` atau `secrets.h`, keduanya masuk `.gitignore`.

## Catatan hardware
- Sediakan saklar fisik untuk mematikan alat dengan aman.
- Pin ESP32 bekerja di 3,3V. Output turbidity sensor 5V harus lewat pembagi tegangan.
- Servo diberi daya dari step-down 5V, bukan dari pin ESP32. Ground disatukan.
- Pasang sekring di kabel positif dekat baterai. Box elektronik di atas permukaan air.
- Tombol pairing memakai GPIO sendiri. Tombol EN hanya untuk restart atau membangunkan alat.
- Pastikan modul relay bisa dipicu sinyal 3,3V.
- Banyak solenoid valve butuh tekanan air minimum. Cek spesifikasi sebelum dipakai di wadah yang mengandalkan gravitasi.

## Navigasi
Pakai go_router dengan `StatefulShellRoute`. Navigasi selalu di bawah (bottom navbar). Kedua navbar berlatar biru `current`, ikon dan label putih, menu aktif diberi penanda berlatar putih dengan ikon `current`.

Navbar utama, 4 menu:

| Menu | Route | Isi |
|---|---|---|
| Dashboard | / | pengenalan aplikasi, ringkasan alat, pembuat |
| Alat | /alat | daftar alat dan tambah alat |
| Log | /log | log semua alat, filter per alat dan level |
| Panduan | /panduan | alat dan bahan, cara rakit, cara pakai |

Di halaman satu alat, navbar utama diganti navbar alat: Beranda (`/alat/:deviceId`), Kontrol (`/alat/:deviceId/kontrol`), Grafik (`/alat/:deviceId/grafik`), Log (`/alat/:deviceId/log`). Ada tombol kembali, dan nama alat bisa diketuk untuk pindah alat.

Tidak boleh ada tombol atau menu debug di layar. Keadaan memuat, kosong, dan gagal diuji lewat widget test.

## Halaman Dashboard
Orang yang baru pertama membuka harus langsung paham ini aplikasi apa. Urutan dari atas:
1. Judul besar "Akuaponik Ku" dan satu kalimat: "Pelihara ikan dan tanam sayur dalam satu alat, pantau dan urus dari HP."
2. "Apa itu akuaponik?": "Air kolam ikan dipompa ke saringan lalu ke tanaman. Kotoran ikan diubah bakteri jadi pupuk, tanaman menyerapnya, lalu air kembali ke kolam."
3. Gambar alur sederhana dibuat dengan widget Flutter: Ikan, Saringan, Tanaman, kembali ke Ikan.
4. "Yang bisa kamu lakukan": cek suhu, kekeruhan, dan air; beri makan dan atur jadwal; nyalakan pompa; bersihkan saringan; terima pengingat dan peringatan.
5. Ringkasan alat: jumlah alat dan yang perlu dicek, diketuk ke menu Alat.
6. Pembuat: Ricky Moreno.

## Halaman Panduan
Tiga bagian, ditulis santai dan berurutan. Jangan menambah komponen atau langkah yang tidak ada di sini.

**Alat dan bahan:** tampil per kelompok, satu barang satu baris, jumlah atau keterangan ditulis lebih kecil di bawah nama. Jangan digabung jadi paragraf.

| Kelompok | Barang |
|---|---|
| Daya | panel surya, SCC, baterai 12V, step-down 5V, sekring, saklar |
| Kendali | ESP32, relay 2 channel, LCD 16x2 I2C, level shifter, RTC DS3231, box, cable gland, kabel |
| Sensor | DS18B20 dan resistor 4,7 kOhm, float switch, turbidity sensor dan pembagi tegangan, 2 limit switch |
| Penggerak | pompa celup 12V, aerator 12V, servo, motor DC gear, driver motor |
| Wadah dan tanaman | wadah ikan (minimal sekitar 100 liter), wadah tanaman, selang, saringan, media biofilter, netpot, media tanam, bibit, pakan |

**Cara rakit:**
1. Susun wadah: ikan di bawah, tanaman di atas, saringan di samping.
2. Pasang pompa, selang, saringan, dan biofilter, lalu cek bocor tanpa listrik.
3. Pasang pembersih saringan, limit switch, dan wadah pakan dengan servo.
4. Setel step-down ke 5V sebelum disambung ke komponen.
5. Rangkai elektronik di dalam box di atas permukaan air, sekring di kabel positif dekat baterai, semua ground disatukan.
6. Tes satu per satu sebelum ikan dimasukkan.
7. Jalankan beberapa minggu supaya bakteri biofilter tumbuh, tambah ikan sedikit demi sedikit.

**Cara pakai:**
1. Nyalakan alat.
2. Atur Wi-Fi lewat portal ESP32.
3. Tambah alat di aplikasi dengan kode pairing.
4. Atur jadwal pakan dan batas sensor.
5. Cek log setiap hari.
6. Bersihkan sensor serta cek sekring dan kabel secara berkala.

Tata letak: tiga bagian bisa dibuka dan ditutup dengan animasi halus. Judul bagian rata dengan isinya, margin 24, jarak antar baris 12, teks rata kiri.

## Desain: laut, biru muda dan putih

Elegan tapi santai: banyak ruang kosong, sedikit elemen, bahasa sehari-hari.

Suasananya air jernih di perairan dangkal: terang, tenang, mudah dibaca di bawah sinar matahari. Mode terang saja untuk versi 1.

### Warna
| Token | Hex | Pakai untuk |
|---|---|---|
| foam | #FFFFFF | latar utama |
| shallow | #EEF8FD | latar bagian |
| lagoon | #7CC4E8 | tombol utama, isi grafik, indikator air |
| current | #17648F | link, ikon aktif, garis grafik |
| deep | #0B2A3F | teks utama |
| muted | #4F6B7D | teks pendukung |
| coral | #B93A32 | danger |
| sand | #8A5A00 | warning |
| leaf | #1F7A52 | safe |

- Teks di atas lagoon memakai deep, bukan putih (putih tidak terbaca).
- Semua warna didefinisikan di `lib/theme/`. Dilarang menulis hex di widget.

### Tipografi dan bentuk
- Satu font: Plus Jakarta Sans, disimpan sebagai asset.
- Angka sensor besar dengan tabular figures. Satuan lebih kecil.
- Skala jarak: 4, 8, 12, 16, 24, 32.
- Radius: 8 untuk tombol dan input, 12 untuk panel.
- Pemisah memakai garis tipis atau perbedaan latar, bukan bayangan.

### Ukuran teks
| Pakai untuk | Ukuran / tebal |
|---|---|
| Angka utama (suhu) | 56 / 600 |
| Judul layar | 24 / 700 |
| Judul bagian | 16 / 600 |
| Isi | 14 / 400 |
| Keterangan | 12 / 500 |

### Susunan dashboard
Dari atas: nama alat dan status, peringatan (hanya jika ada), panel air sebagai fokus utama, ringkasan pompa dan saringan, tombol "Beri makan" di atas navbar. Margin layar 24, jarak antar bagian 32.

### Gaya bahasa
Santai, pendek, jelas. Tanpa "lu/gue" dan tanpa bercanda pada pesan bahaya.

| Keadaan | Teks |
|---|---|
| Daftar kosong | Belum ada alat. Tambah pakai kode di layar alat. |
| Menunggu ack | Menunggu alat... |
| Pakan berhasil | Ikan sudah diberi makan. |
| Air habis | Air habis. Pompa dimatikan, cek kolam. |
| Offline | Alat tidak tersambung sejak 09.40. |

### Gerak
Transisi 150 sampai 250 ms dan hanya saat ada perubahan keadaan atau pindah menu (fade pendek). Animasi masuk dikecualikan. Tanpa efek memantul.

### Animasi masuk
Tampil setiap aplikasi dibuka dari keadaan tertutup (cold start), termasuk dari ketukan notifikasi. Tidak diulang saat hanya kembali dari latar belakang.

Urutannya:
1. Layar loading: latar putih, nama "Akuaponik Ku", dan teks "Ketuk untuk masuk". Tanpa indikator muter. Teks tidak boleh bergaris bawah (bungkus dengan Material atau Scaffold). Belum ada air. Layar ini menunggu sampai diketuk.
2. Setelah diketuk: air bergelombang dua lapis naik dari bawah sampai memenuhi layar, nama aplikasi terlihat di atas air (sekitar 1,2 detik).
3. Air surut ke bawah membuka halaman tujuan (sekitar 700 ms). Ketukan tambahan diabaikan.

- Dibuat dengan animasi bawaan Flutter, tanpa dependency baru.
- Jika animasi sistem dimatikan, setelah diketuk langsung masuk.
- Layar izin notifikasi tetap hanya muncul saat pertama kali.

### Daftar alat
Layar menu Alat. Di atas ada ringkasan, alat bermasalah di urutan atas, lalu tombol "Tambah alat". Tiap alat satu baris panel:
- Kiri: gambar tangki kecil yang terisi air jika penuh dan kosong jika air habis.
- Tengah: nama alat, online/offline, status air dalam teks dan ikon.
- Kanan: suhu (32 / 600).

Alat bermasalah diberi garis tepi coral dan satu kalimat saran, misalnya "Cek air kolam". Alat offline ditampilkan redup dengan waktu data terakhir.

### Hapus alat
- Lewat tombol menu di baris alat, pilih "Hapus alat".
- Tampilkan konfirmasi yang menyebut nama alat dan bahwa jadwal serta riwayatnya ikut dihapus. Tombol: "Batal" dan "Hapus alat" (coral).
- Alat baru hilang dari daftar setelah server berhasil menghapus. Di mode debug cukup hapus dari data tiruan.

### Jadwal pakan
- Ada di menu Kontrol: daftar jadwal, tombol "Tambah jadwal" (pilih jam dan jumlah porsi), dan hapus tiap jadwal.
- Jam yang sama ditolak dengan pesan yang jelas. Hapus jadwal pakai konfirmasi singkat.
- Jika belum ada jadwal, tampilkan keadaan kosong dengan tombol tambah.

### Umpan balik aksi
Berlaku untuk beri makan, pompa, bersihkan saringan, serta tambah dan hapus.
- Jangan memunculkan atau menghilangkan teks secara tiba-tiba. Pakai fade dan geser pendek, 200 sampai 300 ms.
- Saat menunggu, tombol berubah halus menjadi indikator "Menunggu alat..." dan tidak bisa ditekan dua kali.
- Setelah ada ack, tampil tanda centang lalu pesan di atas navbar yang masuk dan keluar dengan halus, sekitar 3 detik.
- Baris yang ditambah atau dihapus beranimasi, daftar tidak meloncat.
- Ukuran tata letak tidak bergeser saat pesan tampil.

### Notifikasi
- Setelah animasi masuk, saat pertama kali dibuka, tampil satu layar yang meminta izin: "Aktifkan notifikasi supaya kamu diingatkan saat jadwal pakan." Tombol: "Aktifkan notifikasi" (memunculkan dialog izin Android) dan "Nanti saja". Aplikasi tetap bisa dipakai jika ditolak.
- Kalau ditolak, sediakan cara mengaktifkannya lagi dari menu Kontrol.
- Pakai `flutter_local_notifications` (alasan: notifikasi terjadwal di HP tanpa server). Cek dokumentasi resmi untuk izin dan penjadwalan di Android, termasuk zona waktu WIB dan jadwal setelah HP restart.
- Tambah jadwal membuat notifikasi harian. Hapus jadwal atau hapus alat ikut membatalkan notifikasinya.
- Teks: "Jadwal pakan Kolam Teras, pukul 07.00. Cek aplikasi untuk memastikan." Jangan tulis "sudah diberi makan" tanpa ack dari alat.
- Notifikasi hasil pakan dari alat (berhasil atau gagal) menyusul setelah ada server dan push notification.
- Ringkasan masalah tiap 30 menit: hanya jika ada log `danger` atau `warning` yang belum pulih. Contoh: "Kolam Teras: air habis. 2 masalah perlu dicek." Ketuk membuka menu Log. Jika tidak ada masalah, jangan kirim apa-apa.
- Pemeriksaan tiap 30 menit berjalan di latar belakang dengan `workmanager` (alasan: mengambil log saat aplikasi tertutup). Waktunya bisa bergeser karena penghemat baterai.
- Sumber log adalah API. Sebelum API ada, pakai data tiruan di mode debug saja.

### Elemen khas
Satu saja: panel air di dashboard yang tingginya mengikuti level air, dengan garis permukaan bergelombang halus. Suhu dan kekeruhan ditulis di atasnya dengan kontras cukup. Float switch hanya memberi status kosong/penuh, jadi panel hanya punya keadaan itu, tanpa persentase karangan. Animasi berhenti jika pengguna mematikan animasi di sistem.

### Jangan sampai AI slop
- Tanpa gradasi ungu atau gradasi di mana-mana.
- Tanpa glassmorphism, glow, blur, dan bayangan tebal.
- Tanpa emoji sebagai ikon. Pakai satu set ikon Material Symbols.
- Tanpa grid kartu seragam berisi ikon, judul, dan angka. Susun menurut kepentingan.
- Tanpa hiasan gelembung, ikan kartun, atau ombak di setiap layar.
- Tanpa teks basa-basi seperti "Selamat datang kembali!".
- Tanpa data dummy di build release.
- Teks tombol berupa aksi jelas: "Beri makan", "Nyalakan pompa".

### Setiap layar wajib punya
Keadaan loading, kosong, error (dengan tombol coba lagi), dan offline. Target sentuh minimal 48dp.

## Struktur Flutter
```
lib/
  main.dart
  theme/
  core/          # api client, error, util
  features/
    auth/
    devices/     # daftar dan pairing alat
    dashboard/
    feeding/
    history/
    logs/
    settings/
```
Tiap fitur berisi `data/`, `providers/`, `ui/`. Widget tidak memanggil dio langsung.

## Perintah
```bash
# mobile/
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_URL=https://alamat-api
flutter build apk --release --dart-define=API_URL=https://alamat-api

# web/
npm install
npm run dev
npm run lint
npm run build
```
Sesuaikan bagian ini jika script di repo berbeda.

## Definisi selesai
- `flutter analyze` bersih dan test lolos.
- `npm run lint` dan `npm run build` lolos.
- Sudah dicoba di HP Android asli.
- Dicoba juga saat alat mati dan internet putus.
- Dicoba dengan minimal 2 alat: perintah ke satu alat tidak boleh sampai ke alat lain.