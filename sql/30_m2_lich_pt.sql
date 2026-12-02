USE FitLifeHub;
GO
SET XACT_ABORT ON;
BEGIN TRANSACTION;
CREATE TABLE dbo.khung_pt (
    ma_khung INT IDENTITY CONSTRAINT PT_PK_khung PRIMARY KEY,
    ma_nv VARCHAR(20) NOT NULL REFERENCES dbo.hlv(ma_nv),
    ma_cn VARCHAR(20) NOT NULL REFERENCES dbo.chi_nhanh(ma_cn),
    ngay DATE NOT NULL,
    gio_bat_dau TIME(0) NOT NULL,
    dang_mo BIT NOT NULL CONSTRAINT PT_DF_khung_mo DEFAULT 1,
    CONSTRAINT PT_UQ_khung_gio UNIQUE(ma_nv,ngay,gio_bat_dau),
    CONSTRAINT PT_UQ_khung_lich UNIQUE(ma_khung,ma_nv,ma_cn,ngay,gio_bat_dau),
    CONSTRAINT PT_CK_khung_gio CHECK (DATEPART(MINUTE,gio_bat_dau)=0 AND DATEPART(SECOND,gio_bat_dau)=0)
);
CREATE INDEX ix_khung_pt_cn_ngay ON dbo.khung_pt(ma_cn,ngay,gio_bat_dau) INCLUDE(ma_nv,dang_mo);
INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau)
SELECT DISTINCT ma_nv,ma_cn,ngay_hen,gio_bat_dau FROM dbo.lich_hen_pt;
ALTER TABLE dbo.lich_hen_pt ADD ma_khung INT NULL, ma_le_tan_dat VARCHAR(20) NULL;
GO
UPDATE l SET ma_khung=k.ma_khung FROM dbo.lich_hen_pt l JOIN dbo.khung_pt k
ON k.ma_nv=l.ma_nv AND k.ma_cn=l.ma_cn AND k.ngay=l.ngay_hen AND k.gio_bat_dau=l.gio_bat_dau;
ALTER TABLE dbo.lich_hen_pt ALTER COLUMN ma_khung INT NOT NULL;
ALTER TABLE dbo.lich_hen_pt ADD CONSTRAINT PT_FK_khung_lich FOREIGN KEY
    (ma_khung,ma_nv,ma_cn,ngay_hen,gio_bat_dau) REFERENCES dbo.khung_pt(ma_khung,ma_nv,ma_cn,ngay,gio_bat_dau),
    CONSTRAINT PT_FK_le_tan_dat FOREIGN KEY (ma_le_tan_dat) REFERENCES dbo.nhan_vien(ma_nv);
CREATE UNIQUE INDEX ux_lich_hen_pt_slot ON dbo.lich_hen_pt(ma_khung) WHERE trang_thai='da_dat';
CREATE INDEX ix_lich_pt_goi ON dbo.lich_hen_pt(ma_dk,ngay_hen) INCLUDE(trang_thai,ma_khung);
CREATE INDEX ix_lich_pt_hlv_ngay ON dbo.lich_hen_pt(ma_nv,ngay_hen) INCLUDE(trang_thai,ma_cn);
COMMIT TRANSACTION;
GO

