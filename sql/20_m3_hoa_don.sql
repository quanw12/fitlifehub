USE FitLifeHub;
GO

ALTER TABLE dbo.lich_su_diem DROP CONSTRAINT HD_KT12;
CREATE UNIQUE INDEX ux_diem_hoa_don_ly_do ON dbo.lich_su_diem(ma_hd, ly_do) WHERE ma_hd IS NOT NULL;
CREATE INDEX ix_hoa_don_hv_ngay ON dbo.hoa_don(ma_hv, ngay_lap) INCLUDE(tong_thanh_toan, trang_thai);
CREATE INDEX ix_diem_hv ON dbo.lich_su_diem(ma_hv) INCLUDE(diem_thay_doi);
GO

INSERT dbo.hang_thanh_vien(ma_hang,ten_hang,nguong_chi_tieu_tu)
SELECT v.ma, v.ten, v.nguong
FROM (VALUES ('silver',N'Silver',0),('gold',N'Gold',20000000),('platinum',N'Platinum',50000000)) v(ma,ten,nguong)
WHERE NOT EXISTS (SELECT 1 FROM dbo.hang_thanh_vien h WHERE h.ma_hang = v.ma);
GO
CREATE TYPE dbo.DongHoaDon AS TABLE (
    stt INT PRIMARY KEY,
    loai VARCHAR(20) NOT NULL,
    ma VARCHAR(20) NOT NULL,
    so_luong INT NOT NULL
);
GO

-- Phân bổ giảm giá theo phần dư lớn nhất, đồng phần dư ưu tiên STT nhỏ.
CREATE OR ALTER FUNCTION dbo.tvf_tien_dong_hoa_don(@ma_hd VARCHAR(20))
RETURNS TABLE AS RETURN
WITH dong AS (
    SELECT c.stt, loai = COALESCE(g.loai, 'san_pham'), c.thanh_tien, h.giam_gia,
           tich = CONVERT(DECIMAL(24,0), h.giam_gia) * c.thanh_tien,
           tong = CONVERT(DECIMAL(24,0), NULLIF(h.tong_tien,0))
    FROM dbo.chi_tiet_hoa_don c JOIN dbo.hoa_don h ON h.ma_hd = c.ma_hd
    LEFT JOIN dbo.goi_dich_vu g ON g.ma_goi = c.ma_goi
    WHERE c.ma_hd = @ma_hd
), chia AS (
    SELECT *, phan_du = COALESCE(tich % tong,0),
           giam = COALESCE(CONVERT(DECIMAL(12,0),(tich - tich % tong) / tong),0)
    FROM dong
)
SELECT stt, loai, tien = thanh_tien - giam -
       CASE WHEN ROW_NUMBER() OVER (ORDER BY phan_du DESC,stt) <= giam_gia - SUM(giam) OVER ()
            THEN 1 ELSE 0 END
FROM chia;
GO

CREATE OR ALTER PROCEDURE dbo.sp_cong_doanh_thu @ma_hd VARCHAR(20), @he_so INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ngay DATE, @cn VARCHAR(20), @lock INT, @tai_nguyen NVARCHAR(255);
    SELECT @ngay = ngay_lap, @cn = ma_cn FROM dbo.hoa_don WHERE ma_hd = @ma_hd;
    SET @tai_nguyen = CONCAT(N'DoanhThu:', @cn, ':', CONVERT(CHAR(8),@ngay,112));
    EXEC @lock = sys.sp_getapplock @Resource=@tai_nguyen,@LockMode='Exclusive',@LockOwner='Transaction';
    IF @lock < 0 THROW 51100, N'Không cập nhật được báo cáo doanh thu. Hãy thử lại.', 1;
    DECLARE @doi TABLE(loai VARCHAR(20) PRIMARY KEY, tien DECIMAL(12,0));
    INSERT @doi SELECT loai,SUM(tien) FROM dbo.tvf_tien_dong_hoa_don(@ma_hd) GROUP BY loai;
    UPDATE d SET tong_doanh_thu = d.tong_doanh_thu + @he_so * k.tien,
                 so_hoa_don = d.so_hoa_don + @he_so
    FROM dbo.doanh_thu_ngay d JOIN @doi k ON k.loai = d.loai_dich_vu
    WHERE d.ma_cn=@cn AND d.ngay_doanh_thu=@ngay;
    IF @he_so = 1
        INSERT dbo.doanh_thu_ngay(ma_cn,ngay_doanh_thu,loai_dich_vu,tong_doanh_thu,so_hoa_don)
        SELECT @cn,@ngay,k.loai,k.tien,1 FROM @doi k
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.doanh_thu_ngay d
            WHERE d.ma_cn=@cn AND d.ngay_doanh_thu=@ngay AND d.loai_dich_vu=k.loai);
