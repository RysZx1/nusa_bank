-- =====================================================================
-- NUSABANK - FITUR LANJUTAN SQL/DBMS
-- Proyek Akhir Mata Kuliah Aplikasi Basis Data - UUI (Kelompok 4)
-- Role 3 (Farhan): View, Function, Stored Procedure, Trigger,
--                  Query Analitik & Evaluasi EXPLAIN
-- Jalankan setelah 01_nusabank_schema_dan_data.sql
-- =====================================================================

USE nusabank_db;

-- ---------------------------------------------------------------------
-- 1. VIEWS
-- ---------------------------------------------------------------------

-- View 1: Ringkasan rekening nasabah lengkap
CREATE OR REPLACE VIEW v_ringkasan_rekening AS
SELECT
  r.id_rekening,
  r.no_rekening,
  n.nik,
  n.nama_lengkap AS nama_nasabah,
  jr.kode_jenis,
  jr.nama_jenis AS jenis_rekening,
  c.kode_cabang,
  c.nama_cabang,
  r.saldo,
  r.status AS status_rekening,
  r.tanggal_buka,
  COUNT(k.id_kartu) AS jumlah_kartu
FROM rekening r
JOIN nasabah n          ON r.id_nasabah = n.id_nasabah
JOIN jenis_rekening jr  ON r.id_jenis_rekening = jr.id_jenis_rekening
JOIN cabang c           ON r.id_cabang = c.id_cabang
LEFT JOIN kartu k       ON k.id_rekening = r.id_rekening
GROUP BY
  r.id_rekening, r.no_rekening, n.nik, n.nama_lengkap,
  jr.kode_jenis, jr.nama_jenis, c.kode_cabang, c.nama_cabang,
  r.saldo, r.status, r.tanggal_buka;

-- View 2: Mutasi rekening lengkap dengan detail transaksi
CREATE OR REPLACE VIEW v_mutasi_lengkap AS
SELECT
  m.id_mutasi,
  m.tanggal_mutasi,
  r.no_rekening,
  n.nama_lengkap AS nama_nasabah,
  t.kode_transaksi,
  t.jenis_transaksi,
  m.tipe_mutasi,
  m.nominal,
  m.saldo_awal,
  m.saldo_akhir,
  m.keterangan,
  COALESCE(p.nama_lengkap, 'Self-Service / Sistem') AS diproses_oleh
FROM mutasi m
JOIN rekening r   ON m.id_rekening = r.id_rekening
JOIN nasabah n    ON r.id_nasabah = n.id_nasabah
JOIN transaksi t  ON m.id_transaksi = t.id_transaksi
LEFT JOIN pegawai p ON t.id_pegawai = p.id_pegawai;

-- View 3: Rekap volume transaksi per cabang
CREATE OR REPLACE VIEW v_rekap_transaksi_cabang AS
SELECT
  c.id_cabang,
  c.kode_cabang,
  c.nama_cabang,
  COUNT(t.id_transaksi) AS total_transaksi,
  SUM(CASE WHEN t.jenis_transaksi IN ('setor','transfer_masuk','bunga') THEN t.nominal ELSE 0 END) AS total_uang_masuk,
  SUM(CASE WHEN t.jenis_transaksi IN ('tarik','transfer_keluar','biaya_admin') THEN t.nominal + t.nominal_biaya ELSE 0 END) AS total_uang_keluar,
  SUM(t.nominal_biaya) AS total_pendapatan_biaya
FROM cabang c
LEFT JOIN rekening r   ON r.id_cabang = c.id_cabang
LEFT JOIN transaksi t  ON t.id_rekening = r.id_rekening AND t.status = 'berhasil'
GROUP BY c.id_cabang, c.kode_cabang, c.nama_cabang;

-- ---------------------------------------------------------------------
-- 2. STORED FUNCTIONS
-- ---------------------------------------------------------------------
DELIMITER $$

-- Function 1: Menghitung total saldo seluruh rekening aktif milik nasabah
DROP FUNCTION IF EXISTS fn_total_saldo_nasabah$$
CREATE FUNCTION fn_total_saldo_nasabah(p_id_nasabah INT UNSIGNED)
RETURNS DECIMAL(15,2)
DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_total DECIMAL(15,2) DEFAULT 0.00;
  SELECT COALESCE(SUM(saldo), 0.00) INTO v_total
  FROM rekening
  WHERE id_nasabah = p_id_nasabah AND status = 'aktif';
  RETURN v_total;
END$$

