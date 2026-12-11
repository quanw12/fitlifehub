using System.Data;
using FitLifeHub.App.Data;

namespace FitLifeHub.App.Repositories;

public class ChiNhanhRepository(ISqlDb db)
{
    public Task<DataTable> LayTatCa() => db.QueryAsync("SELECT ma_cn, ten_cn FROM dbo.chi_nhanh ORDER BY ma_cn");
}

/// <summary>Nhân sự và VĐ5. Mã QM khớp sql/05_truy_van_mang_quan.sql.</summary>
public class NhanSuRepository(ISqlDb db)
{
    /// <summary>QM02, QT-F02: nhân sự đang làm tại chi nhánh.</summary>
    public Task<DataTable> DangLamTaiChiNhanh(string maCn) => db.QueryAsync(
        "SELECT ma_nv, ho_ten, chuc_vu, sdt FROM dbo.nhan_vien WHERE ma_cn_hien_tai = @ma_cn ORDER BY chuc_vu, ho_ten",
        p => p.Ma("@ma_cn", maCn));

    /// <summary>QM06, QT-F07: nhân viên thuộc chi nhánh nào tại ngày T (RB-Q05).</summary>
    public Task<DataTable> TaiThoiDiem(string maNv, DateOnly ngay) => db.QueryAsync(
        @"SELECT ct.ma_nv, ct.ma_cn, cn.ten_cn, ct.tu_ngay, ct.den_ngay, ct.chuc_vu
            FROM dbo.tvf_nv_chi_nhanh_tai_thoi_diem(@ma_nv, @ngay) ct
            JOIN dbo.chi_nhanh cn ON cn.ma_cn = ct.ma_cn",
        p => { p.Ma("@ma_nv", maNv); p.Ngay("@ngay", ngay); });

    public Task<DataTable> LichSu(string maNv) => db.QueryAsync(
        @"SELECT l.ma_ls, l.ma_cn, cn.ten_cn, l.tu_ngay, l.den_ngay, l.chuc_vu, l.loai_thay_doi, l.ghi_chu
            FROM dbo.lich_su_cong_tac l JOIN dbo.chi_nhanh cn ON cn.ma_cn = l.ma_cn
           WHERE l.ma_nv = @ma_nv ORDER BY l.tu_ngay",
        p => p.Ma("@ma_nv", maNv));

    /// <summary>QT-F05: gọi sp_dieu_chuyen_nv, thủ tục lo giao dịch và RB-Q19.</summary>
    public Task DieuChuyen(string maNv, string maCnMoi, DateOnly ngay, string? ghiChu) => db.ExecuteAsync(
        "EXEC dbo.sp_dieu_chuyen_nv @ma_nv, @ma_cn_moi, @ngay, @ma_ls_moi, @ghi_chu",
        p =>
        {
            p.Ma("@ma_nv", maNv); p.Ma("@ma_cn_moi", maCnMoi); p.Ngay("@ngay", ngay);
            p.Ma("@ma_ls_moi", "LS" + DateTime.Now.ToString("yyMMddHHmmssfff"));
            p.Chu("@ghi_chu", ghiChu);
        });
}

public class TonKhoRepository(ISqlDb db)
{
    /// <summary>QM01, QT-F09: tồn kho một chi nhánh kèm cảnh báo.</summary>
    public Task<DataTable> TheoChiNhanh(string maCn) => db.QueryAsync(
        @"SELECT p.ma_sp, p.ten_sp, p.loai_sp, t.so_luong, t.muc_canh_bao,
                 tinh_trang = CASE WHEN t.so_luong <= t.muc_canh_bao THEN N'Cần nhập' ELSE N'Đủ' END
            FROM dbo.ton_kho t JOIN dbo.san_pham p ON p.ma_sp = t.ma_sp
           WHERE t.ma_cn = @ma_cn ORDER BY p.ten_sp",
        p => p.Ma("@ma_cn", maCn));

