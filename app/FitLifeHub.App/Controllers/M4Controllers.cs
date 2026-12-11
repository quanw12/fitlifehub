using System.Data;
using FitLifeHub.App.Data;
using FitLifeHub.App.Repositories;
using Microsoft.AspNetCore.Mvc;

namespace FitLifeHub.App.Controllers;

internal static class Ky
{
    /// <summary>Mặc định xem tháng liền trước; tháng ngoài 01/2000-12/2100 thì trả tháng hiện tại.</summary>
    public static DateOnly DauThang(DateOnly? ngay)
    {
        var h = ngay ?? DateOnly.FromDateTime(DateTime.Today).AddMonths(-1);
        var dau = new DateOnly(h.Year, h.Month, 1);
        if (dau < new DateOnly(2000, 1, 1) || dau > new DateOnly(2100, 12, 1))
            dau = new DateOnly(DateTime.Today.Year, DateTime.Today.Month, 1);
        return dau;
    }
}

/// <summary>Module M4: nhân sự, tra cứu theo thời điểm (VĐ5), lịch sử và điều chuyển.</summary>
public class NhanSuController(ChiNhanhRepository cn, NhanSuRepository ns) : Controller
{
    public async Task<IActionResult> Index(string? maCn)
    {
        ViewBag.ChiNhanh = await cn.LayTatCa();
        ViewBag.MaCn = maCn;
        ViewBag.Rows = string.IsNullOrEmpty(maCn) ? new DataTable() : await ns.DangLamTaiChiNhanh(maCn);
        return View();
    }

    public async Task<IActionResult> TaiThoiDiem(string? maNv, DateOnly? ngay)
    {
        ViewBag.MaNv = maNv;
        ViewBag.Ngay = ngay;
        ViewBag.Rows = string.IsNullOrEmpty(maNv) || ngay is null ? new DataTable() : await ns.TaiThoiDiem(maNv, ngay.Value);
        return View();
    }

    public async Task<IActionResult> LichSu(string? maNv)
    {
        ViewBag.ChiNhanh = await cn.LayTatCa();
        ViewBag.MaNv = maNv;
        ViewBag.Rows = string.IsNullOrEmpty(maNv) ? new DataTable() : await ns.LichSu(maNv);
        return View();
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> DieuChuyen(string? maNv, string? maCnMoi, DateOnly? ngay, string? ghiChu)
    {
        maNv = maNv?.Trim();
        maCnMoi = maCnMoi?.Trim();
        if (!ModelState.IsValid || string.IsNullOrEmpty(maNv) || maNv.Length > 20 ||
            string.IsNullOrEmpty(maCnMoi) || maCnMoi.Length > 20 || ngay is null || ghiChu?.Length > 255)
        {
            TempData["Err"] = "Kiểm tra mã nhân viên, chi nhánh đích và ngày hiệu lực. Ghi chú tối đa 255 ký tự.";
            return RedirectToAction(nameof(LichSu), new { maNv });
        }

        try
        {
            await ns.DieuChuyen(maNv, maCnMoi, ngay.Value, ghiChu);
            TempData["Ok"] = $"Đã điều chuyển {maNv} sang {maCnMoi} từ ngày {ngay:dd/MM/yyyy}.";
        }
        catch (Microsoft.Data.SqlClient.SqlException ex)
        {
            TempData["Err"] = ex.Message;
        }
        return RedirectToAction(nameof(LichSu), new { maNv });
    }
}

/// <summary>Module M4: tồn kho, thẻ kho, sản phẩm bán chạy.</summary>
public class TonKhoController(ChiNhanhRepository cn, TonKhoRepository tk) : Controller
{
    public async Task<IActionResult> Index(string? maCn)
    {
        ViewBag.ChiNhanh = await cn.LayTatCa();
        ViewBag.MaCn = maCn;
        ViewBag.Rows = string.IsNullOrEmpty(maCn) ? new DataTable() : await tk.TheoChiNhanh(maCn);
        return View();
    }

    public async Task<IActionResult> TheKho(string? maSp, string? maCn, DateOnly? thang)
    {
        var t = Ky.DauThang(thang);
        ViewBag.ChiNhanh = await cn.LayTatCa();
        ViewBag.MaSp = maSp; ViewBag.MaCn = maCn; ViewBag.Thang = t;
        ViewBag.Rows = string.IsNullOrEmpty(maSp) || string.IsNullOrEmpty(maCn)
            ? new DataTable() : await tk.TheKho(maSp, maCn, t, t.AddMonths(1));
        return View();
    }

    public async Task<IActionResult> BanChay(string? maCn, DateOnly? thang)
    {
        var t = Ky.DauThang(thang);
        ViewBag.ChiNhanh = await cn.LayTatCa();
        ViewBag.MaCn = maCn; ViewBag.Thang = t;
        ViewBag.Rows = string.IsNullOrEmpty(maCn) ? new DataTable() : await tk.BanChay(maCn, t, t.AddMonths(1));
        return View();
    }
}

/// <summary>Module M4: tổng quan nhân sự, cảnh báo tồn, hoa hồng PT (VĐ5), đối soát.</summary>
public class DashboardController(ISqlDb db, HoaHongRepository hh) : Controller
{
    public async Task<IActionResult> Index(DateOnly? thang)
    {
        var t = Ky.DauThang(thang);
        ViewBag.Thang = t;
        ViewBag.NhanSu = await db.QueryAsync(
            @"SELECT c.ma_cn, c.ten_cn, so_nhan_vien = COUNT(v.ma_nv), so_hlv = SUM(CASE WHEN v.chuc_vu = 'hlv' THEN 1 ELSE 0 END)
                FROM dbo.chi_nhanh c LEFT JOIN dbo.nhan_vien v ON v.ma_cn_hien_tai = c.ma_cn
               GROUP BY c.ma_cn, c.ten_cn ORDER BY c.ma_cn");
        ViewBag.CanhBao = await db.QueryAsync(
            @"SELECT c.ten_cn, p.ten_sp, t.so_luong, t.muc_canh_bao
                FROM dbo.ton_kho t JOIN dbo.san_pham p ON p.ma_sp = t.ma_sp JOIN dbo.chi_nhanh c ON c.ma_cn = t.ma_cn
               WHERE t.so_luong <= t.muc_canh_bao ORDER BY c.ten_cn, p.ten_sp");
        ViewBag.HoaHong = await hh.TinhHoaHong(t, t.AddMonths(1), null);
        ViewBag.DoiSoat = await hh.DoiSoat(t, t.AddMonths(1));
        return View();
    }
}
