/* =====================================================================
   05_truy_van_mang_quan.sql: truy vấn đo TRƯỚC/SAU mảng Quân.
   Định dạng dành cho tools/benchmark.py: mỗi câu mở đầu bằng
   --@id <mã> | <tần suất> | <mô tả>, các câu cách nhau bằng GO.
   Kỳ đo: tháng 06/2026, chi nhánh CN03.
   ===================================================================== */
--@id QM01 | Cao, 400-800 lần/ngày (QT-F09) | Xem tồn kho của một chi nhánh
SELECT p.ma_sp, p.ten_sp, p.loai_sp, t.so_luong, t.muc_canh_bao
FROM dbo.ton_kho t JOIN dbo.san_pham p ON p.ma_sp = t.ma_sp
WHERE t.ma_cn = 'CN03'
ORDER BY p.ten_sp;
GO
--@id QM02 | Cao, 40-80 lần/ngày (QT-F02) | Nhân sự đang làm tại một chi nhánh
SELECT ma_nv, ho_ten, chuc_vu, sdt FROM dbo.nhan_vien WHERE ma_cn_hien_tai = 'CN03';
GO
--@id QM03 | Cao, 12 báo cáo/ngày (QT-F14) | Thẻ kho một sản phẩm tại một chi nhánh trong tháng
SELECT thoi_gian_gd, loai_gd, so_luong_thay_doi, don_gia, ma_hd
FROM dbo.nhat_ky_ton_kho
WHERE ma_sp = 'SP005' AND ma_cn = 'CN03' AND thoi_gian_gd >= CAST('2026-06-01' AS DATETIME2(0)) AND thoi_gian_gd < CAST('2026-07-01' AS DATETIME2(0))
ORDER BY thoi_gian_gd;
GO
--@id QM04 | Trung bình, 12 báo cáo/ngày (QT-F14) | Top 10 sản phẩm bán chạy của chi nhánh trong tháng
SELECT TOP (10) n.ma_sp, p.ten_sp, so_ban = -SUM(n.so_luong_thay_doi), doanh_thu = -SUM(n.so_luong_thay_doi * n.don_gia)
FROM dbo.nhat_ky_ton_kho n JOIN dbo.san_pham p ON p.ma_sp = n.ma_sp
WHERE n.loai_gd IN ('xuat_ban', 'hoan_huy') AND n.ma_cn = 'CN03' AND n.thoi_gian_gd >= CAST('2026-06-01' AS DATETIME2(0)) AND n.thoi_gian_gd < CAST('2026-07-01' AS DATETIME2(0))
GROUP BY n.ma_sp, p.ten_sp
HAVING -SUM(n.so_luong_thay_doi) > 0
ORDER BY so_ban DESC;
GO
--@id QM05 | Thấp, 1-2 lần/tháng (QT-F14) | Doanh thu hàng hóa theo chi nhánh trong quý
SELECT n.ma_cn, doanh_thu = -SUM(n.so_luong_thay_doi * n.don_gia)
FROM dbo.nhat_ky_ton_kho n
WHERE n.loai_gd IN ('xuat_ban', 'hoan_huy') AND n.thoi_gian_gd >= CAST('2026-04-01' AS DATETIME2(0)) AND n.thoi_gian_gd < CAST('2026-07-01' AS DATETIME2(0))
GROUP BY n.ma_cn
ORDER BY n.ma_cn;
GO
--@id QM06 | Thấp, 1-2 lần/tháng (QT-F07) | Một PT thuộc chi nhánh nào tại ngày T
SELECT ct.ma_cn, ct.tu_ngay, ct.den_ngay
FROM dbo.tvf_nv_chi_nhanh_tai_thoi_diem('NV0007', '2026-06-15') ct;
GO
--@id QM07A | VĐ5, cách cũ, kết quả SAI | Hoa hồng tháng theo chi nhánh hiện tại của PT
SELECT cn.ma_cn, so_buoi = COUNT(*), hoa_hong = COUNT(*) * cn.muc_hoa_hong_moi_buoi
FROM dbo.buoi_day_pt b
JOIN dbo.nhan_vien nv ON nv.ma_nv = b.ma_nv
JOIN dbo.chi_nhanh cn ON cn.ma_cn = nv.ma_cn_hien_tai
WHERE b.thoi_gian_bd_thuc_te >= CAST('2026-06-01' AS DATETIME2(0)) AND b.thoi_gian_bd_thuc_te < CAST('2026-07-01' AS DATETIME2(0))
  AND b.ket_qua IN ('hoan_thanh','vang_mat')
