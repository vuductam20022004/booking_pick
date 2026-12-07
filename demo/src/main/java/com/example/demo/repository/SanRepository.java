package com.example.demo.repository;

import com.example.demo.entity.San;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

/**
 * Trước refactor repository này khai báo sai entity ({@code JpaRepository<User, Long>}),
 * chạy được chỉ vì mọi query đều là native. Nay đã trỏ đúng {@link San}.
 */
@Repository
public interface SanRepository extends JpaRepository<San, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from San s where s.id = :id")
    Optional<San> findByIdForBooking(@Param("id") Long id);


    /**
     * Danh sách sân hiển thị cho app.
     *
     * <p>Lọc bỏ bản ghi KHÔNG CÓ TÊN: bảng san đang có những dòng rác chỉ có
     * id và status (mọi cột khác NULL), không rõ từ đâu ghi vào — app không
     * hiển thị hay đặt được những dòng đó, mà trả về còn làm vỡ màn hình nếu
     * phía client cast thẳng sang String.
     *
     * <p>ĐÃ SỬA: liệt kê cột tường minh thay cho {@code SELECT *}. Service map
     * kết quả theo CHỈ SỐ cột, nên {@code SELECT *} nghiĩa là thêm một cột vào
     * giữa bảng là lệch toàn bộ mapping mà không báo lỗi gì.
     */
    @Query(value = "SELECT id, nameSan, diaChi, gioMoCua, chuThich, tienIch, rating, images, "
            + "latitude, longitude, CAST(NULL AS FLOAT) AS khoangCach "
            + "FROM san WHERE nameSan IS NOT NULL "
            + "ORDER BY id",
            nativeQuery = true)
    @NonNull
    List<Object[]> findAllSan();

    /**
     * Danh sách sân kèm khoảng cách tới một toạ độ, sắp xếp gần trước.
     *
     * <p>Công thức cầu (spherical law of cosines), bán kính Trái Đất 6371 km.
     * Đủ chính xác ở phạm vi một thành phố.
     *
     * <p>ACOS bắt buộc phải kẹp về [-1, 1]: khi điểm cần tính trùng đúng toạ độ
     * sân, sai số dấu phẩy động có thể cho ra 1.0000000000000002 và ACOS sẽ
     * ném lỗi miền giá trị, làm hỏng cả request.
     *
     * <p>Sân chưa có toạ độ vẫn được trả về với khoảng cách NULL và nằm cuối
     * danh sách, chứ không biến mất — việc có lọc chúng hay không do tầng service
     * quyết định theo có truyền bán kính hay không.
     */
    @Query(value = "SELECT k.id, k.nameSan, k.diaChi, k.gioMoCua, k.chuThich, k.tienIch, "
            + "k.rating, k.images, k.latitude, k.longitude, "
            + "CASE WHEN k.rawKhoangCach IS NULL THEN NULL ELSE ROUND(k.rawKhoangCach, 2) END AS khoangCach "
            + "FROM ( "
            + "  SELECT t.id, t.nameSan, t.diaChi, t.gioMoCua, t.chuThich, t.tienIch, "
            + "         t.rating, t.images, t.latitude, t.longitude, "
            + "         CASE WHEN t.cosGoc IS NULL THEN NULL "
            + "              ELSE 6371.0 * ACOS( "
            + "                   CASE WHEN t.cosGoc > 1 THEN 1 "
            + "                        WHEN t.cosGoc < -1 THEN -1 "
            + "                        ELSE t.cosGoc END) "
            + "         END AS rawKhoangCach "
            + "  FROM ( "
            + "    SELECT s.id, s.nameSan, s.diaChi, s.gioMoCua, s.chuThich, s.tienIch, "
            + "           s.rating, s.images, s.latitude, s.longitude, "
            + "           CASE WHEN s.latitude IS NULL OR s.longitude IS NULL THEN NULL "
            + "                ELSE COS(RADIANS(:lat)) * COS(RADIANS(CAST(s.latitude AS FLOAT))) "
            + "                     * COS(RADIANS(CAST(s.longitude AS FLOAT)) - RADIANS(:lng)) "
            + "                   + SIN(RADIANS(:lat)) * SIN(RADIANS(CAST(s.latitude AS FLOAT))) "
            + "           END AS cosGoc "
            + "    FROM san s WHERE s.nameSan IS NOT NULL "
            + "  ) AS t "
            + ") AS k "
            + "WHERE k.rawKhoangCach IS NULL OR k.rawKhoangCach <= :banKinhKm "
            + "ORDER BY CASE WHEN k.rawKhoangCach IS NULL THEN 1 ELSE 0 END, k.rawKhoangCach, k.id",
            nativeQuery = true)
    @NonNull
    List<Object[]> findSanGanToaDo(@Param("lat") double lat,
                                   @Param("lng") double lng,
                                   @Param("banKinhKm") double banKinhKm);
}
