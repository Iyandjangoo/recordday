# RecordDay

**Mau Rekam Apa Hari Ini?**

Aplikasi Android perekam layar, game, video dan foto dalam satu aplikasi.
Tanpa API key, tanpa login, tanpa iklan, tanpa watermark.

- **1 Home, 1 tombol, 4 pilihan**: Foto, Rekam Video, Rekam Layar, Rekam Game.
- **Tanpa facecam / PIP**: khusus rekam layar dan game, murni gameplay.
- **Galeri + editor** untuk foto dan video.
- Bahasa Indonesia, warna Putih `#FFFFFF`, Biru `#2196F3`, Biru Tua `#1565C0`, Merah REC `#FF0000`.

## Optimasi Asus Zenfone Max Pro M2 (Snapdragon 660, 6GB RAM)

- Default **1080p 30fps, 8 Mbps**. Sengaja **bukan** 1080p 60fps agar tidak panas di SD660.
- Pilihan kualitas: 720p 30fps (6 Mbps), 1080p 30fps (8 Mbps), 720p 60fps (8 Mbps).
- Encoder hardware MediaCodec dipakai oleh kamera dan perekam layar Android.
- Mode Anti Lag untuk game: menutup proses background, animasi ringan, target bitrate 8 Mbps.

## Struktur

```
recordday/
├─ lib/
│  ├─ main.dart                 # entry point
│  ├─ app.dart                  # MaterialApp + tema
│  ├─ theme.dart                # palet & tema RecordDay
│  ├─ core/
│  │  ├─ capture_mode.dart      # 4 mode + daftar game
│  │  ├─ filters.dart          # filter kamera + proses gambar (crop & filter)
│  │  ├─ formatters.dart       # format durasi, ukuran file, tanggal
│  │  ├─ image_export.dart     # render widget jadi PNG (editor & corat-coret)
│  │  ├─ permissions.dart      # permission_handler
│  │  └─ settings.dart         # kualitas, audio, anti lag, SharedPreferences
│  ├─ models/media_item.dart
│  ├─ services/
│  │  ├─ media_library.dart    # 1 galeri foto + video, thumbnail, simpan/hapus
│  │  ├─ platform_bridge.dart  # MethodChannel ke kode Android
│  │  └─ screen_recorder.dart  # MediaProjection native + timer + simpan
│  ├─ screens/                # home, kamera, rekam layar, rekam game,
│  │                          # galeri, pemutar, editor, riwayat, pengaturan
│  └─ widgets/                # komponen UI (logo, tombol rekam, countdown, dll)
├─ android/                   # AndroidManifest, MainActivity.kt, Gradle, ikon
└─ tool/generate_icons.py     # generator ikon launcher (tanpa library luar)
```

## Cara Build

Kebutuhan: Flutter 3.50.3+ (stable), Android SDK 36, JDK 21. minSdk 24, targetSdk 36.

```bash
cd recordday
flutter pub get
flutter build apk --release
```

Hasil APK: `build/app/outputs/flutter-apk/app-release.apk`.

Untuk menjalankan langsung ke HP yang terhubung:

```bash
flutter run --release
```

Catatan: `android/local.properties` dibuat otomatis oleh Flutter saat build.
APK release memakai tanda tangan debug agar langsung bisa dipasang; ganti keystore
sendiri di `android/app/build.gradle` sebelum mendaftar ke Play Store.

### Build tanpa PC (GitHub Actions)

Flutter tidak bisa dijalankan native di Termux (butuh glibc, sedangkan Termux
memakai bionic). Yang tersedia di repo Termux hanya Dart. Workflow
`.github/workflows/build-apk.yml` sudah disiapkan:

1. Buat repo GitHub, lalu push folder `recordday` ini.
2. Buka tab **Actions** di GitHub, jalankan **Build RecordDay APK**.
3. Unduh APK dari bagian **Artifacts** (`recordday-apk`).

### Build di Termux / Android (advanced)

Kalau tetap ingin build di HP, jalankan Flutter di dalam distro Linux:

