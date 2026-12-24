-- =====================================================================
-- NUSABANK - SISTEM PERBANKAN DAN TRANSAKSI KEUANGAN
-- Proyek Akhir Mata Kuliah Aplikasi Basis Data - UUI (Kelompok 4)
-- Role 2 & 3 (Farhan): DDL Skema Database (3NF) + DML Data Dummy
-- DBMS: MySQL 8.0+ (Laragon)
-- =====================================================================

DROP DATABASE IF EXISTS nusabank_db;
CREATE DATABASE nusabank_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE nusabank_db;

-- ---------------------------------------------------------------------
-- 1. TABEL CABANG
-- ---------------------------------------------------------------------
CREATE TABLE cabang (
  id_cabang       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  kode_cabang     VARCHAR(10)  NOT NULL UNIQUE,
  nama_cabang     VARCHAR(100) NOT NULL,
  alamat          VARCHAR(255) NOT NULL,
  kota            VARCHAR(80)  NOT NULL,
  telepon         VARCHAR(20)  NOT NULL,
  status          ENUM('aktif','nonaktif') NOT NULL DEFAULT 'aktif',
  created_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. TABEL PEGAWAI
-- ---------------------------------------------------------------------
CREATE TABLE pegawai (
  id_pegawai      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_cabang       INT UNSIGNED NOT NULL,
  nip             VARCHAR(20)  NOT NULL UNIQUE,
  nama_lengkap    VARCHAR(120) NOT NULL,
  jabatan         ENUM('manager','teller','customer_service','admin') NOT NULL,
  email           VARCHAR(120) NOT NULL UNIQUE,
  telepon         VARCHAR(20)  NOT NULL,
  status          ENUM('aktif','nonaktif') NOT NULL DEFAULT 'aktif',
  created_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_pegawai_cabang
    FOREIGN KEY (id_cabang) REFERENCES cabang(id_cabang)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. TABEL USERS (Autentikasi Aplikasi Laravel)
-- ---------------------------------------------------------------------
CREATE TABLE users (
  id_user         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_pegawai      INT UNSIGNED NULL UNIQUE,
  nama            VARCHAR(120) NOT NULL,
  email           VARCHAR(120) NOT NULL UNIQUE,
  password        VARCHAR(255) NOT NULL,
  role            ENUM('admin','manager','teller','cs') NOT NULL DEFAULT 'teller',
  is_active       TINYINT(1)   NOT NULL DEFAULT 1,
  remember_token  VARCHAR(100) NULL,
  created_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_users_pegawai
    FOREIGN KEY (id_pegawai) REFERENCES pegawai(id_pegawai)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 4. TABEL NASABAH
-- ---------------------------------------------------------------------
CREATE TABLE nasabah (
  id_nasabah      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nik             CHAR(16)     NOT NULL UNIQUE,
  nama_lengkap    VARCHAR(120) NOT NULL,
  tanggal_lahir   DATE         NOT NULL,
  jenis_kelamin   ENUM('L','P') NOT NULL,
  alamat          VARCHAR(255) NOT NULL,
  no_hp           VARCHAR(20)  NOT NULL,
  email           VARCHAR(120) NOT NULL UNIQUE,
  pekerjaan       VARCHAR(80)  NULL,
  status          ENUM('aktif','nonaktif','diblokir') NOT NULL DEFAULT 'aktif',
  created_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 5. TABEL JENIS_REKENING
-- ---------------------------------------------------------------------
CREATE TABLE jenis_rekening (
  id_jenis_rekening      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  kode_jenis             VARCHAR(15)   NOT NULL UNIQUE,
  nama_jenis             VARCHAR(80)   NOT NULL,
  setoran_awal_min       DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  saldo_min              DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  bunga_tahunan          DECIMAL(5,2)  NOT NULL DEFAULT 0.00,
  biaya_admin_bulanan    DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  limit_transfer_harian  DECIMAL(15,2) NOT NULL DEFAULT 50000000.00,
  deskripsi              VARCHAR(255)  NULL,
  created_at             TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at             TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_jenis_nominal CHECK (
    setoran_awal_min >= 0 AND saldo_min >= 0 AND bunga_tahunan >= 0 AND biaya_admin_bulanan >= 0
  )
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 6. TABEL REKENING
-- ---------------------------------------------------------------------
CREATE TABLE rekening (
  id_rekening        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_nasabah         INT UNSIGNED  NOT NULL,
  id_jenis_rekening  INT UNSIGNED  NOT NULL,
  id_cabang          INT UNSIGNED  NOT NULL,
  no_rekening        VARCHAR(20)   NOT NULL UNIQUE,
  saldo              DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  tanggal_buka       DATE          NOT NULL,
  status             ENUM('aktif','dibekukan','ditutup') NOT NULL DEFAULT 'aktif',
  created_at         TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at         TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_rekening_saldo CHECK (saldo >= 0),
  CONSTRAINT fk_rekening_nasabah
    FOREIGN KEY (id_nasabah) REFERENCES nasabah(id_nasabah)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_rekening_jenis
    FOREIGN KEY (id_jenis_rekening) REFERENCES jenis_rekening(id_jenis_rekening)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_rekening_cabang
    FOREIGN KEY (id_cabang) REFERENCES cabang(id_cabang)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 7. TABEL KARTU
-- ---------------------------------------------------------------------
CREATE TABLE kartu (
  id_kartu          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_rekening       INT UNSIGNED  NOT NULL,
  nomor_kartu       CHAR(16)      NOT NULL UNIQUE,
  jenis_kartu       ENUM('debit','kredit') NOT NULL DEFAULT 'debit',
  nama_pada_kartu   VARCHAR(80)   NOT NULL,
  tgl_kadaluarsa    DATE          NOT NULL,
  limit_harian      DECIMAL(15,2) NOT NULL DEFAULT 15000000.00,
  pin_hash          VARCHAR(255)  NOT NULL,
  status            ENUM('aktif','diblokir','kadaluarsa') NOT NULL DEFAULT 'aktif',
  created_at        TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at        TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_kartu_limit CHECK (limit_harian >= 0),
  CONSTRAINT fk_kartu_rekening
    FOREIGN KEY (id_rekening) REFERENCES rekening(id_rekening)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 8. TABEL BIAYA (Master Tarif Biaya)
-- ---------------------------------------------------------------------
CREATE TABLE biaya (
  id_biaya        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  kode_biaya      VARCHAR(20)   NOT NULL UNIQUE,
  nama_biaya      VARCHAR(100)  NOT NULL,
  jenis_biaya     ENUM('admin_bulanan','transfer_antar_bank','tarik_tunai','denda','kartu','lainnya') NOT NULL,
  nominal         DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  persentase      DECIMAL(5,2)  NOT NULL DEFAULT 0.00,
  keterangan      VARCHAR(255)  NULL,
  status          ENUM('aktif','nonaktif') NOT NULL DEFAULT 'aktif',
  created_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_biaya_nominal CHECK (nominal >= 0 AND persentase >= 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 9. TABEL TRANSAKSI
-- ---------------------------------------------------------------------
CREATE TABLE transaksi (
  id_transaksi       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_rekening        INT UNSIGNED  NOT NULL,
  id_pegawai         INT UNSIGNED  NULL,
  id_biaya           INT UNSIGNED  NULL,
  kode_transaksi     VARCHAR(30)   NOT NULL UNIQUE,
  jenis_transaksi    ENUM('setor','tarik','transfer_keluar','transfer_masuk','biaya_admin','bunga') NOT NULL,
  nominal            DECIMAL(15,2) NOT NULL,
  nominal_biaya      DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  keterangan         VARCHAR(255)  NULL,
  status             ENUM('berhasil','pending','gagal','dibatalkan') NOT NULL DEFAULT 'berhasil',
  tanggal_transaksi  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_at         TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at         TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_transaksi_nominal CHECK (nominal > 0 AND nominal_biaya >= 0),
  CONSTRAINT fk_transaksi_rekening
    FOREIGN KEY (id_rekening) REFERENCES rekening(id_rekening)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_transaksi_pegawai
    FOREIGN KEY (id_pegawai) REFERENCES pegawai(id_pegawai)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_transaksi_biaya
    FOREIGN KEY (id_biaya) REFERENCES biaya(id_biaya)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 10. TABEL TRANSFER
-- ---------------------------------------------------------------------
CREATE TABLE transfer (
  id_transfer          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_transaksi_keluar  INT UNSIGNED  NOT NULL UNIQUE,
  id_transaksi_masuk   INT UNSIGNED  NULL UNIQUE,
  id_rekening_asal     INT UNSIGNED  NOT NULL,
  no_rekening_tujuan   VARCHAR(25)   NOT NULL,
  bank_tujuan          VARCHAR(60)   NOT NULL DEFAULT 'NusaBank',
  nama_penerima        VARCHAR(120)  NOT NULL,
  nominal              DECIMAL(15,2) NOT NULL,
  biaya_admin          DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  jenis_transfer       ENUM('sesama_bank','antar_bank') NOT NULL DEFAULT 'sesama_bank',
  berita               VARCHAR(160)  NULL,
  status               ENUM('berhasil','pending','gagal') NOT NULL DEFAULT 'berhasil',
  tanggal_transfer     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_at           TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at           TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_transfer_nominal CHECK (nominal > 0 AND biaya_admin >= 0),
  CONSTRAINT fk_transfer_trx_keluar
    FOREIGN KEY (id_transaksi_keluar) REFERENCES transaksi(id_transaksi)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_transfer_trx_masuk
    FOREIGN KEY (id_transaksi_masuk) REFERENCES transaksi(id_transaksi)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_transfer_rekening_asal
    FOREIGN KEY (id_rekening_asal) REFERENCES rekening(id_rekening)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 11. TABEL MUTASI
-- ---------------------------------------------------------------------
CREATE TABLE mutasi (
  id_mutasi        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  id_rekening      INT UNSIGNED  NOT NULL,
  id_transaksi     INT UNSIGNED  NOT NULL,
  tipe_mutasi      ENUM('debit','kredit') NOT NULL,
  nominal          DECIMAL(15,2) NOT NULL,
  saldo_awal       DECIMAL(15,2) NOT NULL,
  saldo_akhir      DECIMAL(15,2) NOT NULL,
  keterangan       VARCHAR(255)  NULL,
  tanggal_mutasi   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_at       TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_mutasi_nominal CHECK (nominal > 0 AND saldo_awal >= 0 AND saldo_akhir >= 0),
  CONSTRAINT fk_mutasi_rekening
    FOREIGN KEY (id_rekening) REFERENCES rekening(id_rekening)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_mutasi_transaksi
    FOREIGN KEY (id_transaksi) REFERENCES transaksi(id_transaksi)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- INDEX TAMBAHAN UNTUK PERFORMA QUERY
-- ---------------------------------------------------------------------
CREATE INDEX idx_rekening_nasabah ON rekening(id_nasabah);
CREATE INDEX idx_rekening_status ON rekening(status);
CREATE INDEX idx_transaksi_rekening_tgl ON transaksi(id_rekening, tanggal_transaksi);
CREATE INDEX idx_transaksi_jenis_tgl ON transaksi(jenis_transaksi, tanggal_transaksi);
CREATE INDEX idx_mutasi_rekening_tgl ON mutasi(id_rekening, tanggal_mutasi);
CREATE INDEX idx_transfer_tanggal ON transfer(tanggal_transfer);

-- =====================================================================
-- DATA DUMMY (DML)
-- Password default semua akun users: "password"
-- =====================================================================

-- 1. Cabang
INSERT INTO cabang (kode_cabang, nama_cabang, alamat, kota, telepon, status) VALUES
('NB-BNA01', 'NusaBank KC Banda Aceh', 'Jl. Teuku Umar No. 45, Setui', 'Banda Aceh', '0651-41200', 'aktif'),
('NB-MDN01', 'NusaBank KC Medan Ringroad', 'Jl. Gagak Hitam No. 118, Medan Sunggal', 'Medan', '061-8456700', 'aktif'),
('NB-JKT01', 'NusaBank KC Jakarta Sudirman', 'Jl. Jend. Sudirman Kav. 52', 'Jakarta Selatan', '021-5152000', 'aktif');

-- 2. Pegawai
INSERT INTO pegawai (id_cabang, nip, nama_lengkap, jabatan, email, telepon, status) VALUES
(1, 'NIP-2023001', 'Rizky Pratama',   'admin',            'rizky.admin@nusabank.id',   '081260001001', 'aktif'),
(1, 'NIP-2023002', 'Ika Rahmawati',   'manager',          'ika.manager@nusabank.id',   '081260001002', 'aktif'),
(1, 'NIP-2024003', 'Farhan Maulana',  'teller',           'farhan.teller@nusabank.id', '081260001003', 'aktif'),
(2, 'NIP-2024004', 'Alip Hidayat',    'customer_service', 'alip.cs@nusabank.id',       '081260001004', 'aktif'),
(2, 'NIP-2024005', 'Naila Putri',     'teller',           'naila.teller@nusabank.id',  '081260001005', 'aktif'),
(3, 'NIP-2025006', 'Bima Santoso',    'manager',          'bima.manager@nusabank.id',  '081260001006', 'aktif');

-- 3. Users (bcrypt hash standar untuk "password")
INSERT INTO users (id_pegawai, nama, email, password, role, is_active) VALUES
(1, 'Rizky Pratama',  'admin@nusabank.id',   '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'admin',   1),
(2, 'Ika Rahmawati',  'ika@nusabank.id',     '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'manager', 1),
(3, 'Farhan Maulana', 'farhan@nusabank.id',  '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'teller',  1),
(4, 'Alip Hidayat',   'alip@nusabank.id',    '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'cs',      1),
(5, 'Naila Putri',    'naila@nusabank.id',   '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'teller',  1);

-- 4. Nasabah
INSERT INTO nasabah (nik, nama_lengkap, tanggal_lahir, jenis_kelamin, alamat, no_hp, email, pekerjaan, status) VALUES
('1171011205980001', 'Ahmad Fauzi',     '1998-05-12', 'L', 'Jl. Nyak Arief No. 12, Banda Aceh',     '085260110001', 'ahmad.fauzi@email.com',   'Software Engineer', 'aktif'),
('1171022408990002', 'Siti Aminah',     '1999-08-24', 'P', 'Jl. Sultan Iskandar Muda No. 8',      '085260110002', 'siti.aminah@email.com',   'Dokter Umum',       'aktif'),
('1271010303950003', 'Dedi Kurniawan',  '1995-03-03', 'L', 'Jl. Setiabudi No. 77, Medan',         '085260110003', 'dedi.k@email.com',        'Wiraswasta',        'aktif'),
('1271041911000004', 'Cut Nadia',       '2000-11-19', 'P', 'Jl. Dr. Mansyur No. 31, Medan',       '085260110004', 'cut.nadia@email.com',     'Akuntan',           'aktif'),
('3174011507920005', 'Hendra Wijaya',   '1992-07-15', 'L', 'Jl. Kemang Raya No. 20, Jakarta',     '085260110005', 'hendra.w@email.com',      'Manajer Proyek',    'aktif'),
('1171052801020006', 'Rania Azzahra',   '2002-01-28', 'P', 'Jl. Tgk. Daud Beureueh, Banda Aceh',  '085260110006', 'rania.a@email.com',       'Mahasiswa',         'aktif');

-- 5. Jenis Rekening
INSERT INTO jenis_rekening (kode_jenis, nama_jenis, setoran_awal_min, saldo_min, bunga_tahunan, biaya_admin_bulanan, limit_transfer_harian, deskripsi) VALUES
('TAB-REG', 'Nusa Tabungan Reguler', 100000.00,  50000.00, 1.50, 12000.00,  50000000.00, 'Tabungan harian untuk kebutuhan pribadi dengan kartu debit.'),
('TAB-BIS', 'Nusa Tabungan Bisnis',  1000000.00, 500000.00, 2.25, 25000.00, 250000000.00, 'Tabungan operasional usaha dengan limit transfer tinggi.'),
('TAB-PEL', 'Nusa Tabungan Pelajar', 25000.00,   10000.00, 1.00, 0.00,      10000000.00, 'Tabungan bebas biaya admin untuk pelajar dan mahasiswa.'),
('GIR-KOP', 'Nusa Giro Korporasi',   5000000.00, 1000000.00, 0.75, 50000.00, 500000000.00, 'Rekening giro untuk perusahaan dan transaksi volume besar.');

-- 6. Rekening (saldo awal sudah disinkronkan persis dengan mutasi terakhir di bawah)
INSERT INTO rekening (id_nasabah, id_jenis_rekening, id_cabang, no_rekening, saldo, tanggal_buka, status) VALUES
(1, 1, 1, '1001000001', 12493500.00, '2025-01-10', 'aktif'),
(2, 1, 1, '1001000002',  9200000.00, '2025-02-14', 'aktif'),
(3, 2, 2, '1002000003', 45000000.00, '2025-03-05', 'aktif'),
(4, 1, 2, '1002000004',  6500000.00, '2025-04-20', 'aktif'),
(5, 4, 3, '1003000005', 120000000.00,'2025-05-11', 'aktif'),
(6, 3, 1, '1001000006',  1850000.00, '2025-08-01', 'aktif');

-- 7. Kartu
INSERT INTO kartu (id_rekening, nomor_kartu, jenis_kartu, nama_pada_kartu, tgl_kadaluarsa, limit_harian, pin_hash, status) VALUES
(1, '5400111122220001', 'debit',  'AHMAD FAUZI',    '2029-01-31', 15000000.00, '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'aktif'),
(2, '5400111122220002', 'debit',  'SITI AMINAH',    '2029-02-28', 15000000.00, '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'aktif'),
(3, '5400111122220003', 'debit',  'DEDI KURNIAWAN', '2029-03-31', 50000000.00, '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'aktif'),
(3, '4100999988880003', 'kredit', 'DEDI KURNIAWAN', '2028-12-31', 30000000.00, '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'aktif'),
(4, '5400111122220004', 'debit',  'CUT NADIA',      '2029-04-30', 15000000.00, '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'aktif'),
(5, '5400111122220005', 'debit',  'HENDRA WIJAYA',  '2029-05-31', 100000000.00,'$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'aktif'),
(6, '5400111122220006', 'debit',  'RANIA AZZAHRA',  '2030-08-31',  5000000.00, '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'aktif');

-- 8. Biaya
INSERT INTO biaya (kode_biaya, nama_biaya, jenis_biaya, nominal, persentase, keterangan, status) VALUES
('BY-ADM-REG', 'Biaya Admin Tabungan Reguler', 'admin_bulanan',       12000.00, 0.00, 'Potongan rutin bulanan tabungan reguler', 'aktif'),
('BY-ADM-BIS', 'Biaya Admin Tabungan Bisnis',  'admin_bulanan',       25000.00, 0.00, 'Potongan rutin bulanan tabungan bisnis',  'aktif'),
('BY-TRF-ANT', 'Biaya Transfer Antar Bank',    'transfer_antar_bank',  6500.00, 0.00, 'Tarif BI-Fast / Online transfer ke bank lain', 'aktif'),
('BY-TRF-SES', 'Biaya Transfer Sesama Bank',   'lainnya',                 0.00, 0.00, 'Gratis transfer antar rekening NusaBank', 'aktif'),
('BY-TRK-ATM', 'Biaya Tarik Tunai ATM Bersama','tarik_tunai',          7500.00, 0.00, 'Tarik tunai melalui jaringan ATM lain',   'aktif'),
('BY-KRT-GNT', 'Biaya Ganti Kartu Rusak/Hilang','kartu',              25000.00, 0.00, 'Penerbitan ulang kartu debit/kredit',     'aktif');

-- 9. Transaksi (kronologis, konsisten dengan saldo akhir di tabel rekening)
INSERT INTO transaksi (id_rekening, id_pegawai, id_biaya, kode_transaksi, jenis_transaksi, nominal, nominal_biaya, keterangan, status, tanggal_transaksi) VALUES
-- Rek 1 (Ahmad Fauzi): 0 + 15.000.000 - 1.000.000 - (1.500.000 + 6.500) = 12.493.500
(1, 3, NULL, 'TRX-20261201-0001', 'setor',           15000000.00,    0.00, 'Setoran awal gaji Desember', 'berhasil', '2026-12-01 09:15:00'),
(1, NULL, 4, 'TRX-20261205-0002', 'transfer_keluar',  1000000.00,    0.00, 'Transfer ke Siti Aminah',    'berhasil', '2026-12-05 14:20:00'),
-- Rek 2 (Siti Aminah): 0 + 8.200.000 + 1.000.000 = 9.200.000
(2, 3, NULL, 'TRX-20261202-0003', 'setor',            8200000.00,    0.00, 'Setoran tunai di KC Banda Aceh', 'berhasil', '2026-12-02 10:30:00'),
(2, NULL, NULL, 'TRX-20261205-0004', 'transfer_masuk',1000000.00,    0.00, 'Transfer dari Ahmad Fauzi',      'berhasil', '2026-12-05 14:20:00'),
-- Rek 1 transfer antar bank
(1, NULL, 3, 'TRX-20261210-0005', 'transfer_keluar',  1500000.00, 6500.00, 'Transfer ke BCA - Pembayaran vendor', 'berhasil', '2026-12-10 16:45:00'),
-- Rek 3 (Dedi Kurniawan): 0 + 50.000.000 - 5.000.000 = 45.000.000
(3, 5, NULL, 'TRX-20261203-0006', 'setor',           50000000.00,    0.00, 'Setoran modal usaha',            'berhasil', '2026-12-03 11:00:00'),
(3, 5, NULL, 'TRX-20261212-0007', 'tarik',            5000000.00,    0.00, 'Penarikan tunai operasional',    'berhasil', '2026-12-12 13:10:00'),
-- Rek 4 (Cut Nadia): 0 + 6.500.000 = 6.500.000
(4, 5, NULL, 'TRX-20261204-0008', 'setor',            6500000.00,    0.00, 'Setoran tunai tabungan',         'berhasil', '2026-12-04 09:45:00'),
-- Rek 5 (Hendra Wijaya): 0 + 120.000.000 = 120.000.000
(5, 6, NULL, 'TRX-20261206-0009', 'setor',          120000000.00,    0.00, 'Setoran giro proyek Q4',         'berhasil', '2026-12-06 10:00:00'),
-- Rek 6 (Rania Azzahra): 0 + 1.850.000 = 1.850.000
(6, 3, NULL, 'TRX-20261208-0010', 'setor',            1850000.00,    0.00, 'Setoran uang saku bulanan',      'berhasil', '2026-12-08 15:05:00');

-- 10. Transfer
INSERT INTO transfer (id_transaksi_keluar, id_transaksi_masuk, id_rekening_asal, no_rekening_tujuan, bank_tujuan, nama_penerima, nominal, biaya_admin, jenis_transfer, berita, status, tanggal_transfer) VALUES
(2, 4,    1, '1001000002', 'NusaBank', 'Siti Aminah',  1000000.00,    0.00, 'sesama_bank', 'Patungan acara kampus', 'berhasil', '2026-12-05 14:20:00'),
(5, NULL, 1, '8820123456', 'BCA',      'CV Karya Jaya',1500000.00, 6500.00, 'antar_bank',  'Invoice #INV-2026-12',  'berhasil', '2026-12-10 16:45:00');

-- 11. Mutasi (saldo_akhir terakhir per rekening sama persis dengan tabel rekening.saldo)
INSERT INTO mutasi (id_rekening, id_transaksi, tipe_mutasi, nominal, saldo_awal, saldo_akhir, keterangan, tanggal_mutasi) VALUES
(1, 1, 'kredit',  15000000.00,         0.00,  15000000.00, 'Setoran awal gaji Desember',          '2026-12-01 09:15:00'),
(1, 2, 'debit',    1000000.00,  15000000.00,  14000000.00, 'Transfer keluar ke Siti Aminah',      '2026-12-05 14:20:00'),
(2, 3, 'kredit',   8200000.00,         0.00,   8200000.00, 'Setoran tunai di KC Banda Aceh',      '2026-12-02 10:30:00'),
(2, 4, 'kredit',   1000000.00,   8200000.00,   9200000.00, 'Transfer masuk dari Ahmad Fauzi',     '2026-12-05 14:20:00'),
(1, 5, 'debit',    1506500.00,  14000000.00,  12493500.00, 'Transfer antar bank + biaya Rp6.500', '2026-12-10 16:45:00'),
(3, 6, 'kredit',  50000000.00,         0.00,  50000000.00, 'Setoran modal usaha',                 '2026-12-03 11:00:00'),
(3, 7, 'debit',    5000000.00,  50000000.00,  45000000.00, 'Penarikan tunai operasional',         '2026-12-12 13:10:00'),
(4, 8, 'kredit',   6500000.00,         0.00,   6500000.00, 'Setoran tunai tabungan',              '2026-12-04 09:45:00'),
(5, 9, 'kredit', 120000000.00,         0.00, 120000000.00, 'Setoran giro proyek Q4',              '2026-12-06 10:00:00'),
(6,10, 'kredit',   1850000.00,         0.00,   1850000.00, 'Setoran uang saku bulanan',           '2026-12-08 15:05:00');