import 'package:flutter/material.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/chat/data/models/chat_user.dart';
import 'package:app_dat_san_master/shared/widgets/conversation_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final List<ChatUser> allUsers = [
    ChatUser(
      name: 'Minh Anh',
      avatarUrl: '',
      lastMessageTime: '10:03',
    ),
    ChatUser(
      name: 'Nguyễn Văn An',
      avatarUrl: '',
      lastMessageTime: '09:15',
    ),
    ChatUser(
      name: 'Lê Hồng',
      avatarUrl: '',
      lastMessageTime: '08:40',
    ),
  ];

  late List<ChatUser> filteredUsers = allUsers;
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    searchController.removeListener(_onSearchChanged);
    searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final keyword = searchController.text.toLowerCase().trim();
    setState(() {
      filteredUsers = allUsers
          .where((user) => user.name.toLowerCase().contains(keyword))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tin nhắn')),
      body: ResponsiveCenter(
        maxWidth: 720,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: searchController,
              decoration: const InputDecoration(
                hintText: 'Tìm kiếm người trò chuyện...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: ListView.separated(
                itemCount: filteredUsers.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final user = filteredUsers[index];
                  return SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        ConversationAvatar(
                          name: user.name,
                          foreground: AppColors.primaryDark,
                          background: AppColors.primarySoft,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            user.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        Text(
                          user.lastMessageTime,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
