# NusaBank — Sistem Perbankan dan Transaksi Keuangan

Proyek Akhir (UAS) Mata Kuliah **Aplikasi Basis Data — Universitas Ubudiyah Indonesia (Kelompok 4)**.

## Tim & Pembagian Peran
- **Ika (Ketua) — Role 1:** Analis Sistem (BAB I–III, Use Case, BAB IV, Evaluasi BAB VI, PPT)
- **Farhan — Role 2 & 3:** Perancang Database & Pengembang SQL/DBMS *(Selesai)*
- **Alip — Role 4:** Backend Developer *(dibantu Bang Darul)*
- **Naila — Role 5:** Frontend Developer & Penguji *(dibantu Bang Darul)*

## Tech Stack
- **Local Environment:** Laragon (Windows) + MySQL 8.0+
- **Backend:** Laravel 13 (PHP 8.3+) + Inertia.js (`inertiajs/inertia-laravel`)
- **Frontend:** Vue 3 + Tailwind CSS + Lucide Icons (`lucide-vue-next`) + Vite
- **Database:** `nusabank_db` (InnoDB, `utf8mb4_unicode_ci`, 3NF, 14 Foreign Keys `ON DELETE RESTRICT ON UPDATE CASCADE`)

## Struktur Folder Penting
```text
nusabank-web/
├── database/
│   └── sql/
│       ├── 01_nusabank_schema_dan_data.sql   # DDL 11 tabel + data dummy sinkron
│       └── 02_nusabank_fitur_lanjutan.sql    # 3 View, 2 Function, 3 SP ACID, 2 Trigger
└── docs/
    ├── farhan_db_sql/                        # Screenshot bukti SQL (01-08) + ERD + Kamus Data
    │   └── KAMUS_DATA_DAN_NORMALISASI_NUSABANK.md
    ├── ika_analis/                           # Dokumentasi analisis sistem & PPT
    └── naila_testing/                        # Skenario uji black-box
```

## Setup Cepat untuk Development (Bang Darul)

### 1. Clone & Install Dependencies
```bash
git clone https://github.com/RysZx1/nusa_bank.git
cd nusa_bank
composer install
npm install
cp .env.example .env
php artisan key:generate
```

### 2. Import Database (`nusabank_db`)
Pastikan MySQL di Laragon aktif, lalu jalankan berurutan:
```bash
mysql -u root < database/sql/01_nusabank_schema_dan_data.sql
mysql -u root < database/sql/02_nusabank_fitur_lanjutan.sql
```

### 3. Konfigurasi `.env`
```env
APP_NAME=NusaBank
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=nusabank_db
DB_USERNAME=root
DB_PASSWORD=
```

### 4. Jalankan Aplikasi
```bash
php artisan serve
npm run dev
```

## Ringkasan Database (`nusabank_db`)

### 11 Tabel Inti (3NF)
1. `cabang` — Master kantor cabang bank
2. `pegawai` — Data pegawai per cabang (`FK → cabang`)
3. `users` — Akun autentikasi aplikasi (`FK → pegawai`, nullable)
4. `nasabah` — Data identitas & kontak nasabah
5. `jenis_rekening` — Produk tabungan/giro, bunga, saldo minimum, limit
6. `rekening` — Rekening nasabah & saldo terkini (`FK → nasabah`, `jenis_rekening`, `cabang`)
7. `kartu` — Kartu debit/kredit (`FK → rekening`)
8. `biaya` — Master tarif biaya admin/transfer/denda
9. `transaksi` — Catatan setor, tarik, transfer, biaya, bunga (`FK → rekening`, `pegawai`, `biaya`)
10. `transfer` — Detail transfer sesama/antar bank (`FK → transaksi`, `rekening`)
11. `mutasi` — Audit trail debit/kredit (`saldo_awal` → `saldo_akhir`)

Detail lengkap tiap kolom, normalisasi 1NF–3NF, dan relasi FK ada di [docs/farhan\_db\_sql/KAMUS\_DATA\_DAN\_NORMALISASI\_NUSABANK.md](https://www.google.com/search?q=docs%2Ffarhan_db_sql%2FKAMUS_DATA_DAN_NORMALISASI_NUSABANK.md).

### Akun Login Default
Semua akun menggunakan password: **`password`**

| Email | Role | Nama |
|---|---|---|
| `admin@nusabank.id` | `admin` | Rizky Pratama |
| `ika@nusabank.id` | `manager` | Ika Rahmawati |
| `farhan@nusabank.id` | `teller` | Farhan Maulana |
| `alip@nusabank.id` | `cs` | Alip Hidayat |
| `naila@nusabank.id` | `teller` | Naila Putri |

### Stored Procedure Atomik (ACID)
Bisa dipanggil langsung dari Laravel via `DB::statement(...)`:
- `CALL sp_setor_tunai(id_rekening, id_pegawai, nominal, keterangan);`
- `CALL sp_tarik_tunai(id_rekening, id_pegawai, nominal, keterangan);`
- `CALL sp_transfer_sesama_bank(no_rek_asal, no_rek_tujuan, nominal, berita);`

### Views Siap Pakai
- `v_ringkasan_rekening` — Data rekening lengkap + jumlah kartu
- `v_mutasi_lengkap` — Histori mutasi + nama nasabah & petugas
- `v_rekap_transaksi_cabang` — Rekap uang masuk, keluar, dan pendapatan biaya per cabang

### Triggers & Functions
- `trg_cek_saldo_non_negatif` — Cegah saldo negatif pada tabel `rekening`
- `trg_validasi_status_kartu` — Otomatis tandai `kadaluarsa` jika tanggal lewat
- `fn_total_saldo_nasabah(id_nasabah)` — Total saldo aktif milik nasabah
- `fn_hitung_biaya_transfer('sesama_bank'|'antar_bank')` — Tarif biaya transfer aktif