# Rencana pipeline ML kiteCatat

Status: **Draf — menunggu persetujuan sebelum implementasi**
Tujuan: menambahkan tiga kemampuan ML ringan buatan sendiri — **tebak kategori**, **deteksi transaksi tidak wajar**, dan **prediksi pengeluaran** — sebagai satu pipeline yang bisa di-deploy di Vercel tanpa GPU, tanpa dependensi produksi baru, dan tanpa mengubah aturan keuangan yang sudah ada.

---

## 1. Perilaku saat ini

| Area | Kondisi sekarang | Lokasi |
|---|---|---|
| Kategori pengeluaran | User memilih manual dari 6 kategori tetap (`Makanan`, `Transportasi`, `Belanja`, `Hiburan`, `Kesehatan`, `Lainnya`). `Lainnya` bisa diisi teks bebas. | `src/lib/finance.js` (`DEFAULT_EXPENSE_CATEGORIES`), `src/features/expenses/CategoryPicker.js`, `src/features/expenses/useExpenseForm.js` |
| Saran pengeluaran | Server menghitung snapshot deterministik → kirim data agregat ke Gemini (`gemini-2.5-flash`) → fallback rule-based bila gagal. Status risiko dari server tetap otoritatif. | `src/app/api/summary/advice/route.js`, `src/lib/expenseAdvice.mjs` |
| Prediksi | `computeFinancialSnapshot` memakai laju linear sederhana: `dailyBurnRate = totalSpent / elapsedDays`, `projectedRunwayDays = remaining / dailyBurnRate`. | `src/lib/expenseAdvice.mjs` |
| Deteksi anomali | Belum ada. Hanya ada hitungan "transaksi kecil ≤ Rp25.000". | `src/lib/expenseAdvice.mjs` |
| Mobile (Flutter) | Form tambah pengeluaran & kartu saran memanggil API web. | `mobile/lib/features/expenses/`, `mobile/lib/features/summary/` |

## 2. Perilaku target

```mermaid
flowchart LR
  A["User ketik deskripsi + nominal"] --> B["1. predictCategory → saran kategori"]
  B --> C["User konfirmasi / ganti kategori"]
  C --> D["Simpan via API lama (kontrak tidak berubah)"]
  D --> E["2. detectAnomalies (server, saat ringkasan)"]
  D --> F["3. forecastMonth (server, saat ringkasan)"]
  E --> G["Snapshot diperkaya"]
  F --> G
  G --> H["Gemini / rule-based → teks saran"]
```

1. **Tebak kategori** — saat user mengetik deskripsi, form menampilkan saran kategori (chip "Saran: Makanan"). Model **hanya menyarankan**; tidak pernah memilih otomatis tanpa terlihat dan tidak pernah menyimpan sendiri.
2. **Deteksi tidak wajar** — ringkasan bulanan menandai transaksi yang jauh di atas kebiasaan user untuk kategori tersebut, dengan alasan yang bisa dibaca ("3× median Transportasi kamu").
3. **Prediksi pengeluaran** — perkiraan total akhir bulan & hari habisnya uang saku memakai model regresi, dengan fallback ke rumus linear yang sudah ada.
4. Hasil 2 dan 3 dimasukkan ke payload agregat yang dikirim ke Gemini sehingga saran lebih tajam. Status `aman/waspada/kritis` tetap dihitung deterministik.

## 3. Keputusan desain

| Keputusan | Pilihan | Alasan |
|---|---|---|
| Algoritma kategori | TF-IDF n-gram karakter (2–4, `sublinear_tf`) + **Logistic Regression** multinomial | Tahan typo/singkatan ("nsi pdg", "gojek"), probabilitas terkalibrasi untuk ambang, inferensi = perkalian vektor sederhana |
| Algoritma anomali | **Statistik robust**: median + IQR/MAD per user per kategori | Mudah dijelaskan, tidak butuh training, cukup akurat untuk data personal. Isolation Forest ditunda sampai data banyak |
| Algoritma prediksi | **Ridge Regression** pada fitur agregat harian | Kecil, stabil dengan data sedikit, mudah diekspor. LightGBM hanya jika Ridge tidak mengalahkan baseline |
| Runtime inferensi | **JS murni** (`.mjs`), tanpa `onnxruntime`/TensorFlow | Tidak ada dependensi produksi baru, bundle kecil, cold start cepat |
| Format model | Satu JSON berversi per komponen + manifest | Bisa dipakai web (JS) dan Flutter (Dart) |
| Lokasi inferensi kategori | **Client** (lazy-load JSON) dengan fallback server | Respons instan saat mengetik, bisa offline di PWA & Flutter |
| Lokasi anomali & prediksi | **Server** (di route ringkasan/saran) | Butuh riwayat user; ownership sudah diverifikasi server |
| Personalisasi kategori | Lookup deskripsi persis dari riwayat user mengalahkan model global | Murah, sangat akurat untuk pengeluaran rutin |

