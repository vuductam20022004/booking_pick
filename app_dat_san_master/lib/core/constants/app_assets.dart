/// Đường dẫn asset khai báo một chỗ, tránh gõ tay chuỗi trong widget.
class AppAssets {
  const AppAssets._();

  static const String _images = 'assets/images';
  static const String _icons = 'assets/icons';

  // Ảnh
  static const String logo = '$_images/logo.png';
  static const String logoSplash = '$_images/logo3.png';
  static const String background = '$_images/background.jpg';
  static const String pickleballHero = '$_images/pickleball_hero.jpg';
  static const String avatarPlaceholder = '$_images/avatar.jpg';
  static const String court1 = '$_images/court1.jpg';
  static const String court2 = '$_images/court2.jpg';
  static const String court3 = '$_images/court3.jpg';
  static const String flagVietnam = '$_images/flag_vn.png';
  static const String flagUnitedKingdom = '$_images/flag_gb.png';

  // Icon SVG
  static const String iconMap = '$_icons/map.svg';
  static const String iconCourt = '$_icons/court.svg';
  static const String iconTicket = '$_icons/ticket.svg';
  static const String iconTournament = '$_icons/tournament.svg';

  /// Icon notification phía Android (res/drawable/logo3.png).
  static const String androidNotificationIcon = '@drawable/logo3';

  /// File âm thanh notification (res/raw/sound_notification).
  static const String notificationSound = 'sound_notification';
}
