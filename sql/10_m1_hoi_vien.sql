USE FitLifeHub;
GO
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- Loại gói cũ được ánh xạ theo danh mục dịch vụ đã có.
ALTER TABLE dbo.goi_dich_vu ADD ma_dv VARCHAR(20) NULL;
GO
UPDATE g SET ma_dv = CASE loai
    WHEN 'gym' THEN 'DV01' WHEN 'yoga' THEN 'DV02' WHEN 'groupx' THEN 'DV03'
    WHEN 'pt_1_1' THEN 'DV04' WHEN 'spa' THEN 'DV05' END
FROM dbo.goi_dich_vu g;
ALTER TABLE dbo.goi_dich_vu ALTER COLUMN ma_dv VARCHAR(20) NOT NULL;
ALTER TABLE dbo.goi_dich_vu ADD CONSTRAINT HV_FK_goi_dv FOREIGN KEY (ma_dv) REFERENCES dbo.dich_vu(ma_dv),
    CONSTRAINT HV_UQ_goi_dv UNIQUE (ma_goi, ma_dv);
ALTER TABLE dbo.goi_dich_vu DROP CONSTRAINT RB04_goi_pt;
ALTER TABLE dbo.goi_dich_vu ADD CONSTRAINT RB04_goi_pt CHECK (
    (loai = 'pt_1_1' AND so_buoi_pt IS NOT NULL AND so_buoi_pt > 0)
    OR (loai <> 'pt_1_1' AND so_buoi_pt IS NULL));

CREATE TABLE dbo.goi_chi_nhanh (
    ma_cn VARCHAR(20) NOT NULL,
    ma_goi VARCHAR(20) NOT NULL,
    ma_dv VARCHAR(20) NOT NULL,
    CONSTRAINT HV_PK_goi_cn PRIMARY KEY (ma_cn, ma_goi),
    CONSTRAINT HV_FK_goi_cn_dv FOREIGN KEY (ma_cn, ma_dv) REFERENCES dbo.chi_nhanh_dich_vu(ma_cn, ma_dv),
    CONSTRAINT HV_FK_goi_cn_goi FOREIGN KEY (ma_goi, ma_dv) REFERENCES dbo.goi_dich_vu(ma_goi, ma_dv)
);
INSERT dbo.goi_chi_nhanh(ma_cn, ma_goi, ma_dv)
SELECT c.ma_cn, g.ma_goi, g.ma_dv
FROM dbo.chi_nhanh_dich_vu c JOIN dbo.goi_dich_vu g ON g.ma_dv = c.ma_dv;

ALTER TABLE dbo.dang_ky_goi ADD ma_cn VARCHAR(20) NULL;
GO
UPDATE d SET ma_cn = h.ma_cn
FROM dbo.dang_ky_goi d JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd = d.ma_cthd
JOIN dbo.hoa_don h ON h.ma_hd = c.ma_hd;
ALTER TABLE dbo.dang_ky_goi ALTER COLUMN ma_cn VARCHAR(20) NOT NULL;
ALTER TABLE dbo.dang_ky_goi ADD CONSTRAINT HV_FK_dk_goi_cn
    FOREIGN KEY (ma_cn, ma_goi) REFERENCES dbo.goi_chi_nhanh(ma_cn, ma_goi);
CREATE INDEX ix_dk_check_in ON dbo.dang_ky_goi(ma_hv, ma_cn, trang_thai, ngay_het_han) INCLUDE(ngay_bat_dau);
IF EXISTS (
    SELECT 1 FROM dbo.dang_ky_goi d JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd = d.ma_cthd
    JOIN dbo.hoa_don h ON h.ma_hd = c.ma_hd
    WHERE c.loai_dong <> 'goi' OR c.ma_goi <> d.ma_goi OR h.ma_hv <> d.ma_hv
) THROW 51000, N'Dữ liệu đăng ký cũ lệch dòng mua gói.', 1;
COMMIT TRANSACTION;
GO

CREATE OR ALTER TRIGGER dbo.trg_dang_ky_dung_chung_tu ON dbo.dang_ky_goi
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted d
        JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd = d.ma_cthd
        JOIN dbo.hoa_don h ON h.ma_hd = c.ma_hd
        JOIN dbo.goi_dich_vu g ON g.ma_goi = d.ma_goi
        WHERE c.loai_dong <> 'goi' OR c.ma_goi <> d.ma_goi OR h.ma_hv <> d.ma_hv OR h.ma_cn <> d.ma_cn
           OR (d.trang_thai <> 'huy' AND h.trang_thai <> 'da_thanh_toan')
           OR (g.loai = 'pt_1_1' AND (d.so_buoi_pt_con_lai IS NULL OR d.so_buoi_pt_con_lai > g.so_buoi_pt))
           OR (g.loai <> 'pt_1_1' AND d.so_buoi_pt_con_lai IS NOT NULL)
    ) THROW 51001, N'Đăng ký phải khớp hóa đơn, hội viên, chi nhánh và quyền lợi.', 1;
END;
GO