```bash
pkg install proot-distro
proot-distro install ubuntu
proot-distro login ubuntu
# di dalam Ubuntu:
apt update && apt install -y curl git unzip openjdk-17-jdk
curl -O https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_arm64-stable.tar.xz
tar xf flutter_linux_arm64-stable.tar.xz
export PATH="$PATH:$HOME/flutter/bin"
```

Android SDK di Termux (`~/play-media/sdk`) bisa dipakai dari dalam proot dengan
`ANDROID_HOME` yang diarahkan ke folder tersebut. Build di SD660 akan lambat -
pakai mode release seperti biasa.

## Izin

Saat pertama dibuka RecordDay meminta:

> Izinkan RecordDay mengakses Kamera, Mikrofon, Foto & Video, Rekam Layar?

Jika ditolak, beranda menampilkan **"Izin Ditolak - Klik untuk Izinkan"**
dengan tombol **Izinkan** dan **Buka Pengaturan**. Aplikasi tidak akan crash.

Permission yang dideklarasikan di `AndroidManifest.xml`: CAMERA, RECORD_AUDIO,
READ_MEDIA_IMAGES, READ_MEDIA_VIDEO, READ_MEDIA_AUDIO, WRITE_EXTERNAL_STORAGE,
POST_NOTIFICATIONS, FOREGROUND_SERVICE (+ media projection & microphone),
SYSTEM_ALERT_WINDOW, KILL_BACKGROUND_PROCESSES.

## Catatan Teknis

- **Rekam layar asli**: MediaProjection + MediaRecorder + foreground service native di `ScreenRecordService.kt`. Timer membaca durasi asli dari service, bukan timer pura-pura. Jeda/Lanjut memakai `MediaRecorder.pause()/resume()` asli.
- **Validasi hasil rekaman**: file di bawah 100 KB dianggap gagal dan tidak disimpan ke galeri.
- **Corat-coret** adalah papan gambar yang ikut terekam layar dan bisa disimpan
  sebagai foto.
- **Panel melayang** saat aplikasi terlihat ada di dalam app; saat app di-minimize muncul bubble overlay sistem (`TYPE_APPLICATION_OVERLAY`) dengan Jeda/Stop/Corat-coret yang bisa digeser. Butuh izin overlay (Pengaturan > Panel Melayang).
- **Audio "Suara HP"** mengikuti dukungan perangkat Android; plugin hanya
  membedakan rekam tanpa suara dan dengan suara.
- **Bitrate/fps rekam layar** mengikuti encoder perangkat; angka di pengaturan
  adalah target. Kamera memakai ResolutionPreset sesuai kualitas yang dipilih.
- **Edit video**: Potong dan Kecepatan diekspor native lewat MediaExtractor +
  MediaMuxer tanpa encode ulang. Teks, stiker, musik dan filter video butuh
  encoder ulang (ffmpeg) yang tidak termasuk di daftar package; fitur tersebut
  tersedia untuk foto.
- **Filter video kamera** hanya pratinjau; filter foto diterapkan permanen saat
  disimpan.

## Native Channel

`com.recordday.app.MainActivity` (`recordday/native`) menyediakan:

| Method | Fungsi |
| --- | --- |
| `saveToGallery` | salin file ke MediaStore (Galeri HP) |
| `videoInfo` | durasi video |
| `videoThumbnail` | thumbnail video untuk galeri |
| `exportVideo` | potong / ubah kecepatan video tanpa encode ulang |
| `killBackgroundApps` | bersihkan proses background (mode anti lag) |
| `openApp` | buka game ML / FF / PUBG |
| `minimizeApp` | auto-minimize setelah mulai merekam |
| `startScreenRecording` | izin MediaProjection + mulai MediaRecorder native |
| `stopScreenRecording` | stop recorder/projection, validasi ukuran file |
| `pauseScreenRecording` / `resumeScreenRecording` | jeda & lanjut asli (MediaRecorder) |
| `screenRecordingStatus` | status rekaman native |

Dibuat untuk anak muda Indonesia.
