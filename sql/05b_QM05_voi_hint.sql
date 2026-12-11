/* Chỉ chạy ở trạng thái SAU, vì hint tham chiếu chỉ mục lọc ix_nktk_xuat_ban_tg.
   Optimizer tự chọn quét toàn bộ ix_nktk_sp_cn_tg (693 trang); ép chỉ mục lọc chỉ đọc đúng khoảng ngày. */
--@id QM05H | Thấp, 1-2 lần/tháng (QT-F14) | Doanh thu hàng hóa theo chi nhánh trong quý, ép chỉ mục lọc
SELECT n.ma_cn, doanh_thu = -SUM(n.so_luong_thay_doi * n.don_gia)
FROM dbo.nhat_ky_ton_kho n WITH (INDEX(ix_nktk_xuat_ban_tg))
WHERE n.loai_gd IN ('xuat_ban', 'hoan_huy') AND n.thoi_gian_gd >= CAST('2026-04-01' AS DATETIME2(0)) AND n.thoi_gian_gd < CAST('2026-07-01' AS DATETIME2(0))
GROUP BY n.ma_cn
ORDER BY n.ma_cn;
GO
