# kiteCatat Mobile (Flutter)

Aplikasi mobile Flutter untuk **kiteCatat Expense Tracker**, terhubung dengan **Supabase Auth** dan API backend **Next.js** pada repo utama.

## Prasyarat

1. Flutter SDK sudah terinstall (`flutter doctor` bersih untuk target Android/iOS).
2. Backend Next.js di root repo sedang berjalan (`npm.cmd run dev`) atau sudah di-deploy.

## Konfigurasi Environment

Salin `mobile/.env.example` menjadi `mobile/.env`:

- `SUPABASE_URL`: URL project Supabase.
- `SUPABASE_ANON_KEY`: Publishable/anon key Supabase.
- `API_BASE_URL`:
  - Android Emulator: `http://10.0.2.2:3000`
  - iOS Simulator: `http://localhost:3000`
  - Perangkat fisik (HP asli via Wi-Fi yang sama): `http://<IP-LAN-KOMPUTER>:3000`

Nilai juga bisa di-override saat build/run via `--dart-define`:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000
```

## Menjalankan Aplikasi

```powershell
cd mobile
flutter pub get
flutter run
```

## Verifikasi

```powershell
cd mobile
flutter analyze
flutter test
```
