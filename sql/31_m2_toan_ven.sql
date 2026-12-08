/* Bổ sung ràng buộc cho các quan hệ ở ERD M2. Chạy sau 30, trước 32. */
USE FitLifeHub;
GO
SET XACT_ABORT ON;

/* Lưu hội viên thực sự gửi đánh giá; dữ liệu cũ lấy từ chủ đăng ký. */
IF COL_LENGTH('dbo.danh_gia_hlv', 'ma_hv') IS NULL
    ALTER TABLE dbo.danh_gia_hlv ADD ma_hv VARCHAR(20) NULL;
GO
UPDATE dg SET ma_hv = dk.ma_hv
FROM dbo.danh_gia_hlv dg
JOIN dbo.buoi_day_pt b ON b.ma_buoi_day = dg.ma_buoi_day
JOIN dbo.lich_hen_pt l ON l.ma_lich = b.ma_lich
JOIN dbo.dang_ky_goi dk ON dk.ma_dk = l.ma_dk
WHERE dg.ma_hv IS NULL;

IF EXISTS (
    SELECT 1 FROM dbo.danh_gia_hlv dg
    JOIN dbo.buoi_day_pt b ON b.ma_buoi_day = dg.ma_buoi_day
    JOIN dbo.lich_hen_pt l ON l.ma_lich = b.ma_lich
    JOIN dbo.dang_ky_goi dk ON dk.ma_dk = l.ma_dk
    WHERE dg.ma_hv IS NULL OR dg.ma_hv <> dk.ma_hv
       OR b.ket_qua <> 'hoan_thanh' OR l.trang_thai <> 'da_hoan_thanh'
       OR dg.thoi_gian_danh_gia < b.thoi_gian_kt_thuc_te
) THROW 51221, N'Đánh giá cũ không khớp hội viên hoặc kết quả thực hiện.', 1;

IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.danh_gia_hlv')
           AND name='ma_hv' AND is_nullable=1)
    ALTER TABLE dbo.danh_gia_hlv ALTER COLUMN ma_hv VARCHAR(20) NOT NULL;
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'PT_FK_danh_gia_hv')
    ALTER TABLE dbo.danh_gia_hlv WITH CHECK ADD CONSTRAINT PT_FK_danh_gia_hv
        FOREIGN KEY (ma_hv) REFERENCES dbo.hoi_vien(ma_hv);
GO

/* Khung cũ không còn đúng nơi công tác được đóng nếu không có lịch đang đặt. */
UPDATE k SET dang_mo = 0
FROM dbo.khung_pt k
WHERE k.dang_mo = 1 AND k.ngay >= CONVERT(DATE, SYSDATETIME())
  AND NOT EXISTS (SELECT 1 FROM dbo.lich_hen_pt l WHERE l.ma_khung = k.ma_khung AND l.trang_thai = 'da_dat')
  AND NOT EXISTS (
      SELECT 1 FROM dbo.lich_su_cong_tac h
      WHERE h.ma_nv = k.ma_nv AND h.ma_cn = k.ma_cn AND h.chuc_vu = 'hlv'
        AND k.ngay >= h.tu_ngay AND (h.den_ngay IS NULL OR k.ngay < h.den_ngay)
  );

IF EXISTS (
    SELECT 1 FROM dbo.khung_pt k JOIN dbo.chi_nhanh c ON c.ma_cn = k.ma_cn
    WHERE k.dang_mo = 1 AND (
        k.gio_bat_dau < c.gio_mo_cua
        OR DATEADD(HOUR, 1, DATEADD(SECOND, DATEDIFF(SECOND, CONVERT(TIME(0), '00:00'), k.gio_bat_dau), CONVERT(DATETIME2(0), k.ngay)))
           > CASE WHEN c.gio_dong_cua IS NULL THEN DATEADD(DAY, 1, CONVERT(DATETIME2(0), k.ngay))
                  ELSE DATEADD(SECOND, DATEDIFF(SECOND, CONVERT(TIME(0), '00:00'), c.gio_dong_cua), CONVERT(DATETIME2(0), k.ngay)) END
        OR NOT EXISTS (
            SELECT 1 FROM dbo.lich_su_cong_tac h
            WHERE h.ma_nv = k.ma_nv AND h.ma_cn = k.ma_cn AND h.chuc_vu = 'hlv'
              AND k.ngay >= h.tu_ngay AND (h.den_ngay IS NULL OR k.ngay < h.den_ngay)
        )
    )
) THROW 51222, N'Khung PT đang mở không khớp giờ chi nhánh hoặc nơi công tác.', 1;