-- Function 2: Mengambil tarif biaya transfer berdasarkan jenis transfer
DROP FUNCTION IF EXISTS fn_hitung_biaya_transfer$$
CREATE FUNCTION fn_hitung_biaya_transfer(p_jenis ENUM('sesama_bank','antar_bank'))
RETURNS DECIMAL(15,2)
DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_biaya DECIMAL(15,2) DEFAULT 0.00;
  IF p_jenis = 'antar_bank' THEN
    SELECT COALESCE(nominal, 6500.00) INTO v_biaya
    FROM biaya
    WHERE kode_biaya = 'BY-TRF-ANT' AND status = 'aktif'
    LIMIT 1;
  ELSE
    SET v_biaya = 0.00;
  END IF;
  RETURN v_biaya;
END$$

-- ---------------------------------------------------------------------
-- 3. STORED PROCEDURES (Dengan Transaksi ACID: START / COMMIT / ROLLBACK)
-- ---------------------------------------------------------------------

-- SP 1: Setor Tunai
DROP PROCEDURE IF EXISTS sp_setor_tunai$$
CREATE PROCEDURE sp_setor_tunai(
  IN p_id_rekening INT UNSIGNED,
  IN p_id_pegawai  INT UNSIGNED,
  IN p_nominal     DECIMAL(15,2),
  IN p_keterangan  VARCHAR(255)
)
BEGIN
  DECLARE v_saldo_awal  DECIMAL(15,2);
  DECLARE v_saldo_akhir DECIMAL(15,2);
  DECLARE v_status      VARCHAR(20);
  DECLARE v_kode_trx    VARCHAR(30);
  DECLARE v_id_trx      INT UNSIGNED;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  IF p_nominal <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nominal setor harus lebih besar dari 0.';
  END IF;

  START TRANSACTION;

  SELECT saldo, status INTO v_saldo_awal, v_status
  FROM rekening
  WHERE id_rekening = p_id_rekening
  FOR UPDATE;

  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rekening tidak ditemukan.';
  END IF;
  IF v_status <> 'aktif' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rekening tidak aktif.';
  END IF;

  SET v_saldo_akhir = v_saldo_awal + p_nominal;
  SET v_kode_trx = CONCAT('TRX-', DATE_FORMAT(NOW(), '%Y%m%d%H%i%s'), '-', LPAD(p_id_rekening, 3, '0'));

  INSERT INTO transaksi (id_rekening, id_pegawai, kode_transaksi, jenis_transaksi, nominal, nominal_biaya, keterangan, status)
  VALUES (p_id_rekening, p_id_pegawai, v_kode_trx, 'setor', p_nominal, 0.00, p_keterangan, 'berhasil');
  SET v_id_trx = LAST_INSERT_ID();

  UPDATE rekening SET saldo = v_saldo_akhir WHERE id_rekening = p_id_rekening;

  INSERT INTO mutasi (id_rekening, id_transaksi, tipe_mutasi, nominal, saldo_awal, saldo_akhir, keterangan)
  VALUES (p_id_rekening, v_id_trx, 'kredit', p_nominal, v_saldo_awal, v_saldo_akhir, p_keterangan);

  COMMIT;
END$$

-- SP 2: Tarik Tunai (validasi saldo minimum)
DROP PROCEDURE IF EXISTS sp_tarik_tunai$$
CREATE PROCEDURE sp_tarik_tunai(
  IN p_id_rekening INT UNSIGNED,
  IN p_id_pegawai  INT UNSIGNED,
  IN p_nominal     DECIMAL(15,2),
  IN p_keterangan  VARCHAR(255)
)
BEGIN
  DECLARE v_saldo_awal  DECIMAL(15,2);
  DECLARE v_saldo_akhir DECIMAL(15,2);
  DECLARE v_saldo_min   DECIMAL(15,2);
  DECLARE v_status      VARCHAR(20);
  DECLARE v_kode_trx    VARCHAR(30);
  DECLARE v_id_trx      INT UNSIGNED;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  IF p_nominal <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nominal tarik harus lebih besar dari 0.';
  END IF;

  START TRANSACTION;

  SELECT r.saldo, r.status, jr.saldo_min
  INTO v_saldo_awal, v_status, v_saldo_min
  FROM rekening r
  JOIN jenis_rekening jr ON r.id_jenis_rekening = jr.id_jenis_rekening
  WHERE r.id_rekening = p_id_rekening
  FOR UPDATE;

  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rekening tidak ditemukan.';
  END IF;
  IF v_status <> 'aktif' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rekening tidak aktif.';
  END IF;
  IF (v_saldo_awal - p_nominal) < v_saldo_min THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Saldo tidak mencukupi (dibawah saldo minimum rekening).';
  END IF;

  SET v_saldo_akhir = v_saldo_awal - p_nominal;
  SET v_kode_trx = CONCAT('TRX-', DATE_FORMAT(NOW(), '%Y%m%d%H%i%s'), '-', LPAD(p_id_rekening, 3, '0'));

  INSERT INTO transaksi (id_rekening, id_pegawai, kode_transaksi, jenis_transaksi, nominal, nominal_biaya, keterangan, status)
  VALUES (p_id_rekening, p_id_pegawai, v_kode_trx, 'tarik', p_nominal, 0.00, p_keterangan, 'berhasil');
  SET v_id_trx = LAST_INSERT_ID();

  UPDATE rekening SET saldo = v_saldo_akhir WHERE id_rekening = p_id_rekening;

  INSERT INTO mutasi (id_rekening, id_transaksi, tipe_mutasi, nominal, saldo_awal, saldo_akhir, keterangan)
  VALUES (p_id_rekening, v_id_trx, 'debit', p_nominal, v_saldo_awal, v_saldo_akhir, p_keterangan);

  COMMIT;
