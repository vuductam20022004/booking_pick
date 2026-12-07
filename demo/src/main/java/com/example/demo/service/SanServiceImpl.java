package com.example.demo.service;

import com.example.demo.entity.San;
import com.example.demo.repository.ReviewRepository;
import com.example.demo.repository.SanRepository;
import com.example.demo.service.iservice.ISanService;
import com.example.demo.utils.NativeQueryUtils;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

@Service
public class SanServiceImpl implements ISanService {

    /**
     * Bán kính dùng khi client không giới hạn: lớn hơn nửa chu vi Trái Đất
     * (~20.015 km) nên không điểm nào bị loại.
     */
    private static final double KHONG_GIOI_HAN_KM = 100_000d;

    private final SanRepository sanRepository;
    private final ReviewRepository reviewRepository;

    public SanServiceImpl(SanRepository sanRepository, ReviewRepository reviewRepository) {
        this.sanRepository = sanRepository;
        this.reviewRepository = reviewRepository;
    }

    @Override
    public List<San> getAllSans() {
        return mapRows(sanRepository.findAllSan());
    }

    @Override
    public List<San> getAllSans(Double lat, Double lng, Double banKinhKm) {
        // Không biết vị trí người dùng -> giữ nguyên hành vi cũ.
        if (lat == null || lng == null) {
            return getAllSans();
        }

        boolean coBanKinh = banKinhKm != null;
        List<San> danhSach = mapRows(sanRepository.findSanGanToaDo(
                lat, lng, coBanKinh ? banKinhKm : KHONG_GIOI_HAN_KM));

        // Sân chưa có toạ độ (khoảng cách NULL):
        //  - không giới hạn bán kính -> vẫn trả về, nằm cuối danh sách, để người
        //    dùng không “mất” sân chỉ vì chủ sân chưa khai toạ độ;
        //  - có bán kính -> loại, vì không thể khẳng định chúng nằm trong bán kính.
        if (coBanKinh) {
            danhSach.removeIf(san -> san.getKhoangCachKm() == null);
        }
        return danhSach;
    }

    /**
     * Map kết quả native query sang entity.
     *
     * <p>Thứ tự cột do {@code SanRepository} quyết định và được liệt kê tường minh ở
     * cả hai query, nên hai bên dùng chung được hàm này. Query không có khoảng
     * cách vẫn trả cột thứ 11 là NULL để giữ đúng một định dạng dòng.
     */
    private List<San> mapRows(List<Object[]> rows) {
        // Mot query cho ca danh sach, khong hoi theo tung san (N+1).
        Map<Long, DiemDanhGia> diemTheoSan = napDiemDanhGia();

        List<San> result = new ArrayList<>(rows.size());
        for (Object[] row : rows) {
            San san = new San();
            san.setId(NativeQueryUtils.asLong(row, 0));
            san.setNameSan(NativeQueryUtils.asString(row, 1));
            san.setDiaChi(NativeQueryUtils.asString(row, 2));
            san.setGioMoCua(NativeQueryUtils.asString(row, 3));
            san.setChuThich(NativeQueryUtils.asString(row, 4));
            san.setTienIch(NativeQueryUtils.asString(row, 5));
            san.setRating(NativeQueryUtils.asString(row, 6));
            san.setImages(NativeQueryUtils.asString(row, 7));
            san.setLatitude(NativeQueryUtils.asDouble(row, 8));
            san.setLongitude(NativeQueryUtils.asDouble(row, 9));
            san.setKhoangCachKm(NativeQueryUtils.asDouble(row, 10));

            // Chua co danh gia: diem = null, so luot = 0. KHONG dat diem = 0,
            // vi 0 sao va "chua ai danh gia" la hai chuyen khac nhau.
            DiemDanhGia diem = diemTheoSan.get(san.getId());
            san.setDiemTrungBinh(diem == null ? null : diem.diem());
            san.setSoLuotDanhGia(diem == null ? 0 : diem.soLuot());

            result.add(san);
        }
        return result;
    }

    /** Diem trung binh + so luot, gom theo sanId. */
    private Map<Long, DiemDanhGia> napDiemDanhGia() {
        Map<Long, DiemDanhGia> ketQua = new HashMap<>();
        for (Object[] row : reviewRepository.thongKeDanhGiaTheoSan()) {
            Long sanId = NativeQueryUtils.asLong(row, 0);
            Double diem = NativeQueryUtils.asDouble(row, 1);
            Integer soLuot = NativeQueryUtils.asInteger(row, 2);
            if (sanId == null || diem == null || soLuot == null || soLuot == 0) {
                continue;
            }
            // Lam tron 1 chu so: hien "4.7" chu khong "4.666666666666667".
            double lamTron = Math.round(diem * 10d) / 10d;
            ketQua.put(sanId, new DiemDanhGia(lamTron, soLuot));
        }
        return ketQua;
    }

    private record DiemDanhGia(double diem, int soLuot) {
    }
}
