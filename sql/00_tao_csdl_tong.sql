/* =====================================================================
   FitLife Hub - CSC12002 - Nhóm ADB.24C03.09 (Clean4rchitecture)
   00_tao_csdl_tong.sql: tạo CSDL nền với 25 bảng dbo theo GĐ1; sql/10 thêm goi_chi_nhanh và sql/30 thêm khung_pt, bản tích hợp có 27 bảng dbo.

   Đây là trạng thái NỀN (TRƯỚC tối ưu): chỉ có PK, UNIQUE, FK, CHECK của
   mức logic. Chỉ mục giải pháp, partition, trigger, thủ tục nằm ở script
   từng vấn đề (VĐ1..VĐ5) để đo được TRƯỚC/SAU.

   Thứ tự tạo bảng cũng là thứ tự sinh dữ liệu theo khóa ngoại
   (xem docs/THU_TU_SINH_DU_LIEU.md).
   Chạy: sqlcmd -S localhost\SQLEXPRESS -E -C -f 65001 -i sql\00_tao_csdl_tong.sql
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
USE master;
GO
IF DB_ID(N'FitLifeHub') IS NOT NULL
    THROW 50001, N'CSDL FitLifeHub đã tồn tại. Hãy chọn tên CSDL mới.', 1;
GO
CREATE DATABASE FitLifeHub COLLATE Vietnamese_100_CI_AS;
GO
ALTER DATABASE FitLifeHub SET RECOVERY SIMPLE;
GO
USE FitLifeHub;
GO

/* ---------- Tầng 1: bảng không có khóa ngoại ---------- */
CREATE TABLE dbo.chi_nhanh (
    ma_cn                 VARCHAR(20)    NOT NULL CONSTRAINT QT_KT01 PRIMARY KEY,
    ten_cn                NVARCHAR(100)  NOT NULL,
    dia_chi               NVARCHAR(255)  NOT NULL,
    quan_huyen            NVARCHAR(100)  NULL,
    thanh_pho             NVARCHAR(100)  NULL,
    sdt                   VARCHAR(15)    NULL,
    gio_mo_cua            TIME(0)        NOT NULL,
    gio_dong_cua          TIME(0)        NULL,
    suc_chua              INT            NOT NULL,
    muc_hoa_hong_moi_buoi DECIMAL(12,0)  NOT NULL,
    CONSTRAINT QT_CK01 CHECK (gio_dong_cua IS NULL OR gio_mo_cua < gio_dong_cua),
    CONSTRAINT QT_CK14 CHECK (suc_chua > 0),
    CONSTRAINT QT_CK15 CHECK (muc_hoa_hong_moi_buoi >= 0)
);
CREATE TABLE dbo.dich_vu (
    ma_dv  VARCHAR(20)   NOT NULL CONSTRAINT QT_KT09 PRIMARY KEY,
    ten_dv NVARCHAR(100) NOT NULL CONSTRAINT QT_KT10 UNIQUE,
    mo_ta  NVARCHAR(500) NULL
);
CREATE TABLE dbo.san_pham (
    ma_sp   VARCHAR(20)   NOT NULL CONSTRAINT QT_KT11 PRIMARY KEY,
    ten_sp  NVARCHAR(100) NOT NULL,
    loai_sp VARCHAR(30)   NOT NULL CONSTRAINT QT_CK11 CHECK (loai_sp IN ('whey_protein','binh_nuoc','tham_yoga','phu_kien')),
    gia_ban DECIMAL(12,0) NOT NULL CONSTRAINT QT_CK03 CHECK (gia_ban > 0),
    mo_ta   NVARCHAR(500) NULL
);
CREATE TABLE dbo.hoi_vien (
    ma_hv        VARCHAR(20)   NOT NULL CONSTRAINT HV_KT01_hoi_vien PRIMARY KEY,
    ho_ten       NVARCHAR(100) NOT NULL,
    sdt          VARCHAR(15)   NOT NULL CONSTRAINT RB01_hv_sdt UNIQUE,
    email        NVARCHAR(100) NULL,
    cccd         VARCHAR(20)   NOT NULL CONSTRAINT RB01_hv_cccd UNIQUE,
    gioi_tinh    VARCHAR(10)   NOT NULL CHECK (gioi_tinh IN ('nam','nu','khac')),
    ngay_sinh    DATE          NOT NULL,
    ngay_dang_ky DATE          NOT NULL,
    trang_thai   VARCHAR(20)   NOT NULL CHECK (trang_thai IN ('hoat_dong','khoa')),
    CONSTRAINT RB02_hv_tuoi CHECK (ngay_sinh < ngay_dang_ky AND DATEADD(YEAR, 16, ngay_sinh) <= ngay_dang_ky)
);
CREATE UNIQUE INDEX ux_hoi_vien_email ON dbo.hoi_vien(email) WHERE email IS NOT NULL;
CREATE TABLE dbo.goi_dich_vu (
    ma_goi         VARCHAR(20)   NOT NULL CONSTRAINT HV_KT01_goi PRIMARY KEY,
    ten_goi        NVARCHAR(100) NOT NULL,
    loai           VARCHAR(20)   NOT NULL CHECK (loai IN ('gym','yoga','groupx','pt_1_1','spa')),
    thoi_han_thang INT           NULL CHECK (thoi_han_thang IN (3,6,12)),
    so_buoi_pt     INT           NULL,
    gia_tien       DECIMAL(12,0) NOT NULL CHECK (gia_tien >= 0),
    dang_ban       BIT           NOT NULL DEFAULT 1,
    CONSTRAINT RB04_goi_pt CHECK ((loai = 'pt_1_1' AND so_buoi_pt > 0) OR (loai <> 'pt_1_1' AND so_buoi_pt IS NULL))
);
CREATE TABLE dbo.hang_thanh_vien (
    ma_hang            VARCHAR(20)   NOT NULL CONSTRAINT HD_KT06 PRIMARY KEY CONSTRAINT HD_CK16 CHECK (ma_hang IN ('silver','gold','platinum')),
    ten_hang           NVARCHAR(50)  NOT NULL CONSTRAINT HD_KT07 UNIQUE,
    nguong_chi_tieu_tu DECIMAL(12,0) NOT NULL CONSTRAINT HD_KT08 UNIQUE CONSTRAINT HD_CK15 CHECK (nguong_chi_tieu_tu >= 0)
);
CREATE TABLE dbo.loyalty_job (
    ten_job        VARCHAR(50) NOT NULL CONSTRAINT HD_KT10 PRIMARY KEY,
    xu_ly_den_ngay DATE        NOT NULL
);
GO