END$$

-- SP 3: Transfer Sesama NusaBank (atomik: potong pengirim + tambah penerima + catat transfer + mutasi)
DROP PROCEDURE IF EXISTS sp_transfer_sesama_bank$$
CREATE PROCEDURE sp_transfer_sesama_bank(
  IN p_no_rek_asal   VARCHAR(20),
  IN p_no_rek_tujuan VARCHAR(20),
  IN p_nominal       DECIMAL(15,2),
  IN p_berita        VARCHAR(160)
)
BEGIN
  DECLARE v_id_asal     INT UNSIGNED;
  DECLARE v_id_tujuan   INT UNSIGNED;
  DECLARE v_saldo_asal  DECIMAL(15,2);
  DECLARE v_saldo_tuj   DECIMAL(15,2);
  DECLARE v_min_asal    DECIMAL(15,2);
  DECLARE v_stat_asal   VARCHAR(20);
  DECLARE v_stat_tuj    VARCHAR(20);
  DECLARE v_nama_tuj    VARCHAR(120);
  DECLARE v_trx_out     INT UNSIGNED;
  DECLARE v_trx_in      INT UNSIGNED;
  DECLARE v_stamp       VARCHAR(14);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  IF p_nominal <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nominal transfer harus lebih besar dari 0.';
  END IF;
  IF p_no_rek_asal = p_no_rek_tujuan THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rekening asal dan tujuan tidak boleh sama.';
  END IF;

  START TRANSACTION;

  SELECT r.id_rekening, r.saldo, r.status, jr.saldo_min
  INTO v_id_asal, v_saldo_asal, v_stat_asal, v_min_asal
  FROM rekening r
  JOIN jenis_rekening jr ON r.id_jenis_rekening = jr.id_jenis_rekening
  WHERE r.no_rekening = p_no_rek_asal
  FOR UPDATE;

  SELECT r.id_rekening, r.saldo, r.status, n.nama_lengkap
  INTO v_id_tujuan, v_saldo_tuj, v_stat_tuj, v_nama_tuj
  FROM rekening r
  JOIN nasabah n ON r.id_nasabah = n.id_nasabah
  WHERE r.no_rekening = p_no_rek_tujuan
  FOR UPDATE;

  IF v_id_asal IS NULL OR v_id_tujuan IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rekening asal atau tujuan tidak ditemukan.';
  END IF;
  IF v_stat_asal <> 'aktif' OR v_stat_tuj <> 'aktif' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Kedua rekening harus berstatus aktif.';
  END IF;
  IF (v_saldo_asal - p_nominal) < v_min_asal THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Saldo pengirim tidak mencukupi.';
  END IF;

  SET v_stamp = DATE_FORMAT(NOW(), '%Y%m%d%H%i%s');

  -- Catat transaksi keluar
  INSERT INTO transaksi (id_rekening, kode_transaksi, jenis_transaksi, nominal, nominal_biaya, keterangan, status)
  VALUES (v_id_asal, CONCAT('TRF-OUT-', v_stamp, '-', v_id_asal), 'transfer_keluar', p_nominal, 0.00, CONCAT('Transfer ke ', p_no_rek_tujuan, ' - ', p_berita), 'berhasil');
  SET v_trx_out = LAST_INSERT_ID();

  -- Catat transaksi masuk
  INSERT INTO transaksi (id_rekening, kode_transaksi, jenis_transaksi, nominal, nominal_biaya, keterangan, status)
  VALUES (v_id_tujuan, CONCAT('TRF-IN-', v_stamp, '-', v_id_tujuan), 'transfer_masuk', p_nominal, 0.00, CONCAT('Transfer dari ', p_no_rek_asal, ' - ', p_berita), 'berhasil');
  SET v_trx_in = LAST_INSERT_ID();

  -- Catat detail transfer
  INSERT INTO transfer (id_transaksi_keluar, id_transaksi_masuk, id_rekening_asal, no_rekening_tujuan, bank_tujuan, nama_penerima, nominal, biaya_admin, jenis_transfer, berita, status)
  VALUES (v_trx_out, v_trx_in, v_id_asal, p_no_rek_tujuan, 'NusaBank', v_nama_tuj, p_nominal, 0.00, 'sesama_bank', p_berita, 'berhasil');

  -- Update saldo kedua rekening
  UPDATE rekening SET saldo = v_saldo_asal - p_nominal WHERE id_rekening = v_id_asal;
  UPDATE rekening SET saldo = v_saldo_tuj + p_nominal  WHERE id_rekening = v_id_tujuan;

  -- Catat mutasi debit & kredit
  INSERT INTO mutasi (id_rekening, id_transaksi, tipe_mutasi, nominal, saldo_awal, saldo_akhir, keterangan)
  VALUES (v_id_asal, v_trx_out, 'debit', p_nominal, v_saldo_asal, v_saldo_asal - p_nominal, CONCAT('Transfer ke ', v_nama_tuj));

  INSERT INTO mutasi (id_rekening, id_transaksi, tipe_mutasi, nominal, saldo_awal, saldo_akhir, keterangan)
  VALUES (v_id_tujuan, v_trx_in, 'kredit', p_nominal, v_saldo_tuj, v_saldo_tuj + p_nominal, CONCAT('Transfer dari ', p_no_rek_asal));

  COMMIT;
