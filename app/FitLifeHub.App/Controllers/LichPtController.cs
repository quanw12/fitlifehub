using System.Data;
using FitLifeHub.App.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace FitLifeHub.App.Controllers;

public class LichPtController(ISqlDb db) : Controller
{
    public async Task<IActionResult> Index(string? maCn, DateOnly? ngay, string? maHv)
    {
        ViewBag.ChiNhanh = await db.QueryAsync("SELECT ma_cn, ten_cn FROM dbo.chi_nhanh ORDER BY ma_cn");
        ViewBag.MaCn = maCn;
        ViewBag.Ngay = ngay ?? DateOnly.FromDateTime(DateTime.Today);
        ViewBag.MaHv = maHv;
        ViewBag.Khung = string.IsNullOrWhiteSpace(maCn) ? new DataTable() : await db.QueryAsync("""
            SELECT k.ma_khung, k.ma_nv, v.ho_ten, k.gio_bat_dau, k.ma_cn
            FROM dbo.khung_pt k JOIN dbo.nhan_vien v ON v.ma_nv=k.ma_nv
            JOIN dbo.lich_su_cong_tac l ON l.ma_nv=k.ma_nv AND l.ma_cn=k.ma_cn AND l.chuc_vu='hlv'
                AND k.ngay>=l.tu_ngay AND (k.ngay<l.den_ngay OR l.den_ngay IS NULL)
            WHERE k.ma_cn=@cn AND k.ngay=@ngay AND k.dang_mo=1 AND v.trang_thai='dang_lam'
              AND DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(time,'00:00'),k.gio_bat_dau),CONVERT(datetime2(0),k.ngay))>SYSDATETIME()
              AND NOT EXISTS(SELECT 1 FROM dbo.lich_hen_pt h WHERE h.ma_khung=k.ma_khung AND h.trang_thai='da_dat')
            ORDER BY k.gio_bat_dau, k.ma_nv
            """, p =>
            {
                p.Ma("@cn", maCn);
                p.Ngay("@ngay", ngay ?? DateOnly.FromDateTime(DateTime.Today));
            });
        ViewBag.Goi = string.IsNullOrWhiteSpace(maHv) ? new DataTable() : await db.QueryAsync("""
            SELECT d.ma_dk, d.ma_cn, g.ten_goi, d.so_buoi_pt_con_lai,
                   so_lich_dang_giu = giu.so_lich, so_buoi_co_the_dat = d.so_buoi_pt_con_lai - giu.so_lich,
                   d.ngay_het_han
            FROM dbo.dang_ky_goi d JOIN dbo.goi_dich_vu g ON g.ma_goi=d.ma_goi
            CROSS APPLY (SELECT so_lich=COUNT(*) FROM dbo.lich_hen_pt l
                         WHERE l.ma_dk=d.ma_dk AND l.trang_thai='da_dat') giu
            WHERE d.ma_hv=@hv AND d.trang_thai='con_hieu_luc' AND g.loai='pt_1_1'
              AND (@cn IS NULL OR d.ma_cn=@cn)
              AND @ngay BETWEEN d.ngay_bat_dau AND d.ngay_het_han
              AND d.so_buoi_pt_con_lai > giu.so_lich
            ORDER BY d.ngay_het_han DESC
            """, p =>
            {
                p.Ma("@hv", maHv);
                p.Ma("@cn", maCn);
                p.Ngay("@ngay", ngay ?? DateOnly.FromDateTime(DateTime.Today));
            });
        ViewBag.Lich = string.IsNullOrWhiteSpace(maHv) ? new DataTable() : await db.QueryAsync("""
            SELECT TOP(100) l.ma_lich, l.ma_nv, l.ma_cn, l.ngay_hen, l.gio_bat_dau, l.trang_thai, g.diem
            FROM dbo.lich_hen_pt l JOIN dbo.dang_ky_goi d ON d.ma_dk=l.ma_dk
            LEFT JOIN dbo.buoi_day_pt b ON b.ma_lich=l.ma_lich
            LEFT JOIN dbo.danh_gia_hlv g ON g.ma_buoi_day=b.ma_buoi_day
            WHERE d.ma_hv=@hv
            ORDER BY l.ngay_hen DESC, l.gio_bat_dau DESC
            """, p => p.Ma("@hv", maHv));
        return View();
    }

