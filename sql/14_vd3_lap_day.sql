USE FitLifeHub;
GO
CREATE OR ALTER PROCEDURE dbo.sp_lap_day @ma_cn VARCHAR(20), @tu DATE, @den DATE
AS
BEGIN
    SET NOCOUNT ON;
    IF DATEDIFF(DAY,@tu,@den) NOT BETWEEN 1 AND 31 THROW 51006,N'Chọn khoảng từ 1 đến 31 ngày.',1;
    DECLARE @capacity INT = (SELECT suc_chua FROM dbo.chi_nhanh WHERE ma_cn=@ma_cn);
    IF @capacity IS NULL THROW 51007,N'Không tìm thấy chi nhánh.',1;

    DECLARE @start DATETIME2(0)=@tu, @end DATETIME2(0)=@den;
    DECLARE @now DATETIME2(0)=SYSDATETIME();
    WITH luot AS (
        SELECT vao=GREATEST(i.thoi_gian_vao,@start),
               ra=LEAST(@end,COALESCE(i.thoi_gian_ra,
                    CASE WHEN CONVERT(DATE,i.thoi_gian_vao)=CONVERT(DATE,@now) THEN @now
                         ELSE CONVERT(DATETIME2(0),DATEADD(DAY,1,CONVERT(DATE,i.thoi_gian_vao))) END))
        FROM dbo.check_in i JOIN dbo.cua_kiem_soat c ON c.ma_cua=i.ma_cua
        WHERE c.ma_cn=@ma_cn AND i.ket_qua='hop_le'
          AND i.thoi_gian_vao>=DATEADD(DAY,-1,@start) AND i.thoi_gian_vao<@end
    ), luot_gio AS (
        SELECT g.gio, giay=DATEDIFF(SECOND,GREATEST(l.vao,g.gio),LEAST(l.ra,DATEADD(HOUR,1,g.gio)))
        FROM luot l
        CROSS APPLY (
            SELECT n FROM seed.so WITH (FORCESEEK)
            WHERE n BETWEEN 1 AND LEAST(DATEDIFF(HOUR,l.vao,l.ra)+1,744)
        ) s
        CROSS APPLY (VALUES (DATEADD(HOUR,s.n-1,DATETRUNC(HOUR,l.vao)))) g(gio)
        WHERE l.vao<l.ra AND g.gio<l.ra
    ), tong AS (
        SELECT gio,so_luot=COUNT(*),giay=SUM(giay) FROM luot_gio GROUP BY gio
    )
    SELECT k.gio,so_luot=COALESCE(t.so_luot,0),
           ty_le_phan_tram=CONVERT(DECIMAL(9,2),COALESCE(t.giay,0)*100.0/(3600.0*@capacity))
    FROM seed.so s CROSS APPLY (VALUES(DATEADD(HOUR,s.n-1,@start))) k(gio)
    LEFT JOIN tong t ON t.gio=k.gio
    WHERE s.n<=DATEDIFF(HOUR,@start,@end)
    ORDER BY k.gio
    OPTION (RECOMPILE, MAX_GRANT_PERCENT=3);
END;
GO