    /// <summary>QM03: thẻ kho một sản phẩm tại chi nhánh trong khoảng [tu, den).</summary>
    public Task<DataTable> TheKho(string maSp, string maCn, DateOnly tu, DateOnly den) => db.QueryAsync(
        @"SELECT thoi_gian_gd, loai_gd, so_luong_thay_doi, don_gia, ma_hd
            FROM dbo.nhat_ky_ton_kho
           WHERE ma_sp = @ma_sp AND ma_cn = @ma_cn AND thoi_gian_gd >= CAST(@tu AS DATETIME2(0)) AND thoi_gian_gd < CAST(@den AS DATETIME2(0))
           ORDER BY thoi_gian_gd",
        p => { p.Ma("@ma_sp", maSp); p.Ma("@ma_cn", maCn); p.ThoiDiem("@tu", tu); p.ThoiDiem("@den", den); });

    /// <summary>QM04: top 10 sản phẩm bán chạy của chi nhánh.</summary>
    public Task<DataTable> BanChay(string maCn, DateOnly tu, DateOnly den) => db.QueryAsync(
        @"SELECT TOP (10) n.ma_sp, p.ten_sp, so_ban = -SUM(n.so_luong_thay_doi), doanh_thu = -SUM(n.so_luong_thay_doi * n.don_gia)
            FROM dbo.nhat_ky_ton_kho n JOIN dbo.san_pham p ON p.ma_sp = n.ma_sp
           WHERE n.loai_gd IN ('xuat_ban', 'hoan_huy') AND n.ma_cn = @ma_cn AND n.thoi_gian_gd >= CAST(@tu AS DATETIME2(0)) AND n.thoi_gian_gd < CAST(@den AS DATETIME2(0))
           GROUP BY n.ma_sp, p.ten_sp HAVING -SUM(n.so_luong_thay_doi) > 0 ORDER BY so_ban DESC",
        p => { p.Ma("@ma_cn", maCn); p.ThoiDiem("@tu", tu); p.ThoiDiem("@den", den); });
}

/// <summary>VĐ5: hoa hồng PT theo chi nhánh công tác tại ngày dạy.</summary>
public class HoaHongRepository(ISqlDb db)
{
    public Task<DataTable> TinhHoaHong(DateOnly tu, DateOnly den, string? maCn) => db.QueryAsync(
        "dbo.sp_tinh_hoa_hong_pt",
        p => { p.ThoiDiem("@tu", tu); p.ThoiDiem("@den", den); p.Ma("@ma_cn", maCn); },
        isProc: true);

    /// <summary>QM08, RB-Q14: buổi dạy lệch chi nhánh công tác.</summary>
    public Task<DataTable> DoiSoat(DateOnly tu, DateOnly den) => db.QueryAsync(
        @"SELECT b.ma_buoi_day, b.ma_nv, chi_nhanh_day = b.ma_cn, chi_nhanh_cong_tac = l.ma_cn, b.thoi_gian_bd_thuc_te
            FROM dbo.lich_su_cong_tac l
            JOIN dbo.buoi_day_pt b ON b.ma_nv = l.ma_nv AND b.thoi_gian_bd_thuc_te >= l.tu_ngay
                                  AND (l.den_ngay IS NULL OR b.thoi_gian_bd_thuc_te < l.den_ngay)
           WHERE l.chuc_vu = 'hlv' AND l.tu_ngay < @den AND (l.den_ngay IS NULL OR l.den_ngay > @tu)
             AND b.thoi_gian_bd_thuc_te >= CAST(@tu AS DATETIME2(0)) AND b.thoi_gian_bd_thuc_te < CAST(@den AS DATETIME2(0)) AND b.ma_cn <> l.ma_cn
           ORDER BY b.thoi_gian_bd_thuc_te",
        p => { p.ThoiDiem("@tu", tu); p.ThoiDiem("@den", den); });
}
