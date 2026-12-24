# Kamus Data, Normalisasi, & Handoff Database — NusaBank (`nusabank_db`)

**Proyek:** UAS Aplikasi Basis Data — Universitas Ubudiyah Indonesia (Kelompok 4)  
**Tema:** Sistem Perbankan dan Transaksi Keuangan (`NusaBank`)  
**Peran:** Farhan (Role 2 — Perancang DB & Role 3 — Pengembang SQL/DBMS)  
**DBMS:** MySQL 8.0+ (Laragon, `utf8mb4_unicode_ci`, InnoDB)

---

## 1. Ringkasan Arsitektur Database

- **Jumlah Tabel Inti:** 11 tabel (`snake_case`, Bahasa Indonesia)
- **Relasi Foreign Key:** 14 FK aktif (`ON DELETE RESTRICT ON UPDATE CASCADE`)
- **Objek Lanjutan SQL:**
  - 3 Views (`v_ringkasan_rekening`, `v_mutasi_lengkap`, `v_rekap_transaksi_cabang`)
  - 2 Stored Functions (`fn_total_saldo_nasabah`, `fn_hitung_biaya_transfer`)
  - 3 Stored Procedures (`sp_setor_tunai`, `sp_tarik_tunai`, `sp_transfer_sesama_bank`)
  - 2 Triggers (`trg_cek_saldo_non_negatif`, `trg_validasi_status_kartu`)
  - 6 Secondary Indexes (optimasi query riwayat transaksi, mutasi, & transfer)

---

## 2. Tahapan Normalisasi (1NF → 2NF → 3NF)

1. **1NF (First Normal Form):**  
   Setiap kolom bernilai atomik (tunggal), tidak ada atribut berulang (*repeating groups*), dan setiap tabel memiliki Primary Key unik (`id_*`).
2. **2NF (Second Normal Form):**  
   Seluruh atribut non-key bergantung penuh pada Primary Key masing-masing tabel (menggunakan *surrogate key* tunggal `INT UNSIGNED AUTO_INCREMENT`), sehingga tidak ada ketergantungan parsial.
3. **3NF (Third Normal Form):**  
   Tidak ada ketergantungan transitif antar kolom non-key:
   - Data kantor cabang dipisahkan ke tabel `cabang` (bukan ditulis ulang di `pegawai` dan `rekening`).
   - Ketentuan produk tabungan/giro (`bunga_tahunan`, `saldo_min`, `biaya_admin_bulanan`, `limit_transfer_harian`) dipisahkan ke `jenis_rekening`.
   - Tarif biaya transaksi dipisahkan ke master tabel `biaya`, dan `transaksi.nominal_biaya` menyimpan *snapshot* nilai saat transaksi terjadi agar riwayat tetap akurat meskipun tarif master berubah.
   - Rincian transfer dipisahkan ke `transfer` agar tidak memenuhi tabel `transaksi` dengan kolom kosong (*nullable*) pada setor/tarik tunai.
   - Riwayat pergerakan saldo dipisahkan ke `mutasi` untuk audit trail (`saldo_awal` → `saldo_akhir`).

---

## 3. Kamus Data (11 Tabel)

### 3.1 `cabang`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_cabang` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik cabang |
| `kode_cabang` | `VARCHAR(10)` | NOT NULL, UNIQUE | Kode resmi cabang (contoh: `NB-BNA01`) |
| `nama_cabang` | `VARCHAR(100)` | NOT NULL | Nama kantor cabang |
| `alamat` | `VARCHAR(255)` | NOT NULL | Alamat lengkap cabang |
| `kota` | `VARCHAR(80)` | NOT NULL | Kota lokasi cabang |
| `telepon` | `VARCHAR(20)` | NOT NULL | Nomor telepon kantor |
| `status` | `ENUM('aktif','nonaktif')` | DEFAULT `'aktif'` | Status operasional cabang |
| `created_at` / `updated_at` | `TIMESTAMP` | DEFAULT CURRENT_TIMESTAMP | Audit waktu |