-- Lịch cũ được giữ để đối soát. Ràng buộc áp dụng cho lịch mới hoặc đổi gói/chi nhánh.
CREATE OR ALTER TRIGGER dbo.trg_lich_pt_dung_chi_nhanh ON dbo.lich_hen_pt
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF (UPDATE(ma_dk) OR UPDATE(ma_cn)) AND EXISTS (
        SELECT 1 FROM inserted l JOIN dbo.dang_ky_goi d ON d.ma_dk=l.ma_dk
        JOIN dbo.goi_dich_vu g ON g.ma_goi=d.ma_goi
        WHERE d.ma_cn<>l.ma_cn OR g.loai<>'pt_1_1'
    ) THROW 51200,N'Lịch PT phải dùng gói PT 1-1 cùng chi nhánh của khung.',1;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_tao_khung_pt
    @ma_nv VARCHAR(20),@ma_cn VARCHAR(20),@ngay DATE,@gio TIME(0),@mo BIT=1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @luc DATETIME2(0)=DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(TIME(0),'00:00'),@gio),CONVERT(DATETIME2(0),@ngay));
    IF @luc IS NULL OR @luc<=SYSDATETIME() OR DATEPART(MINUTE,@gio)<>0 OR DATEPART(SECOND,@gio)<>0 OR @mo IS NULL
        THROW 51201,N'Chọn khung giờ tròn trong tương lai.',1;
    BEGIN TRANSACTION;
    DECLARE @hlv VARCHAR(20),@ma_khung INT;
    -- Dùng cùng khóa dòng HLV với thủ tục điều chuyển M4.
    SELECT @hlv=ma_nv FROM dbo.hlv WITH (UPDLOCK,ROWLOCK) WHERE ma_nv=@ma_nv;
    IF @hlv IS NULL OR NOT EXISTS(
        SELECT 1 FROM dbo.lich_su_cong_tac l JOIN dbo.nhan_vien n ON n.ma_nv=l.ma_nv
        WHERE l.ma_nv=@ma_nv AND l.ma_cn=@ma_cn AND l.chuc_vu='hlv' AND n.trang_thai='dang_lam'
          AND @ngay>=l.tu_ngay AND (@ngay<l.den_ngay OR l.den_ngay IS NULL)
    ) THROW 51202,N'HLV chưa công tác tại chi nhánh trong ngày này.',1;
    IF NOT EXISTS(
        SELECT 1 FROM dbo.chi_nhanh WHERE ma_cn=@ma_cn AND @gio>=gio_mo_cua
          AND DATEADD(HOUR,1,@luc)<=CASE WHEN gio_dong_cua IS NULL THEN DATEADD(DAY,1,CONVERT(DATETIME2(0),@ngay))
               ELSE DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(TIME(0),'00:00'),gio_dong_cua),CONVERT(DATETIME2(0),@ngay)) END
    ) THROW 51203,N'Khung 60 phút phải nằm trong giờ mở cửa.',1;
    SELECT @ma_khung=ma_khung FROM dbo.khung_pt WITH (UPDLOCK,ROWLOCK)
    WHERE ma_nv=@ma_nv AND ngay=@ngay AND gio_bat_dau=@gio AND ma_cn=@ma_cn;
    IF @ma_khung IS NULL AND EXISTS(
        SELECT 1 FROM dbo.khung_pt WHERE ma_nv=@ma_nv AND ngay=@ngay AND gio_bat_dau=@gio
    ) THROW 51204,N'HLV đã có khung cùng giờ ở chi nhánh khác.',1;
    IF @mo=0 AND EXISTS(SELECT 1 FROM dbo.lich_hen_pt WHERE ma_khung=@ma_khung AND trang_thai='da_dat')
        THROW 51205,N'Phải hủy lịch đang đặt trước khi khóa khung.',1;
    IF @ma_khung IS NULL
    BEGIN
        INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau,dang_mo) VALUES(@ma_nv,@ma_cn,@ngay,@gio,@mo);
        SET @ma_khung=CONVERT(INT,SCOPE_IDENTITY());
    END
    ELSE UPDATE dbo.khung_pt SET dang_mo=@mo WHERE ma_khung=@ma_khung;
    COMMIT TRANSACTION;
    SELECT @ma_khung AS ma_khung;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_dat_lich_pt
    @ma_lich VARCHAR(20),@ma_hv VARCHAR(20),@ma_dk VARCHAR(20),@ma_khung INT,@le_tan VARCHAR(20)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
    DECLARE @hv VARCHAR(20),@hlv VARCHAR(20),@cn VARCHAR(20),@nv VARCHAR(20),@ngay DATE,@gio TIME(0),@mo BIT,
            @con INT, @luc DATETIME2(0), @today DATE=CONVERT(DATE,SYSDATETIME());
    SELECT @hv=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@ma_hv AND trang_thai='hoat_dong';
    IF @hv IS NULL THROW 51206,N'Hội viên không tồn tại hoặc đang khóa.',1;
    SELECT @nv=ma_nv FROM dbo.khung_pt WHERE ma_khung=@ma_khung;
    SELECT @hlv=ma_nv FROM dbo.hlv WITH (UPDLOCK,ROWLOCK) WHERE ma_nv=@nv;
    SELECT @cn=ma_cn,@ngay=ngay,@gio=gio_bat_dau,@mo=dang_mo
    FROM dbo.khung_pt WITH (UPDLOCK,ROWLOCK) WHERE ma_khung=@ma_khung;
    SET @luc=DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(TIME(0),'00:00'),@gio),CONVERT(DATETIME2(0),@ngay));
    IF @hlv IS NULL OR @luc<=SYSDATETIME() OR @mo=0 THROW 51207,N'Khung không mở để đặt lịch.',1;
    IF NOT EXISTS(
        SELECT 1 FROM dbo.lich_su_cong_tac l JOIN dbo.nhan_vien n ON n.ma_nv=l.ma_nv
        WHERE l.ma_nv=@nv AND l.ma_cn=@cn AND l.chuc_vu='hlv' AND n.trang_thai='dang_lam'
          AND @ngay>=l.tu_ngay AND (@ngay<l.den_ngay OR l.den_ngay IS NULL)
    ) THROW 51202,N'HLV chưa công tác tại chi nhánh trong ngày này.',1;
    IF @le_tan IS NOT NULL AND NOT EXISTS(
        SELECT 1 FROM dbo.lich_su_cong_tac l JOIN dbo.nhan_vien n ON n.ma_nv=l.ma_nv
        WHERE l.ma_nv=@le_tan AND l.ma_cn=@cn AND l.chuc_vu='le_tan' AND n.trang_thai='dang_lam'
          AND @today>=l.tu_ngay AND (@today<l.den_ngay OR l.den_ngay IS NULL)
    ) THROW 51208,N'Chỉ lễ tân đang công tác tại chi nhánh được đặt hộ.',1;
    SELECT @con=d.so_buoi_pt_con_lai
    FROM dbo.dang_ky_goi d WITH (UPDLOCK,ROWLOCK) JOIN dbo.goi_dich_vu g ON g.ma_goi=d.ma_goi
    WHERE d.ma_dk=@ma_dk AND d.ma_hv=@ma_hv AND d.ma_cn=@cn AND g.loai='pt_1_1'
      AND d.trang_thai='con_hieu_luc' AND @ngay BETWEEN d.ngay_bat_dau AND d.ngay_het_han;
    IF @con IS NULL OR @con <= (SELECT COUNT(*) FROM dbo.lich_hen_pt WHERE ma_dk=@ma_dk AND trang_thai='da_dat')
        THROW 51209,N'Gói PT khác chi nhánh, hết hạn hoặc đã hết lượt có thể đặt.',1;
    IF EXISTS(SELECT 1 FROM dbo.lich_hen_pt WHERE ma_khung=@ma_khung AND trang_thai='da_dat')
        THROW 51210,N'Khung giờ vừa có người đặt. Chọn giờ khác.',1;
    INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,trang_thai,ma_khung,ma_le_tan_dat,nguoi_cap_nhat)
    VALUES(@ma_lich,@ma_dk,@cn,@nv,@ngay,@gio,'da_dat',@ma_khung,@le_tan,@le_tan);
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_huy_lich_pt @ma_lich VARCHAR(20),@nguoi_huy VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @hv VARCHAR(20),@nv VARCHAR(20),@lock VARCHAR(20),@luc DATETIME2(0);
    SELECT @hv=d.ma_hv,@nv=l.ma_nv
    FROM dbo.lich_hen_pt l JOIN dbo.dang_ky_goi d ON d.ma_dk=l.ma_dk WHERE l.ma_lich=@ma_lich;
    IF @hv IS NULL OR @nguoi_huy IS NULL OR @nguoi_huy NOT IN (@hv,@nv)
        THROW 51211,N'Chỉ hội viên đứng tên hoặc HLV của lịch được hủy.',1;
    BEGIN TRANSACTION;
    SELECT @lock=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@hv;
    SET @luc=SYSDATETIME();
    UPDATE dbo.lich_hen_pt SET trang_thai=CASE WHEN @nguoi_huy=@hv THEN 'hoi_vien_huy' ELSE 'hlv_huy' END,
        thoi_gian_huy=@luc,nguoi_cap_nhat=CASE WHEN @nguoi_huy=@nv THEN @nv END
    WHERE ma_lich=@ma_lich AND trang_thai='da_dat'
      AND DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(TIME(0),'00:00'),gio_bat_dau),CONVERT(DATETIME2(0),ngay_hen))>@luc;
    IF @@ROWCOUNT=0 THROW 51212,N'Chỉ hủy được lịch đang đặt và chưa đến giờ bắt đầu.',1;
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_ket_qua_pt
    @ma_lich VARCHAR(20),@ma_nv VARCHAR(20),@ma_buoi VARCHAR(20),@ket_qua VARCHAR(20),
    @bat_dau DATETIME2(0),@ket_thuc DATETIME2(0)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @ket_qua IS NULL OR @ket_qua NOT IN ('hoan_thanh','vang_mat') OR @bat_dau IS NULL OR @ket_thuc IS NULL
       OR @ket_thuc<=@bat_dau OR @ket_thuc>SYSDATETIME()
        THROW 51213,N'Kiểm tra kết quả và khoảng giờ thực tế đã diễn ra.',1;
    DECLARE @hv VARCHAR(20),@dk VARCHAR(20),@cn VARCHAR(20),@lock VARCHAR(20),@hen DATETIME2(0);
    SELECT @hv=d.ma_hv,@dk=l.ma_dk FROM dbo.lich_hen_pt l JOIN dbo.dang_ky_goi d ON d.ma_dk=l.ma_dk WHERE l.ma_lich=@ma_lich;
    IF @hv IS NULL THROW 51214,N'Không tìm thấy lịch hẹn.',1;
    BEGIN TRANSACTION;
    SELECT @lock=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@hv;
    SELECT @cn=ma_cn,@hen=DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(TIME(0),'00:00'),gio_bat_dau),CONVERT(DATETIME2(0),ngay_hen))
    FROM dbo.lich_hen_pt WITH (UPDLOCK,ROWLOCK) WHERE ma_lich=@ma_lich AND ma_nv=@ma_nv AND trang_thai='da_dat';
    IF @hen IS NULL OR @bat_dau<@hen OR CONVERT(DATE,@bat_dau)<>CONVERT(DATE,@hen)
        THROW 51215,N'Chỉ HLV của lịch đang đặt được ghi kết quả vào ngày hẹn.',1;
    UPDATE dbo.dang_ky_goi SET so_buoi_pt_con_lai=so_buoi_pt_con_lai-1
    WHERE ma_dk=@dk AND so_buoi_pt_con_lai>0;
    IF @@ROWCOUNT=0 THROW 51216,N'Gói không còn lượt để trừ.',1;
    INSERT dbo.buoi_day_pt(ma_buoi_day,ma_lich,ma_nv,ma_cn,thoi_gian_bd_thuc_te,thoi_gian_kt_thuc_te,ket_qua,quyen_loi_da_su_dung)
    VALUES(@ma_buoi,@ma_lich,@ma_nv,@cn,@bat_dau,@ket_thuc,@ket_qua,1);
    UPDATE dbo.lich_hen_pt SET trang_thai=CASE WHEN @ket_qua='hoan_thanh' THEN 'da_hoan_thanh' ELSE 'vang_mat' END,
        nguoi_cap_nhat=@ma_nv WHERE ma_lich=@ma_lich;
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_danh_gia_pt
    @id VARCHAR(20),@ma_lich VARCHAR(20),@ma_hv VARCHAR(20),@diem TINYINT,@nhan_xet NVARCHAR(500)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @diem IS NULL OR @diem NOT BETWEEN 1 AND 5 THROW 51217,N'Điểm phải từ 1 đến 5.',1;
    BEGIN TRANSACTION;
    DECLARE @bd VARCHAR(20);
    SELECT @bd=b.ma_buoi_day
    FROM dbo.buoi_day_pt b WITH (UPDLOCK,ROWLOCK) JOIN dbo.lich_hen_pt l ON l.ma_lich=b.ma_lich
    JOIN dbo.dang_ky_goi d ON d.ma_dk=l.ma_dk
    WHERE l.ma_lich=@ma_lich AND d.ma_hv=@ma_hv AND l.trang_thai='da_hoan_thanh' AND b.ket_qua='hoan_thanh';
    IF @bd IS NULL THROW 51218,N'Chỉ hội viên của lần hẹn đã hoàn thành và có tham dự được đánh giá.',1;
    IF EXISTS(SELECT 1 FROM dbo.danh_gia_hlv WHERE ma_buoi_day=@bd)
        THROW 51219,N'Lần hẹn đã được đánh giá.',1;
    INSERT dbo.danh_gia_hlv(ma_danh_gia,ma_buoi_day,diem,nhan_xet,thoi_gian_danh_gia)
    VALUES(@id,@bd,@diem,@nhan_xet,SYSDATETIME());
    COMMIT TRANSACTION;
END;
GO
