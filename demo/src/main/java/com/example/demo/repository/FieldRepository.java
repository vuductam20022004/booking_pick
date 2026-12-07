package com.example.demo.repository;

import com.example.demo.entity.FieldPrice;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Repository;

import java.util.List;

/**
 * Trước refactor repository này khai báo sai entity ({@code JpaRepository<User, Long>}),
 * chạy được chỉ vì query là native. Nay trỏ đúng {@link FieldPrice}
 * (khoá chính của entity đó là cột nameField kiểu String).
 */
@Repository
public interface FieldRepository extends JpaRepository<FieldPrice, String> {

    /** Bảng giá theo khung giờ của một sân. */
    @Query(value = "SELECT f.FieldName, ts.TimeRange, ts.Price "
            + "FROM timeSlot ts "
            + "JOIN sanField cf ON ts.sanFieldId = cf.sanFieldId "
            + "JOIN field f ON cf.fieldId = f.fieldId "
            + "JOIN san c ON cf.sanID = c.Id "
            + "WHERE c.id = :fieldId",
            nativeQuery = true)
    @NonNull
    List<Object[]> getPriceSanById(@Param("fieldId") Long fieldId);
}
