import 'package:flutter/material.dart';

import '../../social/presentation/social_screen.dart';
import '../data/community_api.dart';
import '../data/group_api.dart';
import 'community_screen.dart';
import 'group_directory.dart';

class CommunityHubScreen extends StatelessWidget {
  const CommunityHubScreen({
    super.key,
    this.showGames = false,
    this.scope = GroupScope.discover,
    this.groupApi,
    this.gameApi,
  });

  final bool showGames;
  final GroupScope scope;
  final GroupApi? groupApi;
  final CommunityApi? gameApi;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    initialIndex: showGames ? 1 : 0,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Cộng đồng'),
        actions: [
          IconButton(
            tooltip: 'Bạn bè và tin nhắn',
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const SocialScreen()),
            ),
          ),
        ],
        bottom: const TabBar(
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          tabs: [
            Tab(text: 'Nhóm'),
            Tab(text: 'Xé vé'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          GroupDirectory(api: groupApi ?? GroupApi(), initialScope: scope),
          CommunityScreen(api: gameApi, embedded: true),
        ],
      ),
    ),
  );
}