### Anggaran ukuran (Vercel)

| Komponen | Target ukuran |
|---|---|
| `category-model.json` (vocab dipangkas + bobot dikuantisasi 4 desimal) | ≤ 1 MB (gzip ≤ 300 KB) |
| `forecast-model.json` | ≤ 20 KB |
| Kode inferensi JS | ≤ 15 KB |
| Dependensi produksi baru | **0** |

Batas function Vercel (±250 MB unzipped, tanpa GPU) jauh di atas target ini. Angka batas Vercel harus dicek ulang di dokumentasi resmi saat implementasi.

## 4. Struktur file

```text
ml/                                  # BARU — tooling training (Python), tidak ikut bundle Next.js
  README.md                          # cara setup venv, export, train, evaluasi
  requirements.txt                   # scikit-learn, pandas, numpy (dev-only, bukan npm)
  export_data.py                     # ekspor read-only + anonimisasi
  text_normalize.py                  # normalisasi teks (harus identik dengan JS & Dart)
  train_category.py
  train_forecast.py
  evaluate.py                        # metrik + gerbang kualitas
  build_bundle.py                    # tulis JSON model + manifest + test vectors
  data/                              # GITIGNORED — data mentah/anonim, tidak pernah di-commit
  reports/                           # GITIGNORED — laporan evaluasi lokal

public/ml/                           # BARU — artefak yang di-fetch client
  manifest.json                      # versi, tanggal, metrik, hash file
  category-model.v1.json

src/lib/ml/                          # BARU — inferensi JS murni (server & client)
  textNormalize.mjs
  categoryModel.mjs                  # predictCategory(text, model, { userHistory })
  anomaly.mjs                        # detectAnomalies(expenses, { now })
  forecast.mjs                       # forecastMonth(features, model) + fallback linear
  forecast-model.v1.json             # dibaca server saja
  loadCategoryModel.js               # lazy fetch + cache di client

src/features/expenses/
  useCategorySuggestion.js           # BARU — hook debounce → predictCategory
  CategorySuggestionChip.js          # BARU — presentasi saran (aksesibel)
  ExpenseForm.js / CategoryPicker.js # DIUBAH — render chip, user tetap memegang kontrol

src/lib/expenseAdvice.mjs            # DIUBAH — snapshot menerima hasil anomali & forecast
src/app/api/summary/advice/route.js  # DIUBAH — query riwayat, panggil anomaly & forecast

test/
  mlTextNormalize.test.mjs           # BARU
  mlCategoryModel.test.mjs           # BARU — paritas dengan test vectors Python
  mlAnomaly.test.mjs                 # BARU
  mlForecast.test.mjs                # BARU
  fixtures/ml-test-vectors.json      # BARU — dihasilkan build_bundle.py, tanpa data asli

mobile/lib/core/ml/                  # BARU (milestone akhir) — port Dart predictCategory
mobile/assets/ml/category-model.v1.json
```

Tidak ada file yang dihapus. Tidak ada perubahan skema Prisma pada rencana ini.

## 5. Milestone

### M0 — Preflight data (read-only, tanpa perubahan kode aplikasi)

- Jalankan query hitungan **read-only** terhadap database (lingkungan dikonfirmasi dulu): jumlah expense per kategori, jumlah user dengan ≥ 20 expense, distribusi panjang deskripsi, proporsi `Lainnya`/kategori custom, jumlah user-bulan lengkap.
- Hasil: angka agregat saja di `ml/reports/preflight.md` (gitignored).
- **Gerbang keputusan:**
  - Kategori: lanjut bila ≥ ~200 contoh per kategori. Bila kurang → tambah dataset seed buatan sendiri (daftar item umum Indonesia yang dilabeli manual) di `ml/data/seed_labels.csv`.
  - Prediksi: lanjut bila ≥ ~50 user-bulan lengkap. Bila kurang → M4 ditunda, tetap pakai rumus linear.

Validasi: tidak ada query tulis; tidak ada data mentah keluar dari `ml/data/`.

### M1 — Fondasi tooling & normalisasi teks

- Buat `ml/` (README, requirements, `.gitignore` untuk `ml/data/` dan `ml/reports/`).
- `export_data.py`: ambil `description`, `category`, `amount`, `date`, user di-hash (`sha256(user_id + salt lokal)`); buang deskripsi kosong; kategori di luar 6 default dipetakan ke `Lainnya`.
- `text_normalize.py` + `src/lib/ml/textNormalize.mjs`: lowercase, hapus angka/tanda baca, rapikan spasi, potong huruf berulang (`bangeeet` → `banget`).
- Test paritas normalisasi (daftar kasus yang sama di Python & JS).

