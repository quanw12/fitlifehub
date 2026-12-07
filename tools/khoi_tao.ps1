param(
    [string] $Server = 'localhost\SQLEXPRESS',
    [ValidatePattern('^[A-Za-z][A-Za-z0-9_]{0,63}$')]
    [string] $Database = 'FitLifeHub',
    [switch] $Nho,
    [switch] $ChiKiemTra
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$scripts = @(
    '00_tao_csdl_tong.sql', '01_du_lieu_nen_nhan_su_kho.sql', '02_du_lieu_lien_mang.sql',
    '03_sinh_nhat_ky_ton_kho.sql', '04_doi_tuong_nhan_su_kho.sql',
    '10_m1_hoi_vien.sql', '11_vd1_phan_vung.sql', '13_du_lieu_check_in.sql', '14_vd3_lap_day.sql',
    '20_m3_hoa_don.sql', '21_vd3_phan_vung_hoa_don.sql', '22_du_lieu_m3.sql', '24_gia_goi_chi_nhanh.sql',
    '30_m2_lich_pt.sql', '31_rang_buoc_erd.sql', '32_du_lieu_danh_gia.sql', '06_VD5_ap_giai_phap.sql'
)
if ($ChiKiemTra) {
    $scripts = @('12_kiem_thu_m1.sql','23_kiem_thu_m3.sql','07_kiem_thu_nghiep_vu.sql','99_kiem_tra_toan_ven.sql')
}

$target = [IO.Path]::Combine([IO.Path]::GetTempPath(), "fitlife-$([Guid]::NewGuid().ToString('N')).sql")
try {
    foreach ($name in $scripts) {
        Write-Host "Đang chạy $name trên $Database"
        $inputFile = Join-Path (Join-Path $repo 'sql') $name
        $content = [IO.File]::ReadAllText($inputFile) -creplace '\bFitLifeHub\b', $Database
        if ($Nho -and $name -eq '02_du_lieu_lien_mang.sql') {
            $content = $content.Replace('s.n <= 50000', 's.n <= 240').Replace('s.n <= 8400', 's.n <= 360')
            $content = $content.Replace('r.r1 % 100 < 32', 'r.r1 % 100 < 1')
        }
        [IO.File]::WriteAllText($target, $content)
        & sqlcmd -S $Server -E -C -b -I -f 65001 -i $target
        if ($LASTEXITCODE -ne 0) { throw "Lỗi SQL ở $name" }
    }
}
finally {
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target }
}
