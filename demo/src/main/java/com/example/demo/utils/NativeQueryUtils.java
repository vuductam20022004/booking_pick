package com.example.demo.utils;

import java.math.BigDecimal;

/**
 * Tiện ích đọc một dòng kết quả {@code Object[]} của native query.
 *
 * <p>Code cũ gọi thẳng {@code row[i].toString()} và {@code (Long) row[i]},
 * sẽ NullPointerException / ClassCastException khi cột NULL hoặc khi JDBC
 * trả về kiểu số khác (SQL Server hay trả Integer cho cột INT thay vì Long).
 * Các hàm dưới đây xử lý an toàn hai trường hợp đó.
 */
public final class NativeQueryUtils {

    private NativeQueryUtils() {
    }

    /** Lấy giá trị dạng String, trả về null nếu cột NULL hoặc vượt chỉ số. */
    public static String asString(Object[] row, int index) {
        Object value = at(row, index);
        return value == null ? null : value.toString();
    }

    /** Lấy giá trị dạng String, trả về defaultValue nếu NULL. */
    public static String asString(Object[] row, int index, String defaultValue) {
        String value = asString(row, index);
        return value == null ? defaultValue : value;
    }

    /** Lấy giá trị dạng Long, trả về null nếu cột NULL hoặc không phải số. */
    public static Long asLong(Object[] row, int index) {
        Object value = at(row, index);
        if (value instanceof Number number) {
            return number.longValue();
        }
        if (value instanceof String text && !text.isBlank()) {
            try {
                return Long.parseLong(text.trim());
            } catch (NumberFormatException ignored) {
                return null;
            }
        }
        return null;
    }

    /** Lấy giá trị dạng Integer, trả về null nếu cột NULL hoặc không phải số. */
    public static Integer asInteger(Object[] row, int index) {
        Long value = asLong(row, index);
        return value == null ? null : value.intValue();
    }

    /** Lấy giá trị dạng Double, trả về null nếu cột NULL hoặc không phải số. */
    public static Double asDouble(Object[] row, int index) {
        Object value = at(row, index);
        if (value instanceof Number number) {
            return number.doubleValue();
        }
        if (value instanceof String text && !text.isBlank()) {
            try {
                return Double.parseDouble(text.trim());
            } catch (NumberFormatException ignored) {
                return null;
            }
        }
        return null;
    }

    /** Lấy giá trị dạng BigDecimal, trả về null nếu cột NULL hoặc không phải số. */
    public static BigDecimal asBigDecimal(Object[] row, int index) {
        Object value = at(row, index);
        if (value instanceof BigDecimal decimal) {
            return decimal;
        }
        if (value instanceof Number number) {
            return BigDecimal.valueOf(number.doubleValue());
        }
        return null;
    }

    private static Object at(Object[] row, int index) {
        if (row == null || index < 0 || index >= row.length) {
            return null;
        }
        return row[index];
    }
}