File: `ml/*`, `src/lib/ml/textNormalize.mjs`, `test/mlTextNormalize.test.mjs`, `.gitignore`.
Validasi: `npm test`, `npm run lint`.

### M2 — Model kategori + inferensi JS

- `train_category.py`: split per user (bukan per baris) agar tidak bocor; grid kecil untuk `C` dan n-gram.
- **Filter privasi vocab:** n-gram hanya masuk vocab bila muncul pada **≥ 5 user berbeda**. Mencegah nama orang/tempat spesifik satu user ikut terkirim ke client.
- Pangkas bobot kecil, kuantisasi 4 desimal, tulis `public/ml/category-model.v1.json` + `manifest.json` + `test/fixtures/ml-test-vectors.json` (input sintetis + probabilitas yang diharapkan).
- `categoryModel.mjs`: TF-IDF → logit → softmax; kembalikan `{ category, confidence, source }`. Urutan: (1) lookup riwayat user, (2) model bila `confidence ≥ 0.6`, (3) tidak ada saran.
- **Gerbang kualitas:** macro-F1 ≥ 0.80 pada holdout user; ukuran file ≤ 1 MB; paritas JS vs Python selisih ≤ 1e-6.

File: `ml/train_category.py`, `ml/evaluate.py`, `ml/build_bundle.py`, `public/ml/*`, `src/lib/ml/categoryModel.mjs`, `test/mlCategoryModel.test.mjs`, `test/fixtures/ml-test-vectors.json`.
Validasi: `npm test`, `npm run lint`, laporan evaluasi lokal.

### M3 — Integrasi saran kategori di form web

- `loadCategoryModel.js`: fetch `/ml/manifest.json` → file model; cache memori; gagal = diam (form berjalan normal).
- `useCategorySuggestion.js`: debounce ±250 ms pada deskripsi.
- `CategorySuggestionChip.js`: chip "Saran: Makanan" yang bisa diketuk; label aksesibel; target sentuh ≥ 44 px; tidak menimpa pilihan yang sudah dibuat user.
- Riwayat user untuk lookup: pakai data expense terbaru yang sudah dimuat aplikasi; **tidak menambah request baru** bila datanya sudah ada.
- Feature flag `NEXT_PUBLIC_ML_CATEGORY_SUGGEST` (default `false` sampai diverifikasi).
- Cek service worker/next-pwa: pastikan `public/ml/*` ikut precache atau runtime cache agar berfungsi offline.

File: `src/lib/ml/loadCategoryModel.js`, `src/features/expenses/useCategorySuggestion.js`, `src/features/expenses/CategorySuggestionChip.js`, `src/features/expenses/ExpenseForm.js`, `src/features/expenses/CategoryPicker.js`, konfigurasi PWA bila perlu.
Validasi: `npm test`, `npm run lint`, `npm run build`; uji manual 360×800 & 1440×900; uji alur tambah pengeluaran tetap < 10 detik; uji offline.

### M4 — Deteksi anomali + prediksi di ringkasan

- `anomaly.mjs`: per kategori butuh ≥ 8 transaksi historis (90 hari terakhir); tandai bila `amount > median + 3 × MAD` **dan** `amount ≥ Rp50.000` (hindari alarm untuk jajan kecil). Output maks 3 item dengan alasan.
- `train_forecast.py`: target = sisa pengeluaran hingga akhir bulan; fitur = hari ke-, proporsi bulan berjalan, total berjalan, rata-rata 7 hari terakhir, rata-rata akhir pekan vs hari kerja, total bulan lalu, frekuensi allowance. Evaluasi time-based split.
- **Gerbang kualitas prediksi:** MAE harus ≥ 10% lebih baik dari baseline linear yang ada. Jika tidak, model **tidak dirilis** dan `forecastMonth` tetap memakai rumus linear.
- `forecast.mjs`: Ridge + clamp hasil ke `[0, 3 × baseline]`; fallback linear bila fitur kurang (user baru).
- `advice/route.js`: satu query tambahan riwayat 90 hari (field minimal: `amount`, `category`, `date`, scoped `user_id` server); hasil masuk snapshot.
- `buildSafeAdvicePromptPayload`: tambahkan `forecast` dan `anomalies` dalam bentuk agregat (kategori, nominal, kelipatan median) — **tanpa deskripsi mentah**.
- `computeFinancialSnapshot`: status tetap deterministik; prediksi ML hanya informasi tambahan, **tidak** mengubah aturan status kecuali disetujui terpisah.
- UI ringkasan: tampilkan "Perkiraan akhir bulan" dan daftar "Transaksi tidak biasa" dengan teks, bukan warna saja.

