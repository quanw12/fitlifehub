using System.Data;
using FitLifeHub.App.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace FitLifeHub.App.Controllers;

public class HoiVienController(ISqlDb db) : Controller
{
    public async Task<IActionResult> Index(string? tim)
    {
        ViewBag.Tim = tim;
        ViewBag.Cua = await db.QueryAsync("SELECT ma_cua, ten_cua FROM dbo.cua_kiem_soat WHERE trang_thai = 'hoat_dong' ORDER BY ma_cua");
        ViewBag.HoiVien = string.IsNullOrWhiteSpace(tim) ? new DataTable() : await db.QueryAsync("""
            SELECT ma_hv, ho_ten, sdt, trang_thai FROM dbo.hoi_vien
            WHERE ma_hv = @tim OR sdt = @tim OR cccd = @tim
            """, p => p.Ma("@tim", tim.Trim()));
        ViewBag.Goi = string.IsNullOrWhiteSpace(tim) ? new DataTable() : await db.QueryAsync("""
            SELECT d.ma_dk, g.ten_goi, d.ma_cn, d.ngay_bat_dau, d.ngay_het_han,
                   d.so_buoi_pt_con_lai, d.trang_thai
            FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv = d.ma_hv
            JOIN dbo.goi_dich_vu g ON g.ma_goi = d.ma_goi
            WHERE h.ma_hv = @tim OR h.sdt = @tim OR h.cccd = @tim
            ORDER BY d.ngay_bat_dau DESC
            """, p => p.Ma("@tim", tim.Trim()));
        return View();
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Tao(string? hoTen, string? sdt, string? cccd, string? gioiTinh, DateOnly? ngaySinh)
    {
        if (!ModelState.IsValid || string.IsNullOrWhiteSpace(hoTen) || hoTen.Trim().Length > 100 ||
            sdt?.Trim() is not { Length: >= 8 and <= 15 } phone || !phone.All(char.IsAsciiDigit) ||
            cccd?.Trim() is not { Length: 12 } identity || !identity.All(char.IsAsciiDigit) ||
            gioiTinh is not ("nam" or "nu" or "khac") || ngaySinh is null)
        {
            TempData["Err"] = "Kiểm tra họ tên, số điện thoại, CCCD, ngày sinh và giới tính.";
            return RedirectToAction(nameof(Index));
        }
        var maHv = "HV" + Guid.NewGuid().ToString("N")[..18];
        try
        {
            await db.ExecuteAsync("""
                INSERT dbo.hoi_vien(ma_hv, ho_ten, sdt, cccd, gioi_tinh, ngay_sinh, ngay_dang_ky, trang_thai)
                VALUES (@hv, @ten, @sdt, @cccd, @gt, @sinh, CONVERT(date,SYSDATETIME()), 'hoat_dong')
                """, p =>
                {
                    p.Ma("@hv", maHv); p.Chu("@ten", hoTen.Trim()); p.Ma("@sdt", phone);
                    p.Ma("@cccd", identity); p.Ma("@gt", gioiTinh); p.Ngay("@sinh", ngaySinh.Value);
                });
            TempData["Ok"] = $"Đã tạo hội viên {maHv}.";
            return RedirectToAction(nameof(Index), new { tim = maHv });
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627 or 547)
        {
            TempData["Err"] = ex.Number == 547 ? "Hội viên phải đủ 16 tuổi." : "Số điện thoại hoặc CCCD đã được đăng ký.";
            return RedirectToAction(nameof(Index));
        }
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> BaoLuu(string? maDk, bool moLai, string? tim)
    {
        if (string.IsNullOrWhiteSpace(maDk) || maDk.Trim().Length > 20)
            TempData["Err"] = "Nhập mã đăng ký gói.";
        else
        {
            try
            {
                await db.QueryAsync("dbo.sp_bao_luu_goi", p =>
                {
                    p.Ma("@ma_dk", maDk.Trim());
                    p.Add("@mo_lai", SqlDbType.Bit).Value = moLai;
                }, isProc: true);
                TempData["Ok"] = moLai ? "Đã mở lại gói." : "Đã bảo lưu gói.";
            }
            catch (SqlException ex) when (ex.Number is >= 51008 and <= 51010)
            {
                TempData["Err"] = ex.Message;
            }
        }
        return RedirectToAction(nameof(Index), new { tim });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Quet(string? maHv, string? maCua, bool ra)
    {
        if (string.IsNullOrWhiteSpace(maHv) || maHv.Trim().Length > 20 ||
            string.IsNullOrWhiteSpace(maCua) || maCua.Trim().Length > 20)
        {
            TempData["Err"] = "Nhập mã hội viên và chọn cửa kiểm soát.";
            return RedirectToAction(nameof(Index));
        }
        try
        {
            var rows = await db.QueryAsync(ra ? "dbo.sp_check_out" : "dbo.sp_check_in", p =>
            {
                p.Ma("@ma_hv", maHv.Trim()); p.Ma("@ma_cua", maCua.Trim());
            }, isProc: true);
            if (ra || rows.Rows[0]["ket_qua"].ToString() == "hop_le")
                TempData["Ok"] = ra ? "Đã ghi nhận lượt ra." : "Đã ghi nhận lượt vào.";
            else
                TempData["Err"] = "Từ chối vào. Kiểm tra gói tại chi nhánh hoặc lượt vào đang mở.";
        }
        catch (SqlException ex) when (ex.Number is >= 51002 and <= 51005)
        {
            TempData["Err"] = ex.Message;
        }
        return RedirectToAction(nameof(Index), new { tim = maHv.Trim() });
    }

    public async Task<IActionResult> LapDay(string? maCn, DateOnly? tu, DateOnly? den)
    {
        ViewBag.ChiNhanh = await db.QueryAsync("SELECT ma_cn, ten_cn FROM dbo.chi_nhanh ORDER BY ma_cn");
        ViewBag.MaCn = maCn;
        ViewBag.Tu = tu;
        ViewBag.Den = den;
        if (string.IsNullOrWhiteSpace(maCn) || tu is null || den is null)
            return View(new DataTable());
        if (den.Value.DayNumber - tu.Value.DayNumber is < 1 or > 31)
        {
            ViewBag.Err = "Chọn khoảng từ 1 đến 31 ngày.";
            return View(new DataTable());
        }
        try
        {
            return View(await db.QueryAsync("dbo.sp_lap_day", p =>
            {
                p.Ma("@ma_cn", maCn); p.Ngay("@tu", tu.Value); p.Ngay("@den", den.Value);
            }, isProc: true));
        }
        catch (SqlException ex) when (ex.Number == 51007)
        {
            ViewBag.Err = ex.Message;
            return View(new DataTable());
        }
    }
}
