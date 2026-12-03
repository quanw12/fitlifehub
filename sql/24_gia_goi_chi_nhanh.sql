USE FitLifeHub;
GO
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- Giữ ngày bắt đầu chưa biết là NULL khi nâng cấp dữ liệu đã có.
IF COL_LENGTH('dbo.chi_nhanh_dich_vu','ngay_bat_dau') IS NULL
    ALTER TABLE dbo.chi_nhanh_dich_vu ADD ngay_bat_dau DATE NULL
        CONSTRAINT DF_chi_nhanh_dich_vu_ngay DEFAULT (CONVERT(DATE,SYSDATETIME()));

IF EXISTS (
    SELECT 1 FROM dbo.goi_dich_vu g
    WHERE NOT EXISTS (SELECT 1 FROM dbo.goi_chi_nhanh o WHERE o.ma_goi=g.ma_goi)
) THROW 51011,N'Cần chuyển giá cũ của các gói chưa có chi nhánh mở bán trước khi nâng cấp.',1;

ALTER TABLE dbo.goi_chi_nhanh ADD gia_ban DECIMAL(12,0) NULL, dang_ban BIT NULL;
GO
UPDATE o SET gia_ban=g.gia_tien, dang_ban=g.dang_ban
FROM dbo.goi_chi_nhanh o JOIN dbo.goi_dich_vu g ON g.ma_goi=o.ma_goi;
ALTER TABLE dbo.goi_chi_nhanh ALTER COLUMN gia_ban DECIMAL(12,0) NOT NULL;
ALTER TABLE dbo.goi_chi_nhanh ALTER COLUMN dang_ban BIT NOT NULL;
ALTER TABLE dbo.goi_chi_nhanh ADD CONSTRAINT CK_goi_chi_nhanh_gia CHECK (gia_ban>=0),
    CONSTRAINT DF_goi_chi_nhanh_ban DEFAULT (1) FOR dang_ban;
GO

