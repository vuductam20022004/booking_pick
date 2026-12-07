package com.example.demo.entity;

import com.fasterxml.jackson.annotation.JsonInclude;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Transient;

/**
 * Sân bóng (bảng san).
 *
 * <p>Đổi tên class từ {@code san} thành {@code San} cho đúng chuẩn Java.
 * Tên bảng và tên cột giữ nguyên nên không ảnh hưởng dữ liệu.
 */
@Entity
@Table(name = "san")
public class San {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "nameSan")
    private String nameSan;

    @Column(name = "diaChi")
    private String diaChi;

    @Column(name = "gioMoCua")
    private String gioMoCua;

    @Column(name = "chuThich")
    private String chuThich;

    @Column(name = "tienIch")
    private String tienIch;

    @Column(name = "rating")
    private String rating;

    @Column(name = "images")
    private String images;

    /** Vi do. NULL = chua biet toa do san nay. Xem migration 007/008. */
    @Column(name = "latitude")
    private Double latitude;

    /** Kinh do. NULL = chua biet toa do san nay. */
    @Column(name = "longitude")
    private Double longitude;

    /**
     * Diem trung binh THUC, tinh tu bang danhGia.
     *
     * <p>null khi san chua co danh gia nao - client phai hien "Chua co danh
     * gia" chu KHONG hien 0, vi 0 sao trong nhu san bi che.
     *
     * <p>Khac cot `rating`: cot do la chuoi fix cung trong DB, khong ai tinh
     * lai bao gio nen da lech voi danh gia that. Code moi dung field nay.
     */
    @Transient
    private Double diemTrungBinh;

    /** So luot danh gia. Luon co, bang 0 khi chua ai danh gia. */
    @Transient
    private Integer soLuotDanhGia;

    /**
     * Khoang cach (km) tu vi tri nguoi dung toi san nay.
     *
     * <p>KHONG phai cot trong DB: chi duoc tinh khi client goi
     * {@code GET /api/sans?lat=&lng=}. {@code @JsonInclude(NON_NULL)} de khi
     * khong truyen vi tri thi JSON tra ve GIONG HET nhu truoc, ban app dang
     * chay khong thay gi khac.
     */
    @Transient
    @JsonInclude(JsonInclude.Include.NON_NULL)
    private Double khoangCachKm;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getNameSan() {
        return nameSan;
    }

    public void setNameSan(String nameSan) {
        this.nameSan = nameSan;
    }

    public String getDiaChi() {
        return diaChi;
    }

    public void setDiaChi(String diaChi) {
        this.diaChi = diaChi;
    }

    public String getGioMoCua() {
        return gioMoCua;
    }

    public void setGioMoCua(String gioMoCua) {
        this.gioMoCua = gioMoCua;
    }

    /**
     * CHÚ Ý: getter cố tình giữ tên sai chính tả {@code getChiThich} như code cũ,
     * vì Jackson dùng nó để sinh key JSON "chiThich" mà app mobile đang đọc.
     * Chỉ đổi thành getChuThich khi đã sửa cả phía client.
     */
    public String getChiThich() {
        return chuThich;
    }

    public void setChuThich(String chuThich) {
        this.chuThich = chuThich;
    }

    public String getTienIch() {
        return tienIch;
    }

    public void setTienIch(String tienIch) {
        this.tienIch = tienIch;
    }

    public String getRating() {
        return rating;
    }

    public void setRating(String rating) {
        this.rating = rating;
    }

    public String getImages() {
        return images;
    }

    public void setImages(String images) {
        this.images = images;
    }

    public Double getLatitude() {
        return latitude;
    }

    public void setLatitude(Double latitude) {
        this.latitude = latitude;
    }

    public Double getLongitude() {
        return longitude;
    }

    public void setLongitude(Double longitude) {
        this.longitude = longitude;
    }

    public Double getDiemTrungBinh() {
        return diemTrungBinh;
    }

    public void setDiemTrungBinh(Double diemTrungBinh) {
        this.diemTrungBinh = diemTrungBinh;
    }

    public Integer getSoLuotDanhGia() {
        return soLuotDanhGia;
    }

    public void setSoLuotDanhGia(Integer soLuotDanhGia) {
        this.soLuotDanhGia = soLuotDanhGia;
    }

    public Double getKhoangCachKm() {
        return khoangCachKm;
    }

    public void setKhoangCachKm(Double khoangCachKm) {
        this.khoangCachKm = khoangCachKm;
    }
}