/* ---------- Tầng 2: phụ thuộc tầng 1 ---------- */
CREATE TABLE dbo.chi_nhanh_dich_vu (
    ma_cn VARCHAR(20) NOT NULL CONSTRAINT QT_FK06 REFERENCES dbo.chi_nhanh(ma_cn),
    ma_dv VARCHAR(20) NOT NULL CONSTRAINT QT_FK07 REFERENCES dbo.dich_vu(ma_dv),
    ngay_bat_dau DATE NULL CONSTRAINT DF_chi_nhanh_dich_vu_ngay DEFAULT (CONVERT(DATE,SYSDATETIME())),
    CONSTRAINT QT_KT08 PRIMARY KEY (ma_cn, ma_dv)
);
CREATE TABLE dbo.nhan_vien (
    ma_nv          VARCHAR(20)   NOT NULL CONSTRAINT QT_KT02 PRIMARY KEY,
    ho_ten         NVARCHAR(100) NOT NULL,
    ngay_sinh      DATE          NULL,
    gioi_tinh      VARCHAR(10)   NULL CONSTRAINT QT_CK09 CHECK (gioi_tinh IN ('nam','nu','khac')),
    cccd           VARCHAR(20)   NULL,
    sdt            VARCHAR(15)   NULL,
    email          VARCHAR(100)  NULL,
    chuc_vu        VARCHAR(20)   NOT NULL CONSTRAINT QT_CK07 CHECK (chuc_vu IN ('hlv','le_tan','quan_ly_cn','ban_hang')),
    luong_co_ban   DECIMAL(12,0) NOT NULL CONSTRAINT QT_CK02 CHECK (luong_co_ban >= 0),
    ngay_vao_lam   DATE          NOT NULL,
    trang_thai     VARCHAR(20)   NOT NULL CONSTRAINT QT_CK08 CHECK (trang_thai IN ('dang_lam','nghi_viec')),
    ma_cn_hien_tai VARCHAR(20)   NULL CONSTRAINT QT_FK01 REFERENCES dbo.chi_nhanh(ma_cn),
    CONSTRAINT RB_Q12_nghi_viec CHECK (trang_thai <> 'nghi_viec' OR ma_cn_hien_tai IS NULL)
);
CREATE UNIQUE INDEX QT_KT05 ON dbo.nhan_vien(cccd)  WHERE cccd  IS NOT NULL;
CREATE UNIQUE INDEX QT_KT06 ON dbo.nhan_vien(email) WHERE email IS NOT NULL;
CREATE TABLE dbo.ton_kho (
    ma_sp        VARCHAR(20) NOT NULL CONSTRAINT QT_FK04_tk_sp REFERENCES dbo.san_pham(ma_sp),
    ma_cn        VARCHAR(20) NOT NULL CONSTRAINT QT_FK04_tk_cn REFERENCES dbo.chi_nhanh(ma_cn),
    so_luong     INT         NOT NULL CONSTRAINT QT_CK04 CHECK (so_luong >= 0),
    muc_canh_bao INT         NOT NULL DEFAULT 10,
    CONSTRAINT QT_KT07 PRIMARY KEY (ma_sp, ma_cn)
);
CREATE TABLE dbo.cua_kiem_soat (
    ma_cua        VARCHAR(20)   NOT NULL CONSTRAINT HV_KT01_cua PRIMARY KEY,
    ma_cn         VARCHAR(20)   NOT NULL CONSTRAINT HV_FK04 REFERENCES dbo.chi_nhanh(ma_cn),
    ten_cua       NVARCHAR(100) NOT NULL,
    loai_thiet_bi VARCHAR(20)   NOT NULL CHECK (loai_thiet_bi IN ('qr','the_tu')),
    trang_thai    VARCHAR(20)   NOT NULL CHECK (trang_thai IN ('hoat_dong','ngung'))
);
CREATE TABLE dbo.loyalty_hoi_vien (
    ma_hv              VARCHAR(20)   NOT NULL CONSTRAINT HD_KT09 PRIMARY KEY CONSTRAINT HD_FK09 REFERENCES dbo.hoi_vien(ma_hv),
    tong_chi_tieu_12t  DECIMAL(12,0) NOT NULL DEFAULT 0 CONSTRAINT HD_CK17 CHECK (tong_chi_tieu_12t >= 0),
    diem_tich_luy      INT           NOT NULL DEFAULT 0 CONSTRAINT HD_CK18 CHECK (diem_tich_luy >= 0),
    ma_hang            VARCHAR(20)   NOT NULL CONSTRAINT HD_FK10 REFERENCES dbo.hang_thanh_vien(ma_hang),
    thoi_gian_cap_nhat DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME()
);
CREATE TABLE dbo.doanh_thu_ngay (
    ma_cn          VARCHAR(20)   NOT NULL CONSTRAINT HD_FK13 REFERENCES dbo.chi_nhanh(ma_cn),
    ngay_doanh_thu DATE          NOT NULL,
    loai_dich_vu   VARCHAR(20)   NOT NULL CONSTRAINT HD_CK23 CHECK (loai_dich_vu IN ('gym','yoga','groupx','pt_1_1','spa','san_pham')),
    tong_doanh_thu DECIMAL(12,0) NOT NULL DEFAULT 0,
    so_hoa_don     INT           NOT NULL DEFAULT 0,
    CONSTRAINT HD_KT13 PRIMARY KEY (ma_cn, ngay_doanh_thu, loai_dich_vu),
    CONSTRAINT HD_CK24 CHECK (tong_doanh_thu >= 0 AND so_hoa_don >= 0)
);
GO

