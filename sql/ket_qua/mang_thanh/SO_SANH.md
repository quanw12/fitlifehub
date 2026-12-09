| Mã | Tần suất | Truy vấn | TRƯỚC ms | SAU ms | TRƯỚC reads | SAU reads | Giảm reads |
|---|---|---|---:|---:|---:|---:|---:|
| QH01 | Cao, mỗi lượt quét thẻ vào cửa (VĐ1) | Kiểm quyền vào cửa của một hội viên | 1 | 0 | 133 | 2 | 98.5% |
| QH02 | Thấp, xem báo cáo lấp đầy theo tháng (VĐ3) | Đọc lượt check-in của một chi nhánh trong tháng (phần đọc bảng check_in của sp_lap_day) | 206 | 31 | 3,916 | 361 | 90.8% |
| QH03 | Thấp, báo cáo doanh thu chi nhánh theo tháng (VĐ3) | Doanh thu CN01 tháng 10 theo loại dịch vụ | 62 | 0 | 7,457 | 3 | 100.0% |
| QH04 | Trung bình, xét hạng thành viên (VĐ4) | Chi tiêu 12 tháng, điểm và hạng của 500 hội viên | 68 | 1 | 1,683 | 13 | 99.2% |