GROUP BY cn.ma_cn, cn.muc_hoa_hong_moi_buoi
ORDER BY cn.ma_cn;
GO
--@id QM07B | VĐ5, thấp, 1-2 lần/tháng, 4.500-12.000 buổi | Hoa hồng tháng theo chi nhánh công tác tại ngày dạy
SELECT l.ma_cn, so_buoi = COUNT(*), hoa_hong = COUNT(*) * cn.muc_hoa_hong_moi_buoi
FROM dbo.lich_su_cong_tac l
JOIN dbo.buoi_day_pt b ON b.ma_nv = l.ma_nv AND b.thoi_gian_bd_thuc_te >= l.tu_ngay AND (l.den_ngay IS NULL OR b.thoi_gian_bd_thuc_te < l.den_ngay)
JOIN dbo.chi_nhanh cn ON cn.ma_cn = l.ma_cn
WHERE l.chuc_vu = 'hlv' AND l.tu_ngay < CAST('2026-07-01' AS DATETIME2(0)) AND (l.den_ngay IS NULL OR l.den_ngay > CAST('2026-06-01' AS DATETIME2(0)))
  AND b.thoi_gian_bd_thuc_te >= CAST('2026-06-01' AS DATETIME2(0)) AND b.thoi_gian_bd_thuc_te < CAST('2026-07-01' AS DATETIME2(0))
  AND b.ket_qua IN ('hoan_thanh','vang_mat')
GROUP BY l.ma_cn, cn.muc_hoa_hong_moi_buoi
ORDER BY l.ma_cn;
GO
--@id QM07C | VĐ5, đối chứng | Hoa hồng tháng bằng CROSS APPLY từng buổi (đúng nhưng seek theo từng dòng)
SELECT ct.ma_cn, so_buoi = COUNT(*), hoa_hong = COUNT(*) * cn.muc_hoa_hong_moi_buoi
FROM dbo.buoi_day_pt b
CROSS APPLY dbo.tvf_nv_chi_nhanh_tai_thoi_diem(b.ma_nv, CAST(b.thoi_gian_bd_thuc_te AS DATE)) ct
JOIN dbo.chi_nhanh cn ON cn.ma_cn = ct.ma_cn
WHERE b.thoi_gian_bd_thuc_te >= CAST('2026-06-01' AS DATETIME2(0)) AND b.thoi_gian_bd_thuc_te < CAST('2026-07-01' AS DATETIME2(0))
  AND b.ket_qua IN ('hoan_thanh','vang_mat')
GROUP BY ct.ma_cn, cn.muc_hoa_hong_moi_buoi
ORDER BY ct.ma_cn;
GO
--@id QM08 | VĐ5, thấp, 1-2 lần/tháng (RB-Q14) | Đối soát buổi dạy lệch chi nhánh công tác trong tháng
SELECT b.ma_buoi_day, b.ma_nv, chi_nhanh_day = b.ma_cn, chi_nhanh_cong_tac = l.ma_cn, b.thoi_gian_bd_thuc_te
FROM dbo.lich_su_cong_tac l
JOIN dbo.buoi_day_pt b ON b.ma_nv = l.ma_nv AND b.thoi_gian_bd_thuc_te >= l.tu_ngay AND (l.den_ngay IS NULL OR b.thoi_gian_bd_thuc_te < l.den_ngay)
WHERE l.chuc_vu = 'hlv' AND l.tu_ngay < CAST('2026-07-01' AS DATETIME2(0)) AND (l.den_ngay IS NULL OR l.den_ngay > CAST('2026-06-01' AS DATETIME2(0)))
  AND b.thoi_gian_bd_thuc_te >= CAST('2026-06-01' AS DATETIME2(0)) AND b.thoi_gian_bd_thuc_te < CAST('2026-07-01' AS DATETIME2(0))
  AND b.ma_cn <> l.ma_cn
ORDER BY b.thoi_gian_bd_thuc_te;
GO
