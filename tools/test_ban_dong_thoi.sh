#!/usr/bin/env bash
# Kịch bản K8: hai quầy cùng bán món cuối (RB-Q06). Mỗi vòng đặt tồn = 1 rồi chạy hai phiên song song.
# Đạt khi mỗi vòng có đúng 1 phiên thành công, tồn về 0, đúng 1 dòng nhật ký xuất.
S='localhost\SQLEXPRESS'
q() { sqlcmd -S "$S" -E -C -d FitLifeHub -I -W -h-1 -Q "SET NOCOUNT ON; $1"; }
CN=$(q "SELECT TOP 1 ma_cn FROM dbo.hoa_don WHERE ma_hd='HD0000001'" | tr -d '\r ')
HD2=$(q "SELECT TOP 1 ma_hd FROM dbo.hoa_don WHERE ma_cn='$CN' AND ma_hd<>'HD0000001' ORDER BY ma_hd" | tr -d '\r ')
q "INSERT dbo.san_pham(ma_sp,ten_sp,loai_sp,gia_ban) VALUES('SPRACE',N'SP race','phu_kien',100000); INSERT dbo.ton_kho(ma_sp,ma_cn,so_luong) VALUES('SPRACE','$CN',0);"
dat=0; vong=10
for i in $(seq 1 $vong); do
  q "DELETE dbo.nhat_ky_ton_kho WHERE ma_sp='SPRACE'; UPDATE dbo.ton_kho SET so_luong=1 WHERE ma_sp='SPRACE';"
  sqlcmd -S "$S" -E -C -d FitLifeHub -I -b -Q "EXEC dbo.sp_xuat_ban_ton 'HD0000001','SPRACE',1,100000" >/dev/null 2>&1 & a=$!
  sqlcmd -S "$S" -E -C -d FitLifeHub -I -b -Q "EXEC dbo.sp_xuat_ban_ton '$HD2','SPRACE',1,100000" >/dev/null 2>&1 & b=$!
  wait $a; ra=$?; wait $b; rb=$?
  kq=$(q "SELECT CONCAT((SELECT so_luong FROM dbo.ton_kho WHERE ma_sp='SPRACE'),'/',(SELECT COUNT(*) FROM dbo.nhat_ky_ton_kho WHERE ma_sp='SPRACE'))" | tr -d '\r ')
  thanh_cong=$(( (ra==0) + (rb==0) ))
  echo "vong $i: phien_thanh_cong=$thanh_cong ton/so_dong_nhat_ky=$kq"
  [ "$thanh_cong" = 1 ] && [ "$kq" = "0/1" ] && dat=$((dat+1))
done
q "DELETE dbo.nhat_ky_ton_kho WHERE ma_sp='SPRACE'; DELETE dbo.ton_kho WHERE ma_sp='SPRACE'; DELETE dbo.san_pham WHERE ma_sp='SPRACE';"
echo "DAT $dat/$vong vong"
[ "$dat" = "$vong" ]
