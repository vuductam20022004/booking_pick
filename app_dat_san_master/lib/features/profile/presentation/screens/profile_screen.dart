import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_dat_san_master/app/routes/app_routes.dart';
import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/core/constants/app_assets.dart';
import 'package:app_dat_san_master/features/assistant/presentation/widgets/assistant_panel.dart';
import 'package:app_dat_san_master/features/notification/presentation/screens/notification_screen.dart';
import 'package:app_dat_san_master/features/owner/presentation/screens/owner_auth_screen.dart';
import 'package:app_dat_san_master/features/profile/data/models/user.dart';
import 'package:app_dat_san_master/features/profile/presentation/providers/user_provider.dart';
import 'package:app_dat_san_master/features/social/presentation/social_screen.dart';
import 'package:app_dat_san_master/shared/widgets/app_state_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  User? currentUser;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    final userProvider = context.read<UserProvider>();
    await userProvider.fetchProfileUsers();
    if (!mounted) return;
    setState(() {
      currentUser = userProvider.profileUser;
      _isLoading = false;
    });
  }

  Future<void> _logout() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await context.read<UserProvider>().logout();
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
    messenger.showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.white, size: 18),
            SizedBox(width: 10),
            Text('Đăng xuất thành công'),
          ],
        ),
        backgroundColor: AppColors.primaryDark,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thông tin người dùng')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : currentUser == null
              ? AppErrorView(
                  message:
                      context.read<UserProvider>().errorMessage ??
                      'Không tải được thông tin tài khoản.',
                  onRetry: _loadProfile,
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                  child: ResponsiveCenter(
                    maxWidth: 740,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [AppColors.primaryDeep, AppColors.primary],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: AppColors.cardShadow,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    width: 2,
                                  ),
                                ),
                                child: const CircleAvatar(
                                  radius: 34,
                                  backgroundImage: AssetImage(
                                    AppAssets.avatarPlaceholder,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      currentUser!.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.mail_outline_rounded,
                                          color: Colors.white.withValues(alpha: 0.8),
                                          size: 15,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            currentUser!.email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.9,
                                              ),
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.phone_outlined,
                                          color: Colors.white.withValues(alpha: 0.8),
                                          size: 15,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            currentUser!.phone,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.9,
                                              ),
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        SurfaceCard(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            children: [
                              const ProfileMenuItem(
                                icon: Icons.person_outline_rounded,
                                text: 'Thông tin cá nhân',
                              ),
                              const Divider(indent: 56),
                              ProfileMenuItem(
                                icon: Icons.mail_outline_rounded,
                                text: 'Hộp thư',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SocialScreen(),
                                  ),
                                ),
                              ),
                              const Divider(indent: 56),
                              ProfileMenuItem(
                                icon: Icons.people_outline_rounded,
                                text: 'Danh sách bạn bè',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SocialScreen(),
                                  ),
                                ),
                              ),
                              const Divider(indent: 56),
                              const ProfileMenuItem(
                                icon: Icons.workspace_premium_outlined,
                                text: 'Thành viên sân',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SurfaceCard(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            children: [
                              ProfileMenuItem(
                                icon: Icons.notifications_none_rounded,
                                text: 'Quản lý thông báo',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const NotificationScreen(),
                                  ),
                                ),
                              ),
                              const Divider(indent: 56),
                              ProfileMenuItem(
                                icon: Icons.support_agent_rounded,
                                text: 'Liên hệ hỗ trợ',
                                onTap: () => AssistantPanel.open(context),
                              ),
                              const Divider(indent: 56),
                              ProfileMenuItem(
                                icon: Icons.admin_panel_settings_outlined,
                                text: 'Cổng Quản Trị Chủ Sân',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const OwnerAuthScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        OutlinedButton.icon(
                          onPressed: _logout,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            backgroundColor: AppColors.errorSoft.withValues(
                              alpha: 0.55,
                            ),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            minimumSize: const Size(0, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.logout_rounded, size: 19),
                          label: const Text(
                            'Đăng xuất',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}

class ProfileMenuItem extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  const ProfileMenuItem({
    super.key,
    required this.icon,
    required this.text,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primaryDark, size: 20),
      ),
      title: Text(
        text,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: AppColors.textMuted,
      ),
      onTap: onTap ?? () {},
    );
  }
}