### 3.2 `pegawai`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_pegawai` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik pegawai |
| `id_cabang` | `INT UNSIGNED` | FK → `cabang(id_cabang)` | Cabang tempat bekerja |
| `nip` | `VARCHAR(20)` | NOT NULL, UNIQUE | Nomor Induk Pegawai |
| `nama_lengkap` | `VARCHAR(120)` | NOT NULL | Nama lengkap pegawai |
| `jabatan` | `ENUM('manager','teller','customer_service','admin')` | NOT NULL | Jabatan fungsional |
| `email` | `VARCHAR(120)` | NOT NULL, UNIQUE | Email dinas pegawai |
| `telepon` | `VARCHAR(20)` | NOT NULL | Nomor telepon pegawai |
| `status` | `ENUM('aktif','nonaktif')` | DEFAULT `'aktif'` | Status kepegawaian |

### 3.3 `users`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_user` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik akun login |
| `id_pegawai` | `INT UNSIGNED` | NULL, UNIQUE, FK → `pegawai` | Relasi 1:1 ke pegawai |
| `nama` | `VARCHAR(120)` | NOT NULL | Nama tampilan pengguna |
| `email` | `VARCHAR(120)` | NOT NULL, UNIQUE | Email untuk autentikasi |
| `password` | `VARCHAR(255)` | NOT NULL | Hash bcrypt password |
| `role` | `ENUM('admin','manager','teller','cs')` | DEFAULT `'teller'` | Hak akses aplikasi |
| `is_active` | `TINYINT(1)` | DEFAULT `1` | Status aktif akun |
| `remember_token` | `VARCHAR(100)` | NULL | Token sesi Laravel |

### 3.4 `nasabah`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_nasabah` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik nasabah |
| `nik` | `CHAR(16)` | NOT NULL, UNIQUE | NIK KTP nasabah |
| `nama_lengkap` | `VARCHAR(120)` | NOT NULL | Nama lengkap sesuai KTP |
| `tanggal_lahir` | `DATE` | NOT NULL | Tanggal lahir nasabah |
| `jenis_kelamin` | `ENUM('L','P')` | NOT NULL | Laki-laki / Perempuan |
| `alamat` | `VARCHAR(255)` | NOT NULL | Alamat domisili |
| `no_hp` | `VARCHAR(20)` | NOT NULL | Nomor HP aktif |
| `email` | `VARCHAR(120)` | NOT NULL, UNIQUE | Email nasabah |
| `pekerjaan` | `VARCHAR(80)` | NULL | Pekerjaan nasabah |
| `status` | `ENUM('aktif','nonaktif','diblokir')` | DEFAULT `'aktif'` | Status keanggotaan |

### 3.5 `jenis_rekening`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_jenis_rekening` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik produk |
| `kode_jenis` | `VARCHAR(15)` | NOT NULL, UNIQUE | Kode produk (`TAB-REG`, dll.) |
| `nama_jenis` | `VARCHAR(80)` | NOT NULL | Nama produk tabungan/giro |
| `setoran_awal_min` | `DECIMAL(15,2)` | CHECK `>= 0` | Minimum setoran pembukaan |
| `saldo_min` | `DECIMAL(15,2)` | CHECK `>= 0` | Saldo minimum mengendap |
| `bunga_tahunan` | `DECIMAL(5,2)` | CHECK `>= 0` | Persentase bunga per tahun |
| `biaya_admin_bulanan` | `DECIMAL(15,2)` | CHECK `>= 0` | Tarif admin bulanan |
| `limit_transfer_harian` | `DECIMAL(15,2)` | DEFAULT `50000000.00` | Batas transfer per hari |
| `deskripsi` | `VARCHAR(255)` | NULL | Keterangan produk |