END;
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
    SELECT d.stt,d.loai,d.ma,d.so_luong,COALESCE(p.gia_ban, g.gia_tien)
    FROM @dong d
    LEFT JOIN dbo.san_pham p ON d.loai='san_pham' AND p.ma_sp=d.ma
    LEFT JOIN dbo.goi_chi_nhanh o ON d.loai='goi' AND o.ma_cn=@ma_cn AND o.ma_goi=d.ma
    LEFT JOIN dbo.goi_dich_vu g ON g.ma_goi=o.ma_goi AND g.dang_ban=1;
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

CREATE OR ALTER PROCEDURE dbo.sp_lam_moi_loyalty
    @ma_hv VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @ngay DATE = CONVERT(DATE,SYSDATETIME()), @tu DATE;
    SET @tu = DATEADD(MONTH,-12,@ngay);
    BEGIN TRANSACTION;
    -- Thủ tục thanh toán/hủy và tác vụ làm mới cùng khóa theo hội viên.
    DECLARE @hv VARCHAR(20), @chi_tieu DECIMAL(12,0), @diem INT, @hang VARCHAR(20);
    DECLARE hv CURSOR LOCAL FAST_FORWARD FOR
        SELECT ma_hv FROM dbo.hoi_vien WHERE @ma_hv IS NULL OR ma_hv=@ma_hv ORDER BY ma_hv;
    OPEN hv;
    FETCH NEXT FROM hv INTO @hv;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SELECT @hv=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@hv;
        SELECT @chi_tieu=COALESCE(SUM(tong_thanh_toan),0) FROM dbo.hoa_don
        WHERE ma_hv=@hv AND trang_thai='da_thanh_toan' AND ngay_lap>@tu AND ngay_lap<=@ngay;
        SELECT @diem=COALESCE(SUM(diem_thay_doi),0) FROM dbo.lich_su_diem WHERE ma_hv=@hv;
        SELECT TOP (1) @hang=ma_hang FROM dbo.hang_thanh_vien
        WHERE nguong_chi_tieu_tu<=@chi_tieu ORDER BY nguong_chi_tieu_tu DESC;
        UPDATE dbo.loyalty_hoi_vien SET tong_chi_tieu_12t=@chi_tieu,diem_tich_luy=@diem,
               ma_hang=@hang,thoi_gian_cap_nhat=SYSDATETIME() WHERE ma_hv=@hv;
        IF @@ROWCOUNT=0 INSERT dbo.loyalty_hoi_vien(ma_hv,tong_chi_tieu_12t,diem_tich_luy,ma_hang)
            VALUES (@hv,@chi_tieu,@diem,@hang);
        FETCH NEXT FROM hv INTO @hv;
    END;
    CLOSE hv;
    DEALLOCATE hv;
    IF @ma_hv IS NULL
    BEGIN
        UPDATE dbo.loyalty_job SET xu_ly_den_ngay=@ngay WHERE ten_job='loyalty_hang_ngay';
        IF @@ROWCOUNT=0 INSERT dbo.loyalty_job VALUES ('loyalty_hang_ngay',@ngay);
    END;
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_doi_loyalty
    @ma_hv VARCHAR(20), @tien DECIMAL(12,0), @diem INT, @ngay_hoa_don DATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ngay DATE = CONVERT(DATE,SYSDATETIME());
    IF @ngay_hoa_don <= DATEADD(MONTH,-12,@ngay) OR @ngay_hoa_don > @ngay SET @tien = 0;
    UPDATE l SET tong_chi_tieu_12t = l.tong_chi_tieu_12t + @tien,
                 diem_tich_luy = l.diem_tich_luy + @diem,
                 ma_hang = h.ma_hang, thoi_gian_cap_nhat = SYSDATETIME()
    FROM dbo.loyalty_hoi_vien l
    CROSS APPLY (SELECT TOP (1) ma_hang FROM dbo.hang_thanh_vien
                 WHERE nguong_chi_tieu_tu <= l.tong_chi_tieu_12t + @tien
                 ORDER BY nguong_chi_tieu_tu DESC) h
    WHERE l.ma_hv=@ma_hv AND CONVERT(DATE,l.thoi_gian_cap_nhat)=@ngay;
    IF @@ROWCOUNT=0 EXEC dbo.sp_lam_moi_loyalty @ma_hv;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_thanh_toan
    @ma_hd VARCHAR(20), @ma_tt VARCHAR(20), @so_tien DECIMAL(12,0),
    @hinh_thuc VARCHAR(20), @thanh_cong BIT = 1, @ma_ngoai VARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @so_tien IS NULL OR @so_tien<0 OR @hinh_thuc IS NULL OR
       @hinh_thuc NOT IN ('tien_mat','vnpay','the') OR @thanh_cong IS NULL
        THROW 51106,N'Số tiền, hình thức hoặc kết quả thanh toán không hợp lệ.',1;
    DECLARE @hv VARCHAR(20) = (SELECT ma_hv FROM dbo.hoa_don WHERE ma_hd=@ma_hd),
            @lock VARCHAR(20), @trang_thai VARCHAR(20), @phai_thu DECIMAL(12,0), @da_thu DECIMAL(12,0),
            @ngay DATE, @cn VARCHAR(20), @diem INT, @luc DATETIME2(0) = SYSDATETIME();
    IF @hv IS NULL THROW 51107,N'Không tìm thấy hóa đơn.',1;
    BEGIN TRANSACTION;
    SELECT @lock=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@hv;
    SELECT @trang_thai=trang_thai,@phai_thu=tong_thanh_toan,@ngay=ngay_lap,@cn=ma_cn
    FROM dbo.hoa_don WITH (UPDLOCK,ROWLOCK) WHERE ma_hd=@ma_hd;
    IF EXISTS (
        SELECT 1 FROM dbo.thanh_toan
        WHERE (ma_thanh_toan=@ma_tt OR ma_giao_dich_ngoai=@ma_ngoai)
          AND ma_hd=@ma_hd AND so_tien=@so_tien AND hinh_thuc=@hinh_thuc
          AND trang_thai=CASE WHEN @thanh_cong=1 THEN 'thanh_cong' ELSE 'that_bai' END
    )
    BEGIN
        COMMIT TRANSACTION;
        RETURN;
    END;
    IF @trang_thai<>'chua_thanh_toan' THROW 51108,N'Hóa đơn đã thanh toán đủ hoặc đã hủy.',1;
    SELECT @da_thu=COALESCE(SUM(so_tien),0) FROM dbo.thanh_toan WHERE ma_hd=@ma_hd AND trang_thai='thanh_cong';
    IF @thanh_cong=1 AND @so_tien>@phai_thu-@da_thu
        THROW 51109,N'Số tiền nhận vượt số tiền còn phải thu.',1;
    INSERT dbo.thanh_toan(ma_thanh_toan,ma_hd,hinh_thuc,so_tien,thoi_gian_thanh_toan,trang_thai,ma_giao_dich_ngoai)
    VALUES (@ma_tt,@ma_hd,@hinh_thuc,@so_tien,@luc,CASE WHEN @thanh_cong=1 THEN 'thanh_cong' ELSE 'that_bai' END,@ma_ngoai);
    IF @thanh_cong=1 AND @da_thu+@so_tien=@phai_thu
    BEGIN
        UPDATE dbo.hoa_don SET trang_thai='da_thanh_toan' WHERE ma_hd=@ma_hd;
        INSERT dbo.dang_ky_goi(ma_dk,ma_hv,ma_goi,ma_cthd,ma_cn,ngay_bat_dau,ngay_het_han,so_buoi_pt_con_lai,trang_thai)
        SELECT LEFT(REPLACE(CONVERT(VARCHAR(36),NEWID()),'-',''),20),@hv,g.ma_goi,c.ma_cthd,@cn,
               CONVERT(DATE,@luc), DATEADD(MONTH,COALESCE(g.thoi_han_thang,0),CONVERT(DATE,@luc)),
               g.so_buoi_pt,'con_hieu_luc'
        FROM dbo.chi_tiet_hoa_don c JOIN dbo.goi_dich_vu g ON g.ma_goi=c.ma_goi
        WHERE c.ma_hd=@ma_hd AND c.loai_dong='goi';
        SET @diem=FLOOR(@phai_thu/100000);
        IF @diem<>0
            INSERT dbo.lich_su_diem(ma_ls_diem,ma_hv,ma_hd,diem_thay_doi,ly_do,thoi_gian)
            VALUES (LEFT(REPLACE(CONVERT(VARCHAR(36),NEWID()),'-',''),20),@hv,@ma_hd,@diem,'tich_diem',@luc);
        EXEC dbo.sp_doi_loyalty @hv,@phai_thu,@diem,@ngay;
        EXEC dbo.sp_cong_doanh_thu @ma_hd,1;
    END;
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_huy_hoa_don @ma_hd VARCHAR(20), @ly_do NVARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF NULLIF(TRIM(@ly_do),N'') IS NULL THROW 51110,N'Nhập lý do hủy hóa đơn.',1;
    DECLARE @hv VARCHAR(20) = (SELECT ma_hv FROM dbo.hoa_don WHERE ma_hd=@ma_hd),
            @lock VARCHAR(20), @trang_thai VARCHAR(20), @tien DECIMAL(12,0),
            @cn VARCHAR(20), @nv VARCHAR(20), @ngay DATE, @diem INT,
            @luc DATETIME2(0) = SYSDATETIME();
    IF @hv IS NULL THROW 51107,N'Không tìm thấy hóa đơn.',1;
    BEGIN TRANSACTION;
    SELECT @lock=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@hv;
    SELECT @trang_thai=trang_thai,@tien=tong_thanh_toan,@cn=ma_cn,@nv=ma_nv,@ngay=ngay_lap
    FROM dbo.hoa_don WITH (UPDLOCK,ROWLOCK) WHERE ma_hd=@ma_hd;
    IF @trang_thai='da_huy'
    BEGIN
        COMMIT TRANSACTION;
        RETURN;
    END;
    IF @trang_thai='da_thanh_toan' AND EXISTS (
        SELECT 1 FROM dbo.chi_tiet_hoa_don c
        JOIN dbo.goi_dich_vu g ON g.ma_goi=c.ma_goi
        LEFT JOIN dbo.dang_ky_goi d ON d.ma_cthd=c.ma_cthd
        WHERE c.ma_hd=@ma_hd AND (
          d.ma_dk IS NULL OR d.trang_thai NOT IN ('con_hieu_luc','bao_luu') OR d.ngay_het_han<CONVERT(DATE,@luc)
          OR (g.loai='pt_1_1' AND d.so_buoi_pt_con_lai<>g.so_buoi_pt))
    ) THROW 51111,N'Hóa đơn có gói đã sử dụng, hết hạn hoặc không thể hoàn lại.',1;

    UPDATE dbo.hoa_don SET trang_thai='da_huy',ly_do_huy=TRIM(@ly_do),thoi_gian_huy=@luc WHERE ma_hd=@ma_hd;
    UPDATE dbo.thanh_toan SET trang_thai='da_hoan' WHERE ma_hd=@ma_hd AND trang_thai='thanh_cong';
    UPDATE d SET trang_thai='huy',ngay_bat_dau_bao_luu=NULL
    FROM dbo.dang_ky_goi d JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd=d.ma_cthd WHERE c.ma_hd=@ma_hd;
    UPDATE l SET trang_thai='hoi_vien_huy',thoi_gian_huy=@luc
    FROM dbo.lich_hen_pt l JOIN dbo.dang_ky_goi d ON d.ma_dk=l.ma_dk
    JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd=d.ma_cthd
    WHERE c.ma_hd=@ma_hd AND l.trang_thai='da_dat';

    DECLARE @sp VARCHAR(20), @sl INT, @dg DECIMAL(12,0);
    DECLARE tra CURSOR LOCAL FAST_FORWARD FOR
        SELECT ma_sp,-SUM(so_luong_thay_doi),MAX(don_gia)
        FROM dbo.nhat_ky_ton_kho WHERE ma_hd=@ma_hd AND loai_gd='xuat_ban'
        GROUP BY ma_sp ORDER BY ma_sp;
    OPEN tra;
    FETCH NEXT FROM tra INTO @sp,@sl,@dg;
    WHILE @@FETCH_STATUS=0
    BEGIN
        EXEC dbo.sp_ghi_bien_dong_ton @sp,@cn,@sl,'hoan_huy',@dg,@nv,@ma_hd;
        FETCH NEXT FROM tra INTO @sp,@sl,@dg;
    END;
    CLOSE tra;
    DEALLOCATE tra;
    IF @trang_thai='da_thanh_toan'
    BEGIN
        SELECT @diem=COALESCE(SUM(diem_thay_doi),0) FROM dbo.lich_su_diem WHERE ma_hd=@ma_hd AND ly_do='tich_diem';
        SET @diem=-@diem;
        IF @diem<>0
            INSERT dbo.lich_su_diem(ma_ls_diem,ma_hv,ma_hd,diem_thay_doi,ly_do,thoi_gian)
            VALUES (LEFT(REPLACE(CONVERT(VARCHAR(36),NEWID()),'-',''),20),@hv,@ma_hd,@diem,'hoan_diem',@luc);
        SET @tien=-@tien;
        EXEC dbo.sp_doi_loyalty @hv,@tien,@diem,@ngay;
        EXEC dbo.sp_cong_doanh_thu @ma_hd,-1;
    END;
    COMMIT TRANSACTION;
END;
GO

