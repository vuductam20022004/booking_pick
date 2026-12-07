import '../../../core/network/api_client.dart';

enum GroupVisibility {
  publicGroup('PUBLIC', 'Công khai'),
  privateGroup('PRIVATE', 'Riêng tư');

  const GroupVisibility(this.value, this.label);
  final String value;
  final String label;
}

enum GroupScope {
  discover('DISCOVER', 'Khám phá'),
  mine('MINE', 'Nhóm của tôi'),
  invites('INVITES', 'Lời mời');

  const GroupScope(this.value, this.label);
  final String value;
  final String label;
}

class CommunityGroup {
  const CommunityGroup({
    required this.id,
    required this.name,
    required this.description,
    required this.region,
    required this.visibility,
    required this.memberCount,
    required this.owner,
    required this.joined,
    required this.invited,
    required this.canJoin,
  });

  factory CommunityGroup.fromJson(Map<String, dynamic> json) => CommunityGroup(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String,
    region: json['region'] as String,
    visibility: GroupVisibility.values.firstWhere(
      (type) => type.value == json['visibility'],
    ),
    memberCount: json['memberCount'] as int,
    owner: json['owner'] as bool,
    joined: json['joined'] as bool,
    invited: json['invited'] as bool,
    canJoin: json['canJoin'] as bool,
  );

  final int id;
  final String name, description, region;
  final GroupVisibility visibility;
  final int memberCount;
  final bool owner, joined, invited, canJoin;
}

class GroupMember {
  const GroupMember(this.id, this.name, this.owner, this.invited);

  factory GroupMember.fromJson(Map<String, dynamic> json) => GroupMember(
    json['id'] as int,
    json['name'] as String? ?? 'Người chơi',
    json['owner'] as bool,
    json['invited'] as bool,
  );

  final int id;
  final String name;
  final bool owner, invited;
}

class GroupMessage {
  const GroupMessage({
    required this.id,
    required this.revision,
    required this.senderName,
    required this.mine,
    required this.body,
    required this.sentAt,
    required this.hidden,
  });

  factory GroupMessage.fromJson(Map<String, dynamic> json) => GroupMessage(
    id: json['id'] as int,
    revision: json['revision'] as int,
    senderName: json['senderName'] as String? ?? 'Người chơi',
    mine: json['mine'] as bool,
    body: json['body'] as String?,
    sentAt: DateTime.parse(json['sentAt'] as String),
    hidden: json['hidden'] as bool,
  );

  final int id, revision;
  final String senderName;
  final bool mine, hidden;
  final String? body;
  final DateTime sentAt;
}

class GroupMessagePage {
  const GroupMessagePage(this.messages, this.cursor, this.hasMore);

  factory GroupMessagePage.fromJson(Map<String, dynamic> json) =>
      GroupMessagePage(
        (json['messages'] as List<dynamic>)
            .map(
              (entry) => GroupMessage.fromJson(entry as Map<String, dynamic>),
            )
            .toList(),
        json['cursor'] as int,
        json['hasMore'] as bool,
      );

  final List<GroupMessage> messages;
  final int cursor;
  final bool hasMore;
}

class GroupApi {
  GroupApi({ApiClient? client}) : _client = client ?? ApiClient.instance;

  static const pageSize = 20;
  static const _base = '/api/community/groups';
  final ApiClient _client;

  Future<List<CommunityGroup>> groups(
    GroupScope scope, {
    String query = '',
    int page = 0,
  }) async {
    final rows =
        await _client.get(
              _base,
              query: {
                'scope': scope.value,
                'page': '$page',
                if (query.isNotEmpty) 'q': query,
              },
              logResponseBody: false,
            )
            as List<dynamic>;
    return rows.map(_group).toList();
  }

  Future<CommunityGroup> create({
    required String clientId,
    required String name,
    required String description,
    required String region,
    required GroupVisibility visibility,
  }) async => _group(
    await _client.post(
      _base,
      body: {
        'clientId': clientId,
        'name': name,
        'description': description,
        'region': region,
        'visibility': visibility.value,
      },
      logResponseBody: false,
    ),
  );

  Future<CommunityGroup> detail(int id) async =>
      _group(await _client.get('$_base/$id', logResponseBody: false));

  Future<CommunityGroup> join(int id) async =>
      _group(await _client.put('$_base/$id/membership'));

  Future<void> leave(int id) async {
    await _client.delete('$_base/$id/membership');
  }

  Future<CommunityGroup> accept(int id) async =>
      _group(await _client.put('$_base/$id/invitation'));

  Future<void> decline(int id) async {
    await _client.delete('$_base/$id/invitation');
  }

  Future<List<GroupMember>> members(int id, {int page = 0}) async {
    final rows =
        await _client.get(
              '$_base/$id/members',
              query: {'page': '$page'},
              logResponseBody: false,
            )
            as List<dynamic>;
    return rows
        .map((entry) => GroupMember.fromJson(entry as Map<String, dynamic>))
        .toList();
  }

  Future<void> invite(int id, int person) async {
    await _client.put('$_base/$id/members/$person/invitation');
  }

  Future<void> revoke(int id, int person) async {
    await _client.delete('$_base/$id/members/$person/invitation');
  }

  Future<void> remove(int id, int person) async {
    await _client.delete('$_base/$id/members/$person');
  }

  Future<CommunityGroup> transfer(int id, int person) async =>
      _group(await _client.put('$_base/$id/owner/$person'));

  Future<GroupMessagePage> messages(int id, {int? before, int? after}) async =>
      GroupMessagePage.fromJson(
        await _client.get(
              '$_base/$id/messages',
              query: {
                if (before != null) 'before': '$before',
                if (after != null) 'after': '$after',
              },
              logResponseBody: false,
            )
            as Map<String, dynamic>,
      );

  Future<GroupMessage> send(int id, String clientId, String body) async =>
      GroupMessage.fromJson(
        await _client.post(
              '$_base/$id/messages',
              body: {'clientId': clientId, 'body': body},
              logResponseBody: false,
            )
            as Map<String, dynamic>,
      );

  Future<void> hide(int id, int message) async {
    await _client.put('$_base/$id/messages/$message/hidden');
  }

  CommunityGroup _group(dynamic data) =>
      CommunityGroup.fromJson(data as Map<String, dynamic>);
}