CREATE OR ALTER PROCEDURE dbo.sp_tao_hoa_don
    @ma_hd VARCHAR(20), @ma_hv VARCHAR(20), @ma_cn VARCHAR(20), @ma_nv VARCHAR(20),
    @giam_gia DECIMAL(12,0), @dong dbo.DongHoaDon READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM @dong) OR EXISTS (
        SELECT 1 FROM @dong WHERE stt < 1 OR loai NOT IN ('goi','san_pham') OR so_luong <= 0 OR (loai='goi' AND so_luong<>1)
    ) THROW 51101,N'Hóa đơn cần dòng hợp lệ. Mỗi dòng gói có số lượng một.',1;
    BEGIN TRANSACTION;
    DECLARE @ngay DATE = CONVERT(DATE,SYSDATETIME()), @hv VARCHAR(20), @tong DECIMAL(24,0);
    SELECT @hv=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@ma_hv AND trang_thai='hoat_dong';
    IF @hv IS NULL THROW 51102,N'Hội viên không tồn tại hoặc đang khóa.',1;
    IF NOT EXISTS (
        SELECT 1 FROM dbo.lich_su_cong_tac
        WHERE ma_nv=@ma_nv AND ma_cn=@ma_cn AND @ngay>=tu_ngay AND (@ngay<den_ngay OR den_ngay IS NULL)
          AND chuc_vu IN ('le_tan','ban_hang','quan_ly_cn')
    ) THROW 51103,N'Nhân viên không có quyền lập hóa đơn tại chi nhánh hôm nay.',1;
    DECLARE @gia TABLE(stt INT PRIMARY KEY, loai VARCHAR(20), ma VARCHAR(20), so_luong INT, don_gia DECIMAL(12,0) NULL);
    INSERT @gia
    SELECT d.stt,d.loai,d.ma,d.so_luong,COALESCE(p.gia_ban, c.gia_ban)
    FROM @dong d
    LEFT JOIN dbo.san_pham p ON d.loai='san_pham' AND p.ma_sp=d.ma
    LEFT JOIN (
        SELECT o.ma_goi, o.gia_ban
        FROM dbo.goi_chi_nhanh o JOIN dbo.chi_nhanh_dich_vu dv
          ON dv.ma_cn=o.ma_cn AND dv.ma_dv=o.ma_dv
        WHERE o.ma_cn=@ma_cn AND o.dang_ban=1
          AND (dv.ngay_bat_dau IS NULL OR dv.ngay_bat_dau<=@ngay)
    ) c ON d.loai='goi' AND c.ma_goi=d.ma;
    IF EXISTS (SELECT 1 FROM @gia WHERE don_gia IS NULL)
        THROW 51104,N'Sản phẩm không tồn tại hoặc chi nhánh không bán gói này.',1;
    SELECT @tong=SUM(so_luong*don_gia) FROM @gia;
    IF @giam_gia IS NULL OR @giam_gia<0 OR @giam_gia>@tong OR @tong>999999999999
        THROW 51105,N'Tổng tiền hoặc giảm giá không hợp lệ.',1;
    INSERT dbo.hoa_don(ma_hd,ngay_lap,ma_hv,ma_cn,ma_nv,tong_tien,giam_gia,tong_thanh_toan)
    VALUES (@ma_hd,@ngay,@ma_hv,@ma_cn,@ma_nv,@tong,@giam_gia,@tong-@giam_gia);
    INSERT dbo.chi_tiet_hoa_don(ma_cthd,ma_hd,stt,loai_dong,ma_goi,ma_sp,so_luong,don_gia,thanh_tien)
    SELECT LEFT(REPLACE(CONVERT(VARCHAR(36),NEWID()),'-',''),20),@ma_hd,stt,loai,
           CASE WHEN loai='goi' THEN ma END, CASE WHEN loai='san_pham' THEN ma END,
           so_luong,don_gia,so_luong*don_gia FROM @gia;
    -- Giữ hàng ngay lúc lập hóa đơn, theo thứ tự sản phẩm để hai quầy khóa cùng thứ tự.
    DECLARE @sp VARCHAR(20), @sl INT, @dg DECIMAL(12,0);
    DECLARE ban CURSOR LOCAL FAST_FORWARD FOR
        SELECT ma,SUM(so_luong),MAX(don_gia) FROM @gia WHERE loai='san_pham' GROUP BY ma ORDER BY ma;
    OPEN ban;
    FETCH NEXT FROM ban INTO @sp,@sl,@dg;
    WHILE @@FETCH_STATUS=0
    BEGIN
        EXEC dbo.sp_xuat_ban_ton @ma_hd,@sp,@sl,@dg;
        FETCH NEXT FROM ban INTO @sp,@sl,@dg;
    END;
    CLOSE ban;
    DEALLOCATE ban;
    COMMIT TRANSACTION;
END;
GO

-- Hai cột giá và mở bán cũ chỉ phục vụ sinh dữ liệu nền trước lần chuyển đổi.
DECLARE @drop NVARCHAR(MAX);
SELECT @drop=STRING_AGG(CONVERT(NVARCHAR(MAX),QUOTENAME(name)),', ')
FROM (
    SELECT name FROM sys.check_constraints
    WHERE parent_object_id=OBJECT_ID('dbo.goi_dich_vu')
      AND parent_column_id=COLUMNPROPERTY(parent_object_id,'gia_tien','ColumnId')
    UNION ALL
    SELECT name FROM sys.default_constraints
    WHERE parent_object_id=OBJECT_ID('dbo.goi_dich_vu')
      AND parent_column_id=COLUMNPROPERTY(parent_object_id,'dang_ban','ColumnId')
) constraints;
IF @drop IS NOT NULL
BEGIN
    SET @drop=N'ALTER TABLE dbo.goi_dich_vu DROP CONSTRAINT '+@drop;
    EXEC sys.sp_executesql @drop;
END;
ALTER TABLE dbo.goi_dich_vu DROP COLUMN gia_tien, dang_ban;
COMMIT TRANSACTION;
GO
