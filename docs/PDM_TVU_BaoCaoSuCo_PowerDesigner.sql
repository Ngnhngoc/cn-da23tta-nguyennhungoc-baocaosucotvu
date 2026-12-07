-- ============================================================================
-- SCRIPT SQL TỐI ƯU CHO SAP POWERDESIGNER (REVERSE ENGINEERING -> PDM)
-- Đồ án: Hệ thống Báo cáo Sự cố Cơ sở Vật chất - Trường Đại học Trà Vinh (TVU)
-- Hướng dẫn mở trong PowerDesigner:
--   1. Mở PowerDesigner -> File -> Reverse Engineer -> Database...
--   2. Chọn DBMS: MySQL 5.0 (hoặc MySQL 8.0 / ANSI Level 2) -> OK
--   3. Chọn "Using script files" -> Add file này -> OK
--   4. PowerDesigner tự động sinh toàn bộ bảng, PK, FK và đường nối quan hệ!
-- ============================================================================

CREATE TABLE KHUON_VIEN (
    ma_khuon_vien   INT NOT NULL AUTO_INCREMENT,
    ten_khuon_vien  VARCHAR(250) NOT NULL,
    ma_viet_tat     VARCHAR(50) NOT NULL,
    dia_chi         VARCHAR(500) NULL,
    mo_ta           VARCHAR(1000) NULL,
    dang_su_dung    TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (ma_khuon_vien)
);

CREATE TABLE DAY_NHA (
    ma_day_nha      INT NOT NULL AUTO_INCREMENT,
    ma_khuon_vien   INT NOT NULL,
    ten_day_nha     VARCHAR(250) NOT NULL,
    ma_toa          VARCHAR(50) NOT NULL,
    tong_so_tang    INT NOT NULL,
    dang_su_dung    TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (ma_day_nha),
    CONSTRAINT fk_daynha_khuonvien FOREIGN KEY (ma_khuon_vien)
        REFERENCES KHUON_VIEN (ma_khuon_vien)
);

CREATE TABLE PHONG_HOC (
    ma_phong_hoc     INT NOT NULL AUTO_INCREMENT,
    ma_day_nha       INT NOT NULL,
    so_phong         VARCHAR(50) NOT NULL,
    loai_phong       VARCHAR(50) NOT NULL,
    tang_so          INT NOT NULL,
    ma_qr_dinh_danh  VARCHAR(100) NOT NULL,
    so_may_lanh      INT NOT NULL DEFAULT 2,
    so_quat          INT NOT NULL DEFAULT 2,
    loai_quat        VARCHAR(50) NOT NULL DEFAULT 'Quat tran',
    so_tivi          INT NOT NULL DEFAULT 1,
    so_cong_hdmi     INT NOT NULL DEFAULT 1,
    so_bang_viet     INT NOT NULL DEFAULT 1,
    so_ban_sinh_vien INT NOT NULL DEFAULT 16,
    so_ban_giao_vien INT NOT NULL DEFAULT 1,
    so_may_tinh      INT NOT NULL DEFAULT 0,
    so_ban_phim      INT NOT NULL DEFAULT 0,
    so_cpu           INT NOT NULL DEFAULT 0,
    so_chuot         INT NOT NULL DEFAULT 0,
    dang_su_dung     TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (ma_phong_hoc),
    UNIQUE (ma_qr_dinh_danh),
    CONSTRAINT fk_phonghoc_daynha FOREIGN KEY (ma_day_nha)
        REFERENCES DAY_NHA (ma_day_nha)
);

CREATE TABLE THIET_BI (
    ma_thiet_bi            INT NOT NULL AUTO_INCREMENT,
    ma_phong_hoc           INT NOT NULL,
    ma_tai_san             VARCHAR(50) NOT NULL,
    ma_qr_thiet_bi         VARCHAR(100) NOT NULL,
    ten_thiet_bi           VARCHAR(150) NOT NULL,
    loai_thiet_bi          VARCHAR(80) NOT NULL,
    vi_tri_lap_dat         VARCHAR(150) NULL,
    ngay_lap_dat           DATE NULL,
    han_bao_hanh           DATE NULL,
    chu_ky_bao_tri_thang   INT NOT NULL DEFAULT 6,
    ngay_bao_tri_gan_nhat  DATE NULL,
    ngay_bao_tri_tiep_theo DATE NULL,
    trang_thai             VARCHAR(50) NOT NULL DEFAULT 'Hoat dong tot',
    ghi_chu                TEXT NULL,
    PRIMARY KEY (ma_thiet_bi),
    UNIQUE (ma_tai_san),
    UNIQUE (ma_qr_thiet_bi),
    CONSTRAINT fk_thietbi_phonghoc FOREIGN KEY (ma_phong_hoc)
        REFERENCES PHONG_HOC (ma_phong_hoc)
);

CREATE TABLE LICH_SU_BAO_TRI (
    ma_bao_tri      INT NOT NULL AUTO_INCREMENT,
    ma_thiet_bi     INT NOT NULL,
    loai_hoat_dong  VARCHAR(80) NOT NULL,
    ngay_thuc_hien  DATETIME NOT NULL,
    nguoi_thuc_hien VARCHAR(120) NULL,
    noi_dung        TEXT NOT NULL,
    chi_phi         DECIMAL(12,0) NOT NULL DEFAULT 0,
    ket_qua         VARCHAR(100) NOT NULL DEFAULT 'Hoan thanh',
    PRIMARY KEY (ma_bao_tri),
    CONSTRAINT fk_lichsubaotri_thietbi FOREIGN KEY (ma_thiet_bi)
        REFERENCES THIET_BI (ma_thiet_bi)
);

CREATE TABLE LOAI_SU_CO (
    ma_loai_su_co  INT NOT NULL AUTO_INCREMENT,
    ten_loai_su_co VARCHAR(200) NOT NULL,
    bieu_tuong     VARCHAR(100) NOT NULL,
    mo_ta_chi_tiet VARCHAR(1000) NULL,
    PRIMARY KEY (ma_loai_su_co)
);

CREATE TABLE NGUOI_DUNG (
    ma_nguoi_dung   INT NOT NULL AUTO_INCREMENT,
    ten_dang_nhap   VARCHAR(100) NOT NULL,
    ho_va_ten       VARCHAR(200) NOT NULL,
    email_tvu       VARCHAR(200) NOT NULL,
    so_dien_thoai   VARCHAR(50) NULL,
    mat_khau_ma_hoa VARCHAR(500) NOT NULL,
    vai_tro         VARCHAR(50) NOT NULL,
    lop_hoac_don_vi VARCHAR(200) NULL,
    avatar          VARCHAR(500) NULL,
    ngay_tao        DATETIME NOT NULL,
    dang_hoat_dong  TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (ma_nguoi_dung),
    UNIQUE (ten_dang_nhap),
    UNIQUE (email_tvu)
);

CREATE TABLE SU_CO (
    ma_su_co_id           INT NOT NULL AUTO_INCREMENT,
    ma_phieu_su_co        VARCHAR(100) NOT NULL,
    tieu_de               VARCHAR(300) NOT NULL,
    mo_ta_hu_hong         TEXT NOT NULL,
    ma_phong_hoc          INT NOT NULL,
    ma_thiet_bi           INT NULL,
    danh_sach_ma_thiet_bi TEXT NULL,
    ma_loai_su_co         INT NOT NULL,
    vi_tri_trong_phong    VARCHAR(250) NULL,
    muc_do_uu_tien        VARCHAR(50) NOT NULL DEFAULT 'Binh thuong',
    trang_thai            VARCHAR(50) NOT NULL DEFAULT 'Cho tiep nhan',
    nguoi_bao_cao_id      INT NOT NULL,
    ky_thuat_vien_id      INT NULL,
    ngay_gui_bao_cao      DATETIME NOT NULL,
    ngay_phan_cong        DATETIME NULL,
    ngay_hoan_thanh       DATETIME NULL,
    ngay_dong_phieu       DATETIME NULL,
    PRIMARY KEY (ma_su_co_id),
    UNIQUE (ma_phieu_su_co),
    CONSTRAINT fk_suco_phonghoc FOREIGN KEY (ma_phong_hoc)
        REFERENCES PHONG_HOC (ma_phong_hoc),
    CONSTRAINT fk_suco_thietbi FOREIGN KEY (ma_thiet_bi)
        REFERENCES THIET_BI (ma_thiet_bi),
    CONSTRAINT fk_suco_loaisuco FOREIGN KEY (ma_loai_su_co)
        REFERENCES LOAI_SU_CO (ma_loai_su_co),
    CONSTRAINT fk_suco_nguoibaocao FOREIGN KEY (nguoi_bao_cao_id)
        REFERENCES NGUOI_DUNG (ma_nguoi_dung),
    CONSTRAINT fk_suco_kythuatvien FOREIGN KEY (ky_thuat_vien_id)
        REFERENCES NGUOI_DUNG (ma_nguoi_dung)
);

