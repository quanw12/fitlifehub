# Tổng hợp benchmark cả nhóm

Bản đã biên tập tay từ đầu ra của `tools/tong_hop_benchmark.py` (số kiểu Việt); chạy lại script sẽ ghi đè.

## Bộ đo QH01–QH04 (chạy bởi Thanh): VĐ1, VĐ3, VĐ4

| Mã | Tần suất | Truy vấn | TRƯỚC ms | SAU ms | TRƯỚC reads | SAU reads | Giảm reads |
|---|---|---|---:|---:|---:|---:|---:|
| QH01 | Cao, mỗi lượt quét thẻ vào cửa (VĐ1) | Kiểm quyền vào cửa của một hội viên | 2 | 0 | 133 | 2 | 98,5% |
| QH02 | Thấp, xem báo cáo lấp đầy theo tháng (VĐ3) | Đọc lượt check-in của một chi nhánh trong tháng (phần đọc bảng check_in của sp_lap_day) | 212 | 38 | 3.916 | 361 | 90,8% |
| QH03 | Thấp, báo cáo doanh thu chi nhánh theo tháng (VĐ3) | Doanh thu CN01 tháng 10 theo loại dịch vụ | 63 | 0 | 7.457 | 3 | 99,96% |
| QH04 | Trung bình, xét hạng thành viên (VĐ4) | Chi tiêu 12 tháng, điểm và hạng của 500 hội viên | 48 | 2 | 1.683 | 13 | 99,2% |

## Quân: Nhân sự, Tồn kho (VĐ5)

| Mã | Tần suất | Truy vấn | TRƯỚC ms | SAU ms | TRƯỚC reads | SAU reads | Giảm reads |
|---|---|---|---:|---:|---:|---:|---:|
| QM01 | Cao, 400-800 lần/ngày (QT-F09) | Xem tồn kho của một chi nhánh | 3 | 2 | 8 | 5 | 37,5% |
| QM02 | Cao, 40-80 lần/ngày (QT-F02) | Nhân sự đang làm tại một chi nhánh | 1 | 1 | 8 | 2 | 75,0% |
| QM03 | Cao, 12 báo cáo/ngày (QT-F14) | Thẻ kho một sản phẩm tại một chi nhánh trong tháng | 33 | 1 | 837 | 5 | 99,4% |
| QM04 | Trung bình, 12 báo cáo/ngày (QT-F14) | Top 10 sản phẩm bán chạy của chi nhánh trong tháng | 40 | 9 | 939 | 43 | 95,4% |
| QM05 | Thấp, 1-2 lần/tháng (QT-F14) | Doanh thu hàng hóa theo chi nhánh trong quý | 86 | 88 | 837 | 693 | 17,2% |
| QM06 | Thấp, 1-2 lần/tháng (QT-F07) | Một PT thuộc chi nhánh nào tại ngày T | 1 | 1 | 4 | 2 | 50,0% |
| QM07A | VĐ5, cách cũ, kết quả SAI | Hoa hồng tháng theo chi nhánh hiện tại của PT | 58 | 55 | 769 | 565 | 26,5% |
| QM07B | VĐ5, thấp, 1-2 lần/tháng, 4.500-12.000 buổi | Hoa hồng tháng theo chi nhánh công tác tại ngày dạy | 75 | 43 | 768 | 240 | 68,8% |
| QM07C | VĐ5, đối chứng | Hoa hồng tháng bằng CROSS APPLY từng buổi (đúng nhưng seek theo từng dòng) | 219 | 128 | 29.195 | 14.767 | 49,4% |
| QM08 | VĐ5, thấp, 1-2 lần/tháng (RB-Q14) | Đối soát buổi dạy lệch chi nhánh công tác trong tháng | 65 | 36 | 766 | 238 | 68,9% |

## Chưa có số đo

- Phong: HLV, Lịch hẹn (VĐ2)