/* ---------- Tầng 3: phụ thuộc nhan_vien, hoi_vien ---------- */
CREATE TABLE dbo.lich_su_cong_tac (
    ma_ls         VARCHAR(20)   NOT NULL CONSTRAINT QT_KT03 PRIMARY KEY,
    ma_nv         VARCHAR(20)   NOT NULL CONSTRAINT QT_FK02 REFERENCES dbo.nhan_vien(ma_nv),
    ma_cn         VARCHAR(20)   NOT NULL CONSTRAINT QT_FK03 REFERENCES dbo.chi_nhanh(ma_cn),
    tu_ngay       DATE          NOT NULL,
    den_ngay      DATE          NULL,
    chuc_vu       VARCHAR(20)   NOT NULL CONSTRAINT QT_CK07_ls CHECK (chuc_vu IN ('hlv','le_tan','quan_ly_cn','ban_hang')),
    loai_thay_doi VARCHAR(20)   NOT NULL CONSTRAINT QT_CK10 CHECK (loai_thay_doi IN ('tuyen_moi','dieu_chuyen','nghi_viec')),
    ghi_chu       NVARCHAR(255) NULL,
    CONSTRAINT QT_KT04 UNIQUE (ma_nv, tu_ngay),
    CONSTRAINT QT_CK05 CHECK (den_ngay IS NULL OR den_ngay > tu_ngay)
);
CREATE TABLE dbo.hlv (
    ma_nv      VARCHAR(20)   NOT NULL CONSTRAINT PT_KT01 PRIMARY KEY CONSTRAINT PT_FK01 REFERENCES dbo.nhan_vien(ma_nv),
    chuyen_mon NVARCHAR(100) NOT NULL
);
CREATE TABLE dbo.hoa_don (
    ma_hd           VARCHAR(20)   NOT NULL CONSTRAINT HD_KT01 PRIMARY KEY,
    ngay_lap        DATE          NOT NULL,
    ma_hv           VARCHAR(20)   NOT NULL CONSTRAINT HD_FK01 REFERENCES dbo.hoi_vien(ma_hv),
    ma_cn           VARCHAR(20)   NOT NULL CONSTRAINT HD_FK02 REFERENCES dbo.chi_nhanh(ma_cn),
    ma_nv           VARCHAR(20)   NOT NULL CONSTRAINT HD_FK03 REFERENCES dbo.nhan_vien(ma_nv),
    tong_tien       DECIMAL(12,0) NOT NULL DEFAULT 0,
    giam_gia        DECIMAL(12,0) NOT NULL DEFAULT 0,
    tong_thanh_toan DECIMAL(12,0) NOT NULL,
    trang_thai      VARCHAR(20)   NOT NULL DEFAULT 'chua_thanh_toan' CONSTRAINT HD_CK03 CHECK (trang_thai IN ('chua_thanh_toan','da_thanh_toan','da_huy')),
    ly_do_huy       NVARCHAR(255) NULL,
    thoi_gian_huy   DATETIME2(0)  NULL,
    CONSTRAINT HD_CK01 CHECK (tong_tien >= 0 AND giam_gia >= 0 AND giam_gia <= tong_tien),
    CONSTRAINT HD_CK02 CHECK (tong_thanh_toan = tong_tien - giam_gia),
    CONSTRAINT HD_CK04 CHECK ((trang_thai = 'da_huy' AND ly_do_huy IS NOT NULL AND thoi_gian_huy IS NOT NULL)
                           OR (trang_thai <> 'da_huy' AND ly_do_huy IS NULL AND thoi_gian_huy IS NULL))
);
GO

