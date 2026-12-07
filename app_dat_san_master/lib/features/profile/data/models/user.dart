/// Người dùng, map từ `GET /api/users/profile`.
class User {
  final int id;
  final String fullName;
  final String phone;
  final String email;
  final String diaChi;

  User({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.diaChi,
  });

  /// CHÚ Ý: key của họ tên là **name** (không phải `fullName`), vì entity
  /// `User` phía backend có getter `getName()` trả về field `fullName`.
  ///
  /// Backend KHÔNG còn trả `matKhau` nữa (đã đánh dấu WRITE_ONLY), nên model
  /// này cũng không có field mật khẩu — đúng như trước.
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: (json['id'] as num?)?.toInt() ?? 0,
      fullName: json['name']?.toString() ?? json['fullName']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      diaChi: json['diaChi']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': fullName,
        'phone': phone,
        'email': email,
        'diaChi': diaChi,
      };

  @override
  String toString() => 'User($id, $fullName)';
}