END$$

-- ---------------------------------------------------------------------
-- 4. TRIGGERS
-- ---------------------------------------------------------------------

-- Trigger 1: Cegah saldo negatif pada update langsung ke tabel rekening
DROP TRIGGER IF EXISTS trg_cek_saldo_non_negatif$$
CREATE TRIGGER trg_cek_saldo_non_negatif
BEFORE UPDATE ON rekening
FOR EACH ROW
BEGIN
  IF NEW.saldo < 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Saldo rekening tidak boleh bernilai negatif.';
  END IF;
END$$

-- Trigger 2: Otomatis blokir/tandai kadaluarsa kartu jika tanggal lewat saat insert/update
DROP TRIGGER IF EXISTS trg_validasi_status_kartu$$
CREATE TRIGGER trg_validasi_status_kartu
BEFORE INSERT ON kartu
FOR EACH ROW
BEGIN
  IF NEW.tgl_kadaluarsa < CURDATE() THEN
    SET NEW.status = 'kadaluarsa';
  END IF;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- 5. QUERY PENGUJIAN & ANALITIK (Untuk Screenshot Farhan & BAB VI Ika)
-- ---------------------------------------------------------------------

-- A. Uji View
SELECT * FROM v_ringkasan_rekening ORDER BY saldo DESC;
SELECT * FROM v_mutasi_lengkap ORDER BY tanggal_mutasi DESC LIMIT 10;
SELECT * FROM v_rekap_transaksi_cabang;

-- B. Uji Function
SELECT
  id_nasabah,
  nama_lengkap,
  fn_total_saldo_nasabah(id_nasabah) AS total_saldo_aktif
FROM nasabah;

SELECT
  fn_hitung_biaya_transfer('sesama_bank') AS biaya_sesama_bank,
  fn_hitung_biaya_transfer('antar_bank')  AS biaya_antar_bank;

-- C. Query Subquery: Nasabah dengan saldo di atas rata-rata
SELECT n.nama_lengkap, r.no_rekening, r.saldo
FROM rekening r
JOIN nasabah n ON r.id_nasabah = n.id_nasabah
WHERE r.saldo > (SELECT AVG(saldo) FROM rekening)
ORDER BY r.saldo DESC;

-- D. Evaluasi Performa Query (EXPLAIN untuk BAB VI)
EXPLAIN SELECT m.tanggal_mutasi, m.tipe_mutasi, m.nominal, m.saldo_akhir
FROM mutasi m
WHERE m.id_rekening = 1
ORDER BY m.tanggal_mutasi DESC;

-- E. Contoh pemanggilan Stored Procedure (hapus komentar jika ingin tes live)
-- CALL sp_setor_tunai(6, 3, 250000.00, 'Tes setor tunai via SP');
-- CALL sp_tarik_tunai(6, 3, 100000.00, 'Tes tarik tunai via SP');
-- CALL sp_transfer_sesama_bank('1001000001', '1001000006', 150000.00, 'Uang buku');