/* ---------- Tầng 4: phụ thuộc hoa_don ---------- */
CREATE TABLE dbo.chi_tiet_hoa_don (
    ma_cthd    VARCHAR(20)   NOT NULL CONSTRAINT HD_KT02 PRIMARY KEY,
    ma_hd      VARCHAR(20)   NOT NULL CONSTRAINT HD_FK04 REFERENCES dbo.hoa_don(ma_hd),
    stt        INT           NOT NULL CONSTRAINT HD_CK05 CHECK (stt >= 1),
    loai_dong  VARCHAR(20)   NOT NULL CONSTRAINT HD_CK09 CHECK (loai_dong IN ('goi','san_pham')),
    ma_goi     VARCHAR(20)   NULL CONSTRAINT HD_FK05 REFERENCES dbo.goi_dich_vu(ma_goi),
    ma_sp      VARCHAR(20)   NULL CONSTRAINT HD_FK06 REFERENCES dbo.san_pham(ma_sp),
    so_luong   INT           NOT NULL CONSTRAINT HD_CK06 CHECK (so_luong > 0),
    don_gia    DECIMAL(12,0) NOT NULL,
    thanh_tien DECIMAL(12,0) NOT NULL,
    CONSTRAINT HD_KT03 UNIQUE (ma_hd, stt),
    CONSTRAINT HD_CK07 CHECK (don_gia >= 0 AND thanh_tien >= 0),
    CONSTRAINT HD_CK08 CHECK (thanh_tien = so_luong * don_gia),
    CONSTRAINT HD_CK10 CHECK ((loai_dong = 'goi' AND ma_goi IS NOT NULL AND ma_sp IS NULL)
                           OR (loai_dong = 'san_pham' AND ma_sp IS NOT NULL AND ma_goi IS NULL)),
    CONSTRAINT HD_CK11 CHECK (loai_dong <> 'goi' OR so_luong = 1)
);
CREATE TABLE dbo.thanh_toan (
    ma_thanh_toan        VARCHAR(20)   NOT NULL CONSTRAINT HD_KT04 PRIMARY KEY,
    ma_hd                VARCHAR(20)   NOT NULL CONSTRAINT HD_FK08 REFERENCES dbo.hoa_don(ma_hd),
    hinh_thuc            VARCHAR(20)   NOT NULL CONSTRAINT HD_CK12 CHECK (hinh_thuc IN ('tien_mat','vnpay','the')),
    so_tien              DECIMAL(12,0) NOT NULL CONSTRAINT HD_CK14 CHECK (so_tien >= 0),
    thoi_gian_thanh_toan DATETIME2(0)  NOT NULL,
    trang_thai           VARCHAR(20)   NOT NULL CONSTRAINT HD_CK13 CHECK (trang_thai IN ('thanh_cong','that_bai','da_hoan')),
    ma_giao_dich_ngoai   VARCHAR(50)   NULL
);
CREATE UNIQUE INDEX HD_KT05 ON dbo.thanh_toan(ma_giao_dich_ngoai) WHERE ma_giao_dich_ngoai IS NOT NULL;
CREATE TABLE dbo.lich_su_diem (
    ma_ls_diem    VARCHAR(20)  NOT NULL CONSTRAINT HD_KT11 PRIMARY KEY,
    ma_hv         VARCHAR(20)  NOT NULL CONSTRAINT HD_FK11 REFERENCES dbo.hoi_vien(ma_hv),
    ma_hd         VARCHAR(20)  NULL CONSTRAINT HD_FK12 REFERENCES dbo.hoa_don(ma_hd),
    diem_thay_doi INT          NOT NULL CONSTRAINT HD_CK20 CHECK (diem_thay_doi <> 0),
    ly_do         VARCHAR(30)  NOT NULL CONSTRAINT HD_CK19 CHECK (ly_do IN ('tich_diem','hoan_diem','dieu_chinh_tay')),
    thoi_gian     DATETIME2(0) NOT NULL,
    CONSTRAINT HD_KT12 UNIQUE (ma_hd, ly_do),
    CONSTRAINT HD_CK21 CHECK ((ly_do = 'tich_diem' AND diem_thay_doi > 0) OR (ly_do = 'hoan_diem' AND diem_thay_doi < 0) OR ly_do = 'dieu_chinh_tay'),
    CONSTRAINT HD_CK22 CHECK ((ly_do = 'dieu_chinh_tay' AND ma_hd IS NULL) OR (ly_do <> 'dieu_chinh_tay' AND ma_hd IS NOT NULL))
);
CREATE TABLE dbo.nhat_ky_ton_kho (
    ma_giao_dich      VARCHAR(20)   NOT NULL CONSTRAINT QT_KT12 PRIMARY KEY,
    ma_sp             VARCHAR(20)   NOT NULL,
    ma_cn             VARCHAR(20)   NOT NULL,
    ma_nv             VARCHAR(20)   NULL CONSTRAINT QT_FK08 REFERENCES dbo.nhan_vien(ma_nv),
    ma_hd             VARCHAR(20)   NULL CONSTRAINT QT_FK05 REFERENCES dbo.hoa_don(ma_hd),
    thoi_gian_gd      DATETIME2(0)  NOT NULL,
    loai_gd           VARCHAR(20)   NOT NULL CONSTRAINT QT_CK12 CHECK (loai_gd IN ('nhap','xuat_ban','dieu_chuyen','kiem_ke','hoan_huy')),
    so_luong_thay_doi INT           NOT NULL CONSTRAINT QT_CK06 CHECK (so_luong_thay_doi <> 0),
    don_gia           DECIMAL(12,0) NOT NULL,
    ma_phieu          VARCHAR(30)   NULL,
    ghi_chu           NVARCHAR(255) NULL,
    CONSTRAINT QT_FK04_nk_ton FOREIGN KEY (ma_sp, ma_cn) REFERENCES dbo.ton_kho(ma_sp, ma_cn),
    CONSTRAINT QT_CK13 CHECK ((loai_gd = 'nhap' AND so_luong_thay_doi > 0) OR (loai_gd = 'xuat_ban' AND so_luong_thay_doi < 0)
                           OR (loai_gd = 'hoan_huy' AND so_luong_thay_doi > 0) OR loai_gd IN ('dieu_chuyen','kiem_ke')),
    CONSTRAINT RB_Q09 CHECK (loai_gd NOT IN ('xuat_ban','hoan_huy') OR ma_hd IS NOT NULL),
    CONSTRAINT RB_Q15 CHECK (loai_gd <> 'kiem_ke' OR ghi_chu IS NOT NULL)
);
CREATE TABLE dbo.dang_ky_goi (
    ma_dk                VARCHAR(20) NOT NULL CONSTRAINT HV_KT01_dk PRIMARY KEY,
    ma_hv                VARCHAR(20) NOT NULL CONSTRAINT HV_FK01 REFERENCES dbo.hoi_vien(ma_hv),
    ma_goi               VARCHAR(20) NOT NULL CONSTRAINT HV_FK02 REFERENCES dbo.goi_dich_vu(ma_goi),
    ma_cthd              VARCHAR(20) NOT NULL CONSTRAINT HV_FK03 REFERENCES dbo.chi_tiet_hoa_don(ma_cthd) CONSTRAINT RB08_dk_cthd UNIQUE,
    ngay_bat_dau         DATE        NOT NULL,
    ngay_het_han         DATE        NOT NULL,
    so_buoi_pt_con_lai   INT         NULL CHECK (so_buoi_pt_con_lai >= 0),
    trang_thai           VARCHAR(20) NOT NULL CHECK (trang_thai IN ('con_hieu_luc','het_han','bao_luu','huy')),
    ngay_bat_dau_bao_luu DATE        NULL,
    CONSTRAINT RB05_dk_han CHECK (ngay_het_han >= ngay_bat_dau),
    CONSTRAINT RB17_bao_luu CHECK (ngay_bat_dau_bao_luu IS NULL OR trang_thai = 'bao_luu')
);
CREATE TABLE dbo.check_in (
    ma_check_in   VARCHAR(20)  NOT NULL CONSTRAINT HV_KT01_ci PRIMARY KEY NONCLUSTERED,
    ma_hv         VARCHAR(20)  NOT NULL CONSTRAINT HV_FK05 REFERENCES dbo.hoi_vien(ma_hv),
    ma_cua        VARCHAR(20)  NOT NULL CONSTRAINT HV_FK06 REFERENCES dbo.cua_kiem_soat(ma_cua),
    thoi_gian_vao DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    thoi_gian_ra  DATETIME2(0) NULL,
    ket_qua       VARCHAR(20)  NOT NULL CHECK (ket_qua IN ('hop_le','tu_choi')),
    CONSTRAINT HV_KT04 UNIQUE (ma_hv, thoi_gian_vao),
    CONSTRAINT RB10_ci_ra CHECK (thoi_gian_ra IS NULL OR thoi_gian_ra > thoi_gian_vao)
);
CREATE CLUSTERED INDEX cx_check_in ON dbo.check_in(thoi_gian_vao, ma_check_in);
GO