INSERT dbo.cua_kiem_soat(ma_cua, ma_cn, ten_cua, loai_thiet_bi, trang_thai)
SELECT 'QR-' + ma_cn, ma_cn, N'Cổng QR ' + ten_cn, 'qr', 'hoat_dong'
FROM dbo.chi_nhanh c
WHERE NOT EXISTS (SELECT 1 FROM dbo.cua_kiem_soat q WHERE q.ma_cua = 'QR-' + c.ma_cn);
GO
CREATE INDEX ix_check_in_cua_gio ON dbo.check_in(ma_cua, thoi_gian_vao) INCLUDE(thoi_gian_ra, ket_qua);
CREATE UNIQUE INDEX ux_check_in_hv_mo ON dbo.check_in(ma_hv)
    INCLUDE(thoi_gian_ra) WHERE ket_qua = 'hop_le' AND thoi_gian_ra IS NULL ON [PRIMARY];
GO

CREATE OR ALTER PROCEDURE dbo.sp_check_in @ma_hv VARCHAR(20), @ma_cua VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
    DECLARE @ma_cn VARCHAR(20), @trang_thai VARCHAR(20), @luc DATETIME2(0), @ngay DATE,
            @ket_qua VARCHAR(10) = 'tu_choi';
    SELECT @trang_thai = trang_thai FROM dbo.hoi_vien WITH (UPDLOCK, ROWLOCK) WHERE ma_hv = @ma_hv;
    IF @trang_thai IS NULL THROW 51002, N'Không tìm thấy hội viên.', 1;
    SELECT @ma_cn = ma_cn FROM dbo.cua_kiem_soat WHERE ma_cua = @ma_cua AND trang_thai = 'hoat_dong';
    IF @ma_cn IS NULL THROW 51003, N'Cửa không tồn tại hoặc đang ngừng hoạt động.', 1;
    SET @luc = SYSDATETIME();
    SET @ngay = CONVERT(DATE,@luc);
    -- Đóng lượt bỏ quên khi sang ngày mới, để lần đến tiếp theo vẫn mở được cổng.
    UPDATE dbo.check_in SET thoi_gian_ra = CONVERT(DATETIME2(0),DATEADD(DAY,1,CONVERT(DATE,thoi_gian_vao)))
    WHERE ma_hv = @ma_hv AND ket_qua = 'hop_le' AND thoi_gian_ra IS NULL
      AND thoi_gian_vao < CONVERT(DATETIME2(0),@ngay);
    IF NOT EXISTS (SELECT 1 FROM dbo.check_in WHERE ma_hv = @ma_hv AND thoi_gian_vao = @luc)
    BEGIN
        IF @trang_thai = 'hoat_dong'
           AND NOT EXISTS (SELECT 1 FROM dbo.check_in WHERE ma_hv = @ma_hv AND ket_qua = 'hop_le' AND thoi_gian_ra IS NULL)
           AND EXISTS (SELECT 1 FROM dbo.dang_ky_goi WHERE ma_hv = @ma_hv AND ma_cn = @ma_cn
                       AND trang_thai = 'con_hieu_luc' AND @ngay BETWEEN ngay_bat_dau AND ngay_het_han)
            SET @ket_qua = 'hop_le';
        INSERT dbo.check_in(ma_check_in, ma_hv, ma_cua, thoi_gian_vao, ket_qua)
        VALUES (LEFT(REPLACE(CONVERT(VARCHAR(36), NEWID()),'-',''),20), @ma_hv, @ma_cua, @luc, @ket_qua);
    END;
    COMMIT TRANSACTION;
    SELECT @ket_qua AS ket_qua;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_check_out @ma_hv VARCHAR(20), @ma_cua VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
    DECLARE @ma_cn VARCHAR(20), @member VARCHAR(20), @luc DATETIME2(0);
    SELECT @member = ma_hv FROM dbo.hoi_vien WITH (UPDLOCK, ROWLOCK) WHERE ma_hv = @ma_hv;
    SELECT @ma_cn = ma_cn FROM dbo.cua_kiem_soat WHERE ma_cua = @ma_cua AND trang_thai = 'hoat_dong';
    IF @member IS NULL OR @ma_cn IS NULL THROW 51004, N'Mã hội viên hoặc mã cửa không hợp lệ.', 1;
    SET @luc = SYSDATETIME();
    UPDATE i SET thoi_gian_ra = LEAST(@luc, CONVERT(DATETIME2(0),DATEADD(DAY,1,CONVERT(DATE,i.thoi_gian_vao))))
    FROM dbo.check_in i JOIN dbo.cua_kiem_soat c ON c.ma_cua = i.ma_cua
    WHERE i.ma_hv = @ma_hv AND c.ma_cn = @ma_cn AND i.ket_qua = 'hop_le'
      AND i.thoi_gian_ra IS NULL AND i.thoi_gian_vao < @luc;
    IF @@ROWCOUNT = 0 THROW 51005, N'Không có lượt vào cần đóng tại chi nhánh hoặc hai lượt cùng giây.', 1;
    COMMIT TRANSACTION;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_lap_day @ma_cn VARCHAR(20), @tu DATE, @den DATE