IF EXISTS (
    SELECT 1 FROM dbo.lich_hen_pt l
    JOIN dbo.dang_ky_goi d ON d.ma_dk = l.ma_dk
    JOIN dbo.goi_dich_vu g ON g.ma_goi = d.ma_goi
    WHERE d.ma_cn <> l.ma_cn OR g.loai <> 'pt_1_1'
       OR (l.trang_thai = 'da_dat' AND (
           d.trang_thai <> 'con_hieu_luc'
           OR NOT EXISTS (SELECT 1 FROM dbo.khung_pt k WHERE k.ma_khung = l.ma_khung AND k.dang_mo = 1)
           OR l.ngay_hen NOT BETWEEN d.ngay_bat_dau AND d.ngay_het_han
           OR d.so_buoi_pt_con_lai IS NULL
           OR d.so_buoi_pt_con_lai < (
               SELECT COUNT(*) FROM dbo.lich_hen_pt p
               WHERE p.ma_dk = d.ma_dk AND p.trang_thai = 'da_dat'
           )
       ))
) THROW 51223, N'Lịch PT cũ dùng sai gói, sai chi nhánh hoặc vượt quyền lợi.', 1;
GO

CREATE OR ALTER TRIGGER dbo.trg_khung_pt_hop_le ON dbo.khung_pt
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted k
        WHERE k.dang_mo = 0 AND EXISTS (
            SELECT 1 FROM dbo.lich_hen_pt l
            WHERE l.ma_khung = k.ma_khung AND l.trang_thai = 'da_dat'
        )
    ) THROW 51224, N'Phải hủy lịch đang đặt trước khi đóng khung PT.', 1;
    IF EXISTS (
        SELECT 1 FROM inserted k JOIN dbo.chi_nhanh c ON c.ma_cn = k.ma_cn
        WHERE k.dang_mo = 1 AND (
            k.gio_bat_dau < c.gio_mo_cua
            OR DATEADD(HOUR, 1, DATEADD(SECOND, DATEDIFF(SECOND, CONVERT(TIME(0), '00:00'), k.gio_bat_dau), CONVERT(DATETIME2(0), k.ngay)))
               > CASE WHEN c.gio_dong_cua IS NULL THEN DATEADD(DAY, 1, CONVERT(DATETIME2(0), k.ngay))
                      ELSE DATEADD(SECOND, DATEDIFF(SECOND, CONVERT(TIME(0), '00:00'), c.gio_dong_cua), CONVERT(DATETIME2(0), k.ngay)) END
            OR NOT EXISTS (
                SELECT 1 FROM dbo.lich_su_cong_tac h
                WHERE h.ma_nv = k.ma_nv AND h.ma_cn = k.ma_cn AND h.chuc_vu = 'hlv'
                  AND k.ngay >= h.tu_ngay AND (h.den_ngay IS NULL OR k.ngay < h.den_ngay)
            )
        )
    ) THROW 51222, N'Khung PT phải nằm trong giờ mở cửa và nơi HLV công tác.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_lich_pt_le_tan ON dbo.lich_hen_pt
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted l
        WHERE l.ma_le_tan_dat IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM dbo.lich_su_cong_tac h
            WHERE h.ma_nv = l.ma_le_tan_dat AND h.ma_cn = l.ma_cn AND h.chuc_vu = 'le_tan'
              AND CONVERT(DATE, l.thoi_gian_tao) >= h.tu_ngay
              AND (h.den_ngay IS NULL OR CONVERT(DATE, l.thoi_gian_tao) < h.den_ngay)
        )
    ) THROW 51220, N'Người đặt hộ phải là lễ tân của chi nhánh khi tạo lịch.', 1;