/* ---------- Tầng 5: phụ thuộc dang_ky_goi ---------- */
CREATE TABLE dbo.lich_hen_pt (
    ma_lich        VARCHAR(20)  NOT NULL CONSTRAINT PT_KT02 PRIMARY KEY,
    ma_dk          VARCHAR(20)  NOT NULL CONSTRAINT PT_FK02 REFERENCES dbo.dang_ky_goi(ma_dk),
    ma_cn          VARCHAR(20)  NOT NULL CONSTRAINT PT_FK03 REFERENCES dbo.chi_nhanh(ma_cn),
    ma_nv          VARCHAR(20)  NOT NULL CONSTRAINT PT_FK04 REFERENCES dbo.hlv(ma_nv),
    ngay_hen       DATE         NOT NULL,
    gio_bat_dau    TIME(0)      NOT NULL CONSTRAINT PT_CK02 CHECK (DATEPART(MINUTE, gio_bat_dau) = 0 AND DATEPART(SECOND, gio_bat_dau) = 0),
    trang_thai     VARCHAR(20)  NOT NULL CONSTRAINT PT_CK01 CHECK (trang_thai IN ('da_dat','da_hoan_thanh','hoi_vien_huy','hlv_huy','vang_mat')),
    thoi_gian_tao  DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    thoi_gian_huy  DATETIME2(0) NULL,
    nguoi_cap_nhat VARCHAR(20)  NULL CONSTRAINT PT_FK05 REFERENCES dbo.nhan_vien(ma_nv),
    CONSTRAINT PT_CK03 CHECK ((trang_thai IN ('hoi_vien_huy','hlv_huy') AND thoi_gian_huy IS NOT NULL)
                           OR (trang_thai NOT IN ('hoi_vien_huy','hlv_huy') AND thoi_gian_huy IS NULL))
);
CREATE TABLE dbo.buoi_day_pt (
    ma_buoi_day          VARCHAR(20)  NOT NULL CONSTRAINT PT_KT06 PRIMARY KEY,
    ma_lich              VARCHAR(20)  NOT NULL CONSTRAINT PT_KT07 UNIQUE CONSTRAINT PT_FK06 REFERENCES dbo.lich_hen_pt(ma_lich),
    ma_nv                VARCHAR(20)  NOT NULL CONSTRAINT PT_FK07 REFERENCES dbo.hlv(ma_nv),
    ma_cn                VARCHAR(20)  NOT NULL CONSTRAINT PT_FK08 REFERENCES dbo.chi_nhanh(ma_cn),
    thoi_gian_bd_thuc_te DATETIME2(0) NOT NULL,
    thoi_gian_kt_thuc_te DATETIME2(0) NOT NULL,
    ket_qua              VARCHAR(20)  NOT NULL CONSTRAINT PT_CK04 CHECK (ket_qua IN ('hoan_thanh','vang_mat')),
    quyen_loi_da_su_dung TINYINT      NULL CONSTRAINT PT_CK06 CHECK (quyen_loi_da_su_dung = 1),
    CONSTRAINT PT_CK05 CHECK (thoi_gian_kt_thuc_te > thoi_gian_bd_thuc_te)
);
CREATE TABLE dbo.danh_gia_hlv (
    ma_danh_gia        VARCHAR(20)   NOT NULL CONSTRAINT PT_KT10 PRIMARY KEY,
    ma_buoi_day        VARCHAR(20)   NOT NULL CONSTRAINT PT_KT11 UNIQUE CONSTRAINT PT_FK09 REFERENCES dbo.buoi_day_pt(ma_buoi_day),
    diem               TINYINT       NOT NULL CONSTRAINT PT_CK07 CHECK (diem BETWEEN 1 AND 5),
    nhan_xet           NVARCHAR(500) NULL,
    thoi_gian_danh_gia DATETIME2(0)  NOT NULL
);
GO