File: `src/lib/ml/anomaly.mjs`, `src/lib/ml/forecast.mjs`, `src/lib/ml/forecast-model.v1.json`, `ml/train_forecast.py`, `src/lib/expenseAdvice.mjs`, `src/app/api/summary/advice/route.js`, `src/features/reports/MonthlySummary.js`, `test/mlAnomaly.test.mjs`, `test/mlForecast.test.mjs`, `test/expenseAdvice.test.mjs`.
Validasi: `npm test`, `npm run lint`, `npm run build`; cek respons advice untuk user tanpa riwayat, riwayat sedikit, dan riwayat penuh; cek latency route tidak naik signifikan.

### M5 — Port ke Flutter

- `mobile/lib/core/ml/`: port `textNormalize` + `predictCategory` ke Dart, baca `mobile/assets/ml/category-model.v1.json`.
- Test paritas Dart memakai `test/fixtures/ml-test-vectors.json` yang sama.
- Integrasi chip saran di `add_expense_screen.dart`. Anomali & prediksi otomatis ikut karena datang dari API advice.

Validasi: `flutter analyze`, `flutter test`, uji manual Android.

### M6 — Siklus retrain & pemantauan

- Panduan retrain manual di `ml/README.md` (mis. per bulan): export → train → evaluasi → gerbang kualitas → naikkan versi (`v2`) → commit artefak + manifest.
- Metrik sederhana tanpa data pribadi: rasio saran diterima vs diganti (hitungan agregat), bila disetujui untuk dicatat.

## 6. Invarian yang wajib tetap benar

- `allowances.amount = base + total additional incomes` dan `allowances.remaining = amount − total linked expenses` **tidak disentuh**.
- Kontrak `POST/PUT /api/expenses` tidak berubah; model tidak pernah mengirim atau menyimpan data sendiri.
- Kategori yang tersimpan selalu pilihan user yang terlihat; saran bisa diabaikan.
- Status `aman/waspada/kritis` tetap dari perhitungan deterministik server.
- Semua query riwayat di server di-scope oleh `user.id` dari `requireAuthenticatedUser`.
- Prompt Gemini hanya berisi agregat; deskripsi mentah tidak dikirim.
- Data training mentah dan hasil export tidak pernah di-commit; artefak model lolos filter privasi vocab.
- Tidak ada dependensi npm produksi baru.
- Aplikasi berfungsi normal bila file model gagal dimuat atau flag dimatikan.

## 7. Rollback / deprecation

| Masalah | Tindakan |
|---|---|
| Saran kategori buruk | Matikan `NEXT_PUBLIC_ML_CATEGORY_SUGGEST`, atau arahkan `manifest.json` ke versi sebelumnya |
| Prediksi melenceng | `forecastMonth` kembali ke fallback linear (flag server `ML_FORECAST_ENABLED=false`) |
| Anomali terlalu berisik | Naikkan ambang atau matikan `ML_ANOMALY_ENABLED` |
| Masalah build/ukuran | Revert commit milestone terkait; setiap milestone berdiri sendiri |

Artefak versi lama disimpan sampai versi baru terbukti stabil; penghapusan dilakukan di cleanup terpisah yang disetujui.

## 8. Risiko & pertanyaan terbuka

- **Volume data belum diketahui** — dijawab di M0. Data kecil = lebih banyak seed manual dan prediksi mungkin tertunda.
- **Privasi & persetujuan user** — melatih model dari data seluruh user perlu dipastikan sesuai kebijakan privasi aplikasi. Perlu keputusan pemilik produk sebelum M1.
- **Akses database untuk export** — butuh `DATABASE_URL` dengan akses baca; lingkungan (production/staging) harus dikonfirmasi eksplisit.
- **Kategori custom di `Lainnya`** — model hanya memprediksi 6 kategori default; teks custom tidak diprediksi.
- **Drift** — kebiasaan belanja berubah (musim, harga); butuh retrain berkala (M6).
- **Ukuran vocab vs akurasi** — filter ≥ 5 user bisa menurunkan akurasi untuk istilah langka; lookup riwayat user menutup sebagian celah ini.
- **Cache PWA** — versi model lama bisa tertahan di service worker; manifest berversi + nama file berversi mengatasinya.

## 9. Keputusan yang dibutuhkan sebelum mulai

1. Setuju pakai data seluruh user (anonim) untuk training, atau hanya data akun kamu sendiri + seed manual?
2. Lingkungan database mana yang boleh dipakai untuk export read-only (M0/M1)?
3. Setuju Python (scikit-learn) sebagai tooling training dev-only di folder `ml/`?
4. Urutan rilis: M0 → M3 dulu (saran kategori), lalu M4, lalu M5 — atau ada prioritas lain?
