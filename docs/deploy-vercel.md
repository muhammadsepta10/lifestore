# Deploy ke Vercel

Panduan menjalankan Lifestore di Vercel (web + API) dengan database Postgres dari Neon. Ini jalur alternatif dari ADR 0005 (VPS + Docker Compose); konfigurasi Docker tetap ada.

## Gambaran

| Bagian | Di mana | Root Directory di Vercel |
| --- | --- | --- |
| Web (Next.js: dashboard, kasir, KDS) | Proyek Vercel `lifestore-web` | `apps/web` |
| API (NestJS) | Proyek Vercel `lifestore-api` | `apps/api` |
| Database PostgreSQL | Neon (gratis), region Singapura | - |

Browser hanya bicara dengan web. Web memanggil API dari sisi server lewat `API_INTERNAL_URL`. Keduanya diatur jalan di region Singapura (`sin1`) lewat `vercel.json` masing-masing.

## Langkah 1: Buat database Neon

1. Masuk ke <https://console.neon.tech> (bisa daftar dengan akun GitHub), lalu **New Project**.
2. Region: **AWS Asia Pacific (Singapore)**. Versi Postgres: 16 atau lebih baru.
3. Setelah jadi, buka **SQL Editor** dan jalankan (ganti kata sandinya dengan yang kuat):

   ```sql
   CREATE ROLE lifestore_app NOLOGIN NOSUPERUSER NOBYPASSRLS;
   CREATE ROLE lifestore_api LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE
     PASSWORD 'GANTI_KATA_SANDI_KUAT' IN ROLE lifestore_app;
   ```

   `lifestore_api` adalah peran login API tanpa BYPASSRLS, jadi isolasi tenant (ADR 0001) tetap berlaku.

4. Di **Dashboard > Connect**, salin dua URL:
   - **URL pemilik** (peran bawaan, misal `neondb_owner`), mode **direct** (matikan "Connection pooling"). Ini untuk `DATABASE_ADMIN_URL`.
   - **URL API**: URL yang sama dengan mode **pooled** (host berakhiran `-pooler`), tetapi ganti nama pengguna dan kata sandinya menjadi `lifestore_api` dan kata sandi di atas. Ini untuk `DATABASE_URL`.

   Contoh bentuk: `postgresql://lifestore_api:KATA_SANDI@ep-xxx-pooler.ap-southeast-1.aws.neon.tech/neondb?sslmode=require`

## Langkah 2: Deploy API

1. Di <https://vercel.com/new>, import repo GitHub `muhammadsepta10/lifestore`.
2. **Root Directory**: `apps/api`. Framework preset terdeteksi dari `apps/api/vercel.json` (NestJS). Biarkan Build Command bawaan dari file itu.
3. **Environment Variables**:

   | Nama | Isi |
   | --- | --- |
   | `DATABASE_URL` | URL API (pooled, peran `lifestore_api`) |
   | `DATABASE_ADMIN_URL` | URL pemilik (direct). Bila diisi, migrasi jalan otomatis di setiap build production. Kosongkan bila ingin migrasi manual. |
   | `WEB_URL` | Alamat web, misal `https://lifestore-web.vercel.app` (bisa diisi setelah Langkah 3, lalu redeploy) |
   | `RESEND_API_KEY` | Opsional. Tanpa ini email verifikasi hanya ditulis ke log (lihat **Logs** di Vercel). |
   | `EMAIL_PENGIRIM` | Opsional, misal `Lifestore <halo@domainmu.id>` |

4. **Deploy**. Cek `https://<alamat-api>.vercel.app/v1/health` harus menjawab status `ok` dan database terhubung.

## Langkah 3: Deploy Web

1. Import repo yang sama sekali lagi di <https://vercel.com/new> (proyek kedua).
2. **Root Directory**: `apps/web`. Framework: Next.js.
3. **Environment Variables**: `API_INTERNAL_URL` = alamat API dari Langkah 2, tanpa garis miring di akhir, misal `https://lifestore-api.vercel.app`.
4. **Deploy**, lalu buka alamat web. Halaman depan menampilkan status API.
5. Kembali ke proyek API, isi `WEB_URL` dengan alamat web ini, lalu **Redeploy** agar tautan di email benar.

## Migrasi

- Otomatis: bila `DATABASE_ADMIN_URL` diisi di proyek API, `apps/api/scripts/migrasi-saat-build.sh` menjalankan migrasi pada build **production** saja (bukan preview).
- Manual (sesuai ADR 0005): kosongkan `DATABASE_ADMIN_URL` di Vercel, lalu dari komputer sendiri:

  ```sh
  DATABASE_ADMIN_URL='<URL pemilik>' pnpm db:migrate
  ```

Migrasi wajib kompatibel ke belakang (ADR 0003, ADR 0005).

## Batasan di Vercel

- **Layar dapur (KDS)** memakai aliran kejadian (SSE). Di Vercel satu koneksi diputus saat batas durasi fungsi tercapai (sekitar 5 menit di paket Hobby), lalu browser menyambung lagi otomatis dari kejadian terakhir. Pesanan tidak hilang, tetapi bisa ada jeda beberapa detik. Selama layar KDS terbuka, fungsi terus berjalan dan ikut memakai kuota.
- Paket **Hobby** Vercel hanya untuk pemakaian non-komersial. Untuk restoran sungguhan perlu paket Pro atau kembali ke VPS (ADR 0005).
- Belum ada penyimpanan file (foto menu/logo belum dibangun). Saat dibangun, Vercel butuh storage terpisah karena disk fungsi tidak permanen.
- Cold start: permintaan pertama setelah lama sepi bisa lebih lambat beberapa detik (API dan Neon sama-sama "tidur").