### 3.6 `rekening`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_rekening` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik rekening |
| `id_nasabah` | `INT UNSIGNED` | FK → `nasabah` | Pemilik rekening |
| `id_jenis_rekening` | `INT UNSIGNED` | FK → `jenis_rekening` | Jenis produk rekening |
| `id_cabang` | `INT UNSIGNED` | FK → `cabang` | Cabang pembuka rekening |
| `no_rekening` | `VARCHAR(20)` | NOT NULL, UNIQUE | Nomor rekening bank |
| `saldo` | `DECIMAL(15,2)` | CHECK `>= 0` | Saldo terkini rekening |
| `tanggal_buka` | `DATE` | NOT NULL | Tanggal pembukaan |
| `status` | `ENUM('aktif','dibekukan','ditutup')` | DEFAULT `'aktif'` | Status rekening |

### 3.7 `kartu`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_kartu` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik kartu |
| `id_rekening` | `INT UNSIGNED` | FK → `rekening` | Rekening terhubung |
| `nomor_kartu` | `CHAR(16)` | NOT NULL, UNIQUE | 16 digit nomor kartu |
| `jenis_kartu` | `ENUM('debit','kredit')` | DEFAULT `'debit'` | Tipe kartu |
| `nama_pada_kartu` | `VARCHAR(80)` | NOT NULL | Nama tercetak |
| `tgl_kadaluarsa` | `DATE` | NOT NULL | Masa berlaku kartu |
| `limit_harian` | `DECIMAL(15,2)` | CHECK `>= 0` | Limit transaksi harian |
| `pin_hash` | `VARCHAR(255)` | NOT NULL | Hash PIN kartu |
| `status` | `ENUM('aktif','diblokir','kadaluarsa')` | DEFAULT `'aktif'` | Status kartu |

### 3.8 `biaya`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_biaya` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik tarif |
| `kode_biaya` | `VARCHAR(20)` | NOT NULL, UNIQUE | Kode tarif (`BY-TRF-ANT`, dll.) |
| `nama_biaya` | `VARCHAR(100)` | NOT NULL | Nama tarif biaya |
| `jenis_biaya` | `ENUM(...)` | NOT NULL | `admin_bulanan`, `transfer_antar_bank`, `tarik_tunai`, `denda`, `kartu`, `lainnya` |
| `nominal` | `DECIMAL(15,2)` | CHECK `>= 0` | Tarif nominal tetap |
| `persentase` | `DECIMAL(5,2)` | CHECK `>= 0` | Tarif berbasis persentase |
| `keterangan` | `VARCHAR(255)` | NULL | Penjelasan tarif |
| `status` | `ENUM('aktif','nonaktif')` | DEFAULT `'aktif'` | Status keberlakuan |

### 3.9 `transaksi`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_transaksi` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik transaksi |
| `id_rekening` | `INT UNSIGNED` | FK → `rekening` | Rekening terkait |
| `id_pegawai` | `INT UNSIGNED` | NULL, FK → `pegawai` | NULL jika *self-service* |
| `id_biaya` | `INT UNSIGNED` | NULL, FK → `biaya` | Master biaya jika ada |
| `kode_transaksi` | `VARCHAR(30)` | NOT NULL, UNIQUE | Nomor referensi unik |
| `jenis_transaksi` | `ENUM(...)` | NOT NULL | `setor`, `tarik`, `transfer_keluar`, `transfer_masuk`, `biaya_admin`, `bunga` |
| `nominal` | `DECIMAL(15,2)` | CHECK `> 0` | Nilai transaksi utama |
| `nominal_biaya` | `DECIMAL(15,2)` | CHECK `>= 0` | *Snapshot* biaya saat transaksi |
| `keterangan` | `VARCHAR(255)` | NULL | Catatan transaksi |
| `status` | `ENUM('berhasil','pending','gagal','dibatalkan')` | DEFAULT `'berhasil'` | Status eksekusi |
| `tanggal_transaksi` | `DATETIME` | DEFAULT CURRENT_TIMESTAMP | Waktu transaksi |