/* ---------- Hàm sinh số giả ngẫu nhiên có tái lập ---------- */
CREATE SCHEMA seed;
GO
CREATE TABLE seed.so (n INT NOT NULL PRIMARY KEY);
/* Sinh theo lô nhỏ để SQL Server Express không cần cấp bộ nhớ cho một phép sắp xếp lớn. */
SET NOCOUNT ON;
INSERT seed.so(n) VALUES (1);
DECLARE @n INT = 1;
WHILE @n < 1024
BEGIN
    INSERT seed.so(n) SELECT n + @n FROM seed.so WHERE n <= @n;
    SET @n *= 2;
END;
WHILE @n < 400000
BEGIN
    INSERT seed.so(n) SELECT n + @n FROM seed.so WHERE n <= 1024 AND n <= 400000 - @n;
    SET @n += 1024;
END;
SET NOCOUNT OFF;
GO
/* Cùng (khóa, n) luôn ra cùng r1..r4, nên mọi máy sinh dữ liệu giống nhau. */
CREATE FUNCTION seed.rng(@k VARCHAR(30), @n BIGINT) RETURNS TABLE AS RETURN
SELECT r1 = CONVERT(INT, SUBSTRING(b,1,3)),  r2 = CONVERT(INT, SUBSTRING(b,4,3)),
       r3 = CONVERT(INT, SUBSTRING(b,7,3)),  r4 = CONVERT(INT, SUBSTRING(b,10,3))
FROM (SELECT b = HASHBYTES('MD5', CONCAT(@k, ':', @n))) x;
GO
DECLARE @so_bang INT = (SELECT COUNT(*) FROM sys.tables WHERE schema_id = 1);
PRINT CONCAT(N'Đã tạo CSDL FitLifeHub: ', @so_bang, N' bảng.');
GO
