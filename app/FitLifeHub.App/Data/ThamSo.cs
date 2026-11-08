using System.Data;
using Microsoft.Data.SqlClient;

namespace FitLifeHub.App.Data;

/// <summary>Khai báo đúng kiểu tham số. Không dùng AddWithValue cho mã VARCHAR: tham số NVARCHAR gây
/// chuyển kiểu ngầm trên cột và có thể làm mất Index Seek.</summary>
public static class ThamSo
{
    public static void Ma(this SqlParameterCollection p, string ten, string? giaTri) =>
        p.Add(ten, SqlDbType.VarChar, 20).Value = (object?)giaTri ?? DBNull.Value;

    public static void Ngay(this SqlParameterCollection p, string ten, DateOnly giaTri) =>
        p.Add(ten, SqlDbType.Date).Value = giaTri.ToDateTime(TimeOnly.MinValue);

    /// <summary>Cho cột DATETIME2(0). SqlClient luôn gửi datetime2(7) kể cả khi đặt Scale = 0,
    /// nên câu SQL phải CAST(@tham_so AS DATETIME2(0)) để so sánh đúng kiểu cột.</summary>
    public static void ThoiDiem(this SqlParameterCollection p, string ten, DateOnly giaTri) =>
        p.Add(ten, SqlDbType.DateTime2).Value = giaTri.ToDateTime(TimeOnly.MinValue);

    public static void Chu(this SqlParameterCollection p, string ten, string? giaTri) =>
        p.Add(ten, SqlDbType.NVarChar, 255).Value = (object?)giaTri ?? DBNull.Value;
}