### 3.10 `transfer`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_transfer` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik transfer |
| `id_transaksi_keluar` | `INT UNSIGNED` | UNIQUE, FK → `transaksi` | Referensi transaksi pengirim |
| `id_transaksi_masuk` | `INT UNSIGNED` | NULL, UNIQUE, FK → `transaksi` | Referensi transaksi penerima (sesama bank) |
| `id_rekening_asal` | `INT UNSIGNED` | FK → `rekening` | Rekening pengirim |
| `no_rekening_tujuan` | `VARCHAR(25)` | NOT NULL | Nomor rekening tujuan |
| `bank_tujuan` | `VARCHAR(60)` | DEFAULT `'NusaBank'` | Nama bank tujuan |
| `nama_penerima` | `VARCHAR(120)` | NOT NULL | Nama penerima dana |
| `nominal` | `DECIMAL(15,2)` | CHECK `> 0` | Nominal dana ditransfer |
| `biaya_admin` | `DECIMAL(15,2)` | CHECK `>= 0` | Biaya admin transfer |
| `jenis_transfer` | `ENUM('sesama_bank','antar_bank')` | DEFAULT `'sesama_bank'` | Jalur transfer |
| `berita` | `VARCHAR(160)` | NULL | Pesan/berita transfer |
| `status` | `ENUM('berhasil','pending','gagal')` | DEFAULT `'berhasil'` | Status transfer |
| `tanggal_transfer` | `DATETIME` | DEFAULT CURRENT_TIMESTAMP | Waktu transfer |

### 3.11 `mutasi`
| Kolom | Tipe Data | Constraint / Default | Keterangan |
|---|---|---|---|
| `id_mutasi` | `INT UNSIGNED` | PK, AUTO_INCREMENT | Identitas unik mutasi |
| `id_rekening` | `INT UNSIGNED` | FK → `rekening` | Rekening tercatat |
| `id_transaksi` | `INT UNSIGNED` | FK → `transaksi` | Transaksi sumber mutasi |
| `tipe_mutasi` | `ENUM('debit','kredit')` | NOT NULL | Arah perubahan saldo |
| `nominal` | `DECIMAL(15,2)` | CHECK `> 0` | Besar mutasi |
| `saldo_awal` | `DECIMAL(15,2)` | CHECK `>= 0` | Saldo sebelum transaksi |
| `saldo_akhir` | `DECIMAL(15,2)` | CHECK `>= 0` | Saldo sesudah transaksi |
| `keterangan` | `VARCHAR(255)` | NULL | Deskripsi mutasi |
| `tanggal_mutasi` | `DATETIME` | DEFAULT CURRENT_TIMESTAMP | Waktu pencatatan |

---

## 4. Catatan Serah Terima ke Backend & Frontend (Bang Darul)

1. **Import berurutan** di MySQL 8.0+ (Laragon):
   - `database/sql/01_nusabank_schema_dan_data.sql`
   - `database/sql/02_nusabank_fitur_lanjutan.sql`
2. **Konfigurasi `.env` Laravel:**
   ```env
   DB_CONNECTION=mysql
   DB_HOST=127.0.0.1
   DB_PORT=3306
   DB_DATABASE=nusabank_db
   DB_USERNAME=root
   DB_PASSWORD=
   ```
3. **Akun Login Default (semua password: `password`):**
   - `admin@nusabank.id` — role: `admin`
   - `ika@nusabank.id` — role: `manager`
   - `farhan@nusabank.id` — role: `teller`
   - `alip@nusabank.id` — role: `cs`
   - `naila@nusabank.id` — role: `teller`
4. **Stored Procedure Atomik (ACID) yang bisa langsung dipanggil via `DB::statement`:**
   - `CALL sp_setor_tunai(id_rekening, id_pegawai, nominal, keterangan);`
   - `CALL sp_tarik_tunai(id_rekening, id_pegawai, nominal, keterangan);`
   - `CALL sp_transfer_sesama_bank(no_rek_asal, no_rek_tujuan, nominal, berita);`
5. **View Siap Pakai untuk Dashboard & Laporan:**
   - `v_ringkasan_rekening`
   - `v_mutasi_lengkap`
   - `v_rekap_transaksi_cabang`