END;
GO

/* Chặn đường ghi trực tiếp vượt số buổi PT còn lại của một đăng ký. */
CREATE OR ALTER TRIGGER dbo.trg_lich_pt_quyen_loi ON dbo.lich_hen_pt
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted l
        JOIN dbo.dang_ky_goi d WITH (UPDLOCK, HOLDLOCK) ON d.ma_dk = l.ma_dk
        JOIN dbo.goi_dich_vu g ON g.ma_goi = d.ma_goi
        WHERE l.trang_thai = 'da_dat' AND (
            d.ma_cn <> l.ma_cn OR g.loai <> 'pt_1_1'
            OR d.trang_thai <> 'con_hieu_luc'
            OR NOT EXISTS (SELECT 1 FROM dbo.khung_pt k WHERE k.ma_khung = l.ma_khung AND k.dang_mo = 1)
            OR l.ngay_hen NOT BETWEEN d.ngay_bat_dau AND d.ngay_het_han
            OR d.so_buoi_pt_con_lai IS NULL
            OR d.so_buoi_pt_con_lai < (
                SELECT COUNT(*) FROM dbo.lich_hen_pt p
                WHERE p.ma_dk = d.ma_dk AND p.trang_thai = 'da_dat'
            )
        )
    ) THROW 51223, N'Đăng ký PT hết hạn, tạm dừng hoặc không đủ buổi để giữ lịch.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_danh_gia_pt_hop_le ON dbo.danh_gia_hlv
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted dg
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.buoi_day_pt b
            JOIN dbo.lich_hen_pt l ON l.ma_lich = b.ma_lich
            JOIN dbo.dang_ky_goi dk ON dk.ma_dk = l.ma_dk
            WHERE b.ma_buoi_day = dg.ma_buoi_day AND dg.ma_hv = dk.ma_hv
              AND b.ket_qua = 'hoan_thanh' AND l.trang_thai = 'da_hoan_thanh'
              AND dg.thoi_gian_danh_gia >= b.thoi_gian_kt_thuc_te
        )
    ) THROW 51221, N'Chỉ hội viên dự buổi hoàn thành mới được đánh giá sau buổi học.', 1;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_danh_gia_pt
    @id VARCHAR(20), @ma_lich VARCHAR(20), @ma_hv VARCHAR(20),
    @diem TINYINT, @nhan_xet NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @diem IS NULL OR @diem NOT BETWEEN 1 AND 5
        THROW 51217, N'Điểm phải từ 1 đến 5.', 1;
    BEGIN TRANSACTION;
    DECLARE @bd VARCHAR(20);
    SELECT @bd = b.ma_buoi_day
    FROM dbo.buoi_day_pt b WITH (UPDLOCK, ROWLOCK)
    JOIN dbo.lich_hen_pt l ON l.ma_lich = b.ma_lich
    JOIN dbo.dang_ky_goi d ON d.ma_dk = l.ma_dk
    WHERE l.ma_lich = @ma_lich AND d.ma_hv = @ma_hv
      AND l.trang_thai = 'da_hoan_thanh' AND b.ket_qua = 'hoan_thanh';
    IF @bd IS NULL
        THROW 51218, N'Chỉ hội viên của lần hẹn đã hoàn thành và có tham dự được đánh giá.', 1;
    IF EXISTS (SELECT 1 FROM dbo.danh_gia_hlv WHERE ma_buoi_day = @bd)
        THROW 51219, N'Lần hẹn đã được đánh giá.', 1;
    INSERT dbo.danh_gia_hlv(ma_danh_gia, ma_buoi_day, ma_hv, diem, nhan_xet, thoi_gian_danh_gia)
    VALUES (@id, @bd, @ma_hv, @diem, @nhan_xet, SYSDATETIME());
    COMMIT TRANSACTION;
END;
GO