    [HttpPost, ValidateAntiForgeryToken]
    public Task<IActionResult> Khung(string? maNv, string? maCn, DateOnly? ngay, TimeOnly? gio, bool mo)
    {
        if (!ModelState.IsValid || !LaMa(maNv) || !LaMa(maCn) || ngay is null || gio is null)
            return Loi("Nhập HLV, chi nhánh, ngày và giờ.", maCn: maCn, ngay: ngay);
        return Ghi("dbo.sp_tao_khung_pt", p =>
        {
            p.Ma("@ma_nv", maNv!.Trim()); p.Ma("@ma_cn", maCn!.Trim()); p.Ngay("@ngay", ngay.Value);
            p.Add("@gio", SqlDbType.Time).Value = gio.Value.ToTimeSpan();
            p.Add("@mo", SqlDbType.Bit).Value = mo;
        }, mo ? "Đã mở khung." : "Đã khóa khung.", maCn: maCn, ngay: ngay);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public Task<IActionResult> Dat(string? maHv, string? maDk, int maKhung, string? leTan, string? maCn, DateOnly? ngay)
    {
        if (!ModelState.IsValid || !LaMa(maHv) || !LaMa(maDk) || maKhung <= 0 || leTan?.Trim().Length > 20)
            return Loi("Nhập hội viên, đăng ký gói và khung giờ.", maHv, maCn, ngay);
        return Ghi("dbo.sp_dat_lich_pt", p =>
        {
            p.Ma("@ma_lich", MaMoi("LH")); p.Ma("@ma_hv", maHv!.Trim()); p.Ma("@ma_dk", maDk!.Trim());
            p.Add("@ma_khung", SqlDbType.Int).Value = maKhung;
            p.Ma("@le_tan", string.IsNullOrWhiteSpace(leTan) ? null : leTan.Trim());
        }, "Đã đặt lịch.", maHv, maCn, ngay);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public Task<IActionResult> Huy(string? maLich, string? nguoiHuy, string? maHv, string? maCn, DateOnly? ngay)
    {
        if (!LaMa(maLich) || !LaMa(nguoiHuy)) return Loi("Nhập mã lịch và người hủy.", maHv, maCn, ngay);
        return Ghi("dbo.sp_huy_lich_pt", p =>
        {
            p.Ma("@ma_lich", maLich!.Trim()); p.Ma("@nguoi_huy", nguoiHuy!.Trim());
        }, "Đã hủy lịch.", maHv, maCn, ngay);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public Task<IActionResult> KetQua(string? maLich, string? maNv, string? ketQua, DateTime? batDau, DateTime? ketThuc, string? maHv, string? maCn, DateOnly? ngay)
    {
        if (!ModelState.IsValid || !LaMa(maLich) || !LaMa(maNv) || ketQua is not ("hoan_thanh" or "vang_mat") ||
            batDau is null || ketThuc is null)
            return Loi("Nhập lịch, HLV, kết quả và giờ thực tế.", maHv, maCn, ngay);
        return Ghi("dbo.sp_ket_qua_pt", p =>
        {
            p.Ma("@ma_lich", maLich!.Trim()); p.Ma("@ma_nv", maNv!.Trim()); p.Ma("@ma_buoi", MaMoi("BD"));
            p.Ma("@ket_qua", ketQua);
            p.Add("@bat_dau", SqlDbType.DateTime2).Value = batDau.Value;
            p.Add("@ket_thuc", SqlDbType.DateTime2).Value = ketThuc.Value;
        }, "Đã ghi kết quả và trừ một buổi.", maHv, maCn, ngay);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public Task<IActionResult> DanhGia(string? maLich, string? maHv, byte diem, string? nhanXet, string? maCn, DateOnly? ngay)
    {
        if (!ModelState.IsValid || !LaMa(maLich) || !LaMa(maHv) || diem is < 1 or > 5 || nhanXet?.Length > 500)
            return Loi("Nhập mã lịch, hội viên, điểm 1–5 và nhận xét tối đa 500 ký tự.", maHv, maCn, ngay);
        return Ghi("dbo.sp_danh_gia_pt", p =>
        {
            p.Ma("@id", MaMoi("DG")); p.Ma("@ma_lich", maLich!.Trim()); p.Ma("@ma_hv", maHv!.Trim());
            p.Add("@diem", SqlDbType.TinyInt).Value = diem;
            p.Add("@nhan_xet", SqlDbType.NVarChar, 500).Value = (object?)nhanXet ?? DBNull.Value;
        }, "Đã ghi đánh giá.", maHv, maCn, ngay);
    }

    private async Task<IActionResult> Ghi(string proc, Action<SqlParameterCollection> bind, string message,
        string? maHv = null, string? maCn = null, DateOnly? ngay = null)
    {
        try
        {
            await db.QueryAsync(proc, bind, isProc: true);
            TempData["Ok"] = message;
        }
        catch (SqlException ex) when (ex.Number is >= 51200 and <= 51224)
        {
            TempData["Err"] = ex.Message;
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            TempData["Err"] = "Khung giờ hoặc đánh giá vừa được người khác ghi. Hãy tải lại trang.";
        }
        return RedirectToAction(nameof(Index), new { maCn, ngay, maHv });
    }

    private Task<IActionResult> Loi(string message, string? maHv = null, string? maCn = null, DateOnly? ngay = null)
    {
        TempData["Err"] = message;
        return Task.FromResult<IActionResult>(RedirectToAction(nameof(Index), new { maCn, ngay, maHv }));
    }

    private static bool LaMa(string? ma) => ma?.Trim() is { Length: > 0 and <= 20 };
    private static string MaMoi(string prefix) => prefix + Guid.NewGuid().ToString("N")[..18];
}