AS
BEGIN
    SET NOCOUNT ON;
    IF DATEDIFF(DAY,@tu,@den) NOT BETWEEN 1 AND 31 THROW 51006, N'Chọn khoảng từ 1 đến 31 ngày.', 1;
    DECLARE @suc_chua INT = (SELECT suc_chua FROM dbo.chi_nhanh WHERE ma_cn = @ma_cn);
    IF @suc_chua IS NULL THROW 51007, N'Không tìm thấy chi nhánh.', 1;
    WITH khung AS (
        SELECT gio = DATEADD(HOUR,n-1,CONVERT(DATETIME2(0),@tu))
        FROM seed.so WHERE n <= DATEDIFF(HOUR,@tu,@den)
    ), luot AS (
        SELECT i.thoi_gian_vao,
               luc_ra = COALESCE(i.thoi_gian_ra,
                   CASE WHEN CONVERT(DATE,i.thoi_gian_vao) = CONVERT(DATE,SYSDATETIME()) THEN CONVERT(DATETIME2(0),SYSDATETIME())
                        ELSE CONVERT(DATETIME2(0),DATEADD(DAY,1,CONVERT(DATE,i.thoi_gian_vao))) END)
        FROM dbo.check_in i JOIN dbo.cua_kiem_soat c ON c.ma_cua = i.ma_cua
        WHERE c.ma_cn = @ma_cn AND i.ket_qua = 'hop_le'
          AND i.thoi_gian_vao >= DATEADD(DAY,-1,CONVERT(DATETIME2(0),@tu)) AND i.thoi_gian_vao < @den
    )
    SELECT k.gio,
           so_luot = SUM(CASE WHEN l.thoi_gian_vao IS NULL THEN 0 ELSE 1 END),
           ty_le_phan_tram = CONVERT(DECIMAL(9,2), SUM(CASE WHEN l.thoi_gian_vao IS NULL THEN 0 ELSE
               DATEDIFF(SECOND,GREATEST(l.thoi_gian_vao,k.gio),LEAST(l.luc_ra,DATEADD(HOUR,1,k.gio))) END)
               * 100.0 / (3600.0 * @suc_chua))
    FROM khung k LEFT JOIN luot l ON l.thoi_gian_vao < DATEADD(HOUR,1,k.gio) AND l.luc_ra > k.gio
    GROUP BY k.gio ORDER BY k.gio;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_bao_luu_goi @ma_dk VARCHAR(20), @mo_lai BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @hv VARCHAR(20) = (SELECT ma_hv FROM dbo.dang_ky_goi WHERE ma_dk=@ma_dk);
    IF @hv IS NULL THROW 51008,N'Không tìm thấy đăng ký.',1;
    BEGIN TRANSACTION;
    SELECT @hv=ma_hv FROM dbo.hoi_vien WITH (UPDLOCK,ROWLOCK) WHERE ma_hv=@hv;
    DECLARE @luc DATETIME2(0)=SYSDATETIME(), @ngay DATE;
    SET @ngay=CONVERT(DATE,@luc);
    IF @mo_lai=1
    BEGIN
        UPDATE dbo.dang_ky_goi SET trang_thai='con_hieu_luc',
               ngay_het_han=DATEADD(DAY,DATEDIFF(DAY,ngay_bat_dau_bao_luu,@ngay),ngay_het_han),
               ngay_bat_dau_bao_luu=NULL
        WHERE ma_dk=@ma_dk AND trang_thai='bao_luu';
        IF @@ROWCOUNT=0 THROW 51009,N'Chỉ mở lại gói đang bảo lưu.',1;
    END
    ELSE
    BEGIN
        UPDATE dbo.dang_ky_goi SET trang_thai='bao_luu',ngay_bat_dau_bao_luu=@ngay
        WHERE ma_dk=@ma_dk AND trang_thai='con_hieu_luc' AND @ngay BETWEEN ngay_bat_dau AND ngay_het_han;
        IF @@ROWCOUNT=0 THROW 51010,N'Chỉ bảo lưu gói còn hiệu lực.',1;
        -- Buổi đã bắt đầu mà chưa ghi kết quả phải được HLV chốt trước, để không còn lịch da_dat trên gói bao_luu.
        IF EXISTS (SELECT 1 FROM dbo.lich_hen_pt WHERE ma_dk=@ma_dk AND trang_thai='da_dat'
                   AND (ngay_hen<@ngay OR (ngay_hen=@ngay AND gio_bat_dau<=CONVERT(TIME(0),@luc))))
            THROW 51012,N'Còn buổi PT đã bắt đầu chưa ghi kết quả; HLV cần chốt buổi trước khi bảo lưu.',1;
        UPDATE dbo.lich_hen_pt SET trang_thai='hoi_vien_huy',thoi_gian_huy=@luc
        WHERE ma_dk=@ma_dk AND trang_thai='da_dat';
    END;
    COMMIT TRANSACTION;
END;
GO

