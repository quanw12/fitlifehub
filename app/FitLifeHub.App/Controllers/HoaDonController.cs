using System.Data;
using FitLifeHub.App.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace FitLifeHub.App.Controllers;

public class HoaDonController(ISqlDb db) : Controller
{
    public sealed record DongNhap(string? Loai, string? Ma, int SoLuong);

    public async Task<IActionResult> Index(string? maHd, string? maHv)
    {
        ViewBag.MaHd = maHd;
        ViewBag.MaHv = maHv;
        ViewBag.ChiNhanh = await db.QueryAsync("SELECT ma_cn, ten_cn FROM dbo.chi_nhanh ORDER BY ma_cn");
        ViewBag.HoaDon = await db.QueryAsync("""
            SELECT TOP(50) ma_hd, ma_hv, ma_cn, ngay_lap, tong_thanh_toan, trang_thai
            FROM dbo.hoa_don WHERE (@hd IS NULL OR ma_hd=@hd) AND (@hv IS NULL OR ma_hv=@hv)
            ORDER BY ngay_lap DESC, ma_hd DESC
            """, p => { p.Ma("@hd", maHd); p.Ma("@hv", maHv); });
        ViewBag.Dong = maHd is null ? new DataTable() : await db.QueryAsync("""
            SELECT stt, loai_dong, COALESCE(ma_goi,ma_sp) AS ma_hang, so_luong, don_gia, thanh_tien
            FROM dbo.chi_tiet_hoa_don WHERE ma_hd=@hd ORDER BY stt
            """, p => p.Ma("@hd", maHd));
        ViewBag.ThanhToan = maHd is null ? new DataTable() : await db.QueryAsync("""
            SELECT ma_thanh_toan, hinh_thuc, so_tien, trang_thai, thoi_gian_thanh_toan
            FROM dbo.thanh_toan WHERE ma_hd=@hd ORDER BY thoi_gian_thanh_toan
            """, p => p.Ma("@hd", maHd));
        return View();
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Tao(string? maHv, string? maCn, string? maNv, decimal giamGia, List<DongNhap> dong)
    {
        var coMa = dong.Where(d => !string.IsNullOrWhiteSpace(d.Ma)).ToList();
        if (!ModelState.IsValid || !LaMa(maHv) || !LaMa(maCn) || !LaMa(maNv) || giamGia is < 0 or > 999999999999 ||
            coMa.Count == 0 || coMa.Any(d => !LaMa(d.Ma) || d.Loai is not ("goi" or "san_pham") || d.SoLuong <= 0))
        {
            TempData["Err"] = "Kiểm tra mã hội viên, chi nhánh, nhân viên, dòng mua và giảm giá.";
            return RedirectToAction(nameof(Index));
        }
        var rows = new DataTable();
        rows.Columns.Add("stt", typeof(int));
        rows.Columns.Add("loai", typeof(string));
        rows.Columns.Add("ma", typeof(string));
        rows.Columns.Add("so_luong", typeof(int));
        foreach (var d in coMa)
            rows.Rows.Add(rows.Rows.Count + 1, d.Loai, d.Ma!.Trim(), d.SoLuong);
        var maHd = MaMoi("HD");
        return await Ghi("dbo.sp_tao_hoa_don", p =>
        {
            p.Ma("@ma_hd", maHd);
            p.Ma("@ma_hv", maHv!.Trim());
            p.Ma("@ma_cn", maCn!.Trim());
            p.Ma("@ma_nv", maNv!.Trim());
            Tien(p, "@giam_gia", giamGia);
            var danhSach = p.Add("@dong", SqlDbType.Structured);
            danhSach.TypeName = "dbo.DongHoaDon";
            danhSach.Value = rows;
        }, maHd, "Đã lập hóa đơn.", quayVeDanhSachKhiLoi: true);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public Task<IActionResult> ThanhToan(string? maHd, decimal soTien, string? hinhThuc, bool thanhCong, string? maNgoai)
    {
        if (!ModelState.IsValid || !LaMa(maHd) || soTien is < 0 or > 999999999999 ||
            hinhThuc is not ("tien_mat" or "the" or "vnpay") || maNgoai?.Trim().Length > 50)
        {
            TempData["Err"] = "Kiểm tra mã hóa đơn, số tiền, hình thức và mã giao dịch.";
            return Task.FromResult<IActionResult>(RedirectToAction(nameof(Index), new { maHd }));
        }
        return Ghi("dbo.sp_thanh_toan", p =>
        {
            p.Ma("@ma_hd", maHd!.Trim());
            p.Ma("@ma_tt", MaMoi("TT"));
            Tien(p, "@so_tien", soTien);
            p.Ma("@hinh_thuc", hinhThuc);
            p.Add("@thanh_cong", SqlDbType.Bit).Value = thanhCong;
            p.Add("@ma_ngoai", SqlDbType.VarChar, 50).Value = string.IsNullOrWhiteSpace(maNgoai)
                ? DBNull.Value : maNgoai.Trim();
        }, maHd!.Trim(), "Đã ghi nhận giao dịch.");
    }

    [HttpPost, ValidateAntiForgeryToken]
    public Task<IActionResult> Huy(string? maHd, string? lyDo)
    {
        if (!LaMa(maHd) || string.IsNullOrWhiteSpace(lyDo) || lyDo.Trim().Length > 255)
        {
            TempData["Err"] = "Nhập mã hóa đơn và lý do hủy.";
            return Task.FromResult<IActionResult>(RedirectToAction(nameof(Index), new { maHd }));
        }
        return Ghi("dbo.sp_huy_hoa_don", p =>
        {
            p.Ma("@ma_hd", maHd!.Trim());
            p.Chu("@ly_do", lyDo.Trim());
        }, maHd!.Trim(), "Đã hủy hóa đơn.");
    }

    public async Task<IActionResult> BaoCao(string? maCn, DateOnly? thang, string? maHv)
    {
        var tu = Ky.DauThang(thang);
        ViewBag.ChiNhanh = await db.QueryAsync("SELECT ma_cn, ten_cn FROM dbo.chi_nhanh ORDER BY ma_cn");
        ViewBag.MaCn = maCn;
        ViewBag.Thang = tu;
        ViewBag.MaHv = maHv;
        ViewBag.DoanhThu = await db.QueryAsync("""
            SELECT loai_dich_vu, SUM(tong_doanh_thu) AS doanh_thu, SUM(so_hoa_don) AS so_hoa_don_theo_loai
            FROM dbo.doanh_thu_ngay
            WHERE ngay_doanh_thu>=@tu AND ngay_doanh_thu<@den AND (@cn IS NULL OR ma_cn=@cn)
            GROUP BY loai_dich_vu ORDER BY loai_dich_vu
            """, p => { p.Ngay("@tu", tu); p.Ngay("@den", tu.AddMonths(1)); p.Ma("@cn", maCn); });
        if (LaMa(maHv) && await db.ScalarAsync("""
            SELECT 1 FROM dbo.hoi_vien h WHERE ma_hv=@hv AND NOT EXISTS (
                SELECT 1 FROM dbo.loyalty_hoi_vien l WHERE l.ma_hv=h.ma_hv
                  AND l.thoi_gian_cap_nhat>=CONVERT(date,SYSDATETIME()))
            """, p => p.Ma("@hv", maHv)) is not null)
            await db.QueryAsync("dbo.sp_lam_moi_loyalty", p => p.Ma("@ma_hv", maHv), isProc: true);
        ViewBag.Hang = LaMa(maHv) ? await db.QueryAsync("""
            SELECT l.ma_hv, h.ten_hang, l.tong_chi_tieu_12t, l.diem_tich_luy
            FROM dbo.loyalty_hoi_vien l JOIN dbo.hang_thanh_vien h ON h.ma_hang=l.ma_hang
            WHERE l.ma_hv=@hv
            """, p => p.Ma("@hv", maHv)) : new DataTable();
        return View();
    }

    private async Task<IActionResult> Ghi(string proc, Action<SqlParameterCollection> bind, string maHd, string message,
        bool quayVeDanhSachKhiLoi = false)
    {
        try
        {
            await db.QueryAsync(proc, bind, isProc: true);
            TempData["Ok"] = message;
        }
        catch (SqlException ex) when (ex.Number is >= 51100 and <= 51111 or >= 50500 and <= 50599 or 51001 or 547 or 2601 or 2627)
        {
            TempData["Err"] = ex.Number is 2601 or 2627 ? "Mã giao dịch đã được sử dụng." : ex.Message;
            if (quayVeDanhSachKhiLoi) return RedirectToAction(nameof(Index));
        }
        return RedirectToAction(nameof(Index), new { maHd });
    }

    private static bool LaMa(string? ma) => ma?.Trim() is { Length: > 0 and <= 20 };
    private static string MaMoi(string prefix) => prefix + Guid.NewGuid().ToString("N")[..18];
    private static void Tien(SqlParameterCollection p, string ten, decimal giaTri)
    {
        var amount = p.Add(ten, SqlDbType.Decimal);
        amount.Precision = 12;
        amount.Scale = 0;
        amount.Value = giaTri;
    }
}