CREATE TABLE HINH_ANH_SU_CO (
    ma_hinh_anh   INT NOT NULL AUTO_INCREMENT,
    ma_su_co_id   INT NOT NULL,
    duong_dan_anh VARCHAR(500) NOT NULL,
    loai_hinh_anh VARCHAR(50) NOT NULL,
    ngay_chup_anh DATETIME NOT NULL,
    nguoi_chup_id INT NOT NULL,
    PRIMARY KEY (ma_hinh_anh),
    CONSTRAINT fk_hinhanh_suco FOREIGN KEY (ma_su_co_id)
        REFERENCES SU_CO (ma_su_co_id),
    CONSTRAINT fk_hinhanh_nguoichup FOREIGN KEY (nguoi_chup_id)
        REFERENCES NGUOI_DUNG (ma_nguoi_dung)
);

CREATE TABLE LICH_SU_XU_LY (
    ma_lich_su         INT NOT NULL AUTO_INCREMENT,
    ma_su_co_id        INT NOT NULL,
    nguoi_thuc_hien_id INT NOT NULL,
    trang_thai_cu      VARCHAR(50) NULL,
    trang_thai_moi     VARCHAR(50) NOT NULL,
    noi_dung_ghi_chu   TEXT NOT NULL,
    thoi_gian_cap_nhat DATETIME NOT NULL,
    PRIMARY KEY (ma_lich_su),
    CONSTRAINT fk_lichsuxl_suco FOREIGN KEY (ma_su_co_id)
        REFERENCES SU_CO (ma_su_co_id),
    CONSTRAINT fk_lichsuxl_nguoidung FOREIGN KEY (nguoi_thuc_hien_id)
        REFERENCES NGUOI_DUNG (ma_nguoi_dung)
);

CREATE TABLE DANH_GIA_NGHIEM_THU (
    ma_danh_gia       INT NOT NULL AUTO_INCREMENT,
    ma_su_co_id       INT NOT NULL,
    nguoi_danh_gia_id INT NOT NULL,
    so_sao_hai_long   INT NOT NULL,
    y_kien_phan_hoi   TEXT NULL,
    ngay_danh_gia     DATETIME NOT NULL,
    PRIMARY KEY (ma_danh_gia),
    CONSTRAINT fk_danhgia_suco FOREIGN KEY (ma_su_co_id)
        REFERENCES SU_CO (ma_su_co_id),
    CONSTRAINT fk_danhgia_nguoidung FOREIGN KEY (nguoi_danh_gia_id)
        REFERENCES NGUOI_DUNG (ma_nguoi_dung)
);

CREATE TABLE THONG_BAO (
    ma_thong_bao       INT NOT NULL AUTO_INCREMENT,
    nguoi_nhan_id      INT NOT NULL,
    ma_su_co_id        INT NULL,
    tieu_de            VARCHAR(250) NOT NULL,
    noi_dung_thong_bao TEXT NOT NULL,
    da_doc             TINYINT(1) NOT NULL DEFAULT 0,
    ngay_gui           DATETIME NOT NULL,
    PRIMARY KEY (ma_thong_bao),
    CONSTRAINT fk_thongbao_nguoinhan FOREIGN KEY (nguoi_nhan_id)
        REFERENCES NGUOI_DUNG (ma_nguoi_dung),
    CONSTRAINT fk_thongbao_suco FOREIGN KEY (ma_su_co_id)
        REFERENCES SU_CO (ma_su_co_id)
);
