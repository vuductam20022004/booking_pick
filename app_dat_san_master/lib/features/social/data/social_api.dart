import '../../../core/network/api_client.dart';

enum ContactState {
  none('NONE'),
  incoming('INCOMING'),
  outgoing('OUTGOING'),
  friend('FRIEND');

  const ContactState(this.value);
  final String value;

  static ContactState fromJson(String value) =>
      values.firstWhere((state) => state.value == value);
}

class SocialContact {
  const SocialContact({
    required this.id,
    required this.name,
    required this.state,
  });

  factory SocialContact.fromJson(Map<String, dynamic> json) {
    final name = (json['fullName'] as String?)?.trim() ?? '';
    return SocialContact(
      id: json['id'] as int,
      name: name.isEmpty ? 'Người chơi ${json['id']}' : name,
      state: ContactState.fromJson(json['state'] as String),
    );
  }

  final int id;
  final String name;
  final ContactState state;
}

class DirectMessage {
  const DirectMessage({
    required this.id,
    required this.mine,
    required this.body,
    required this.sentAt,
  });

  factory DirectMessage.fromJson(Map<String, dynamic> json) => DirectMessage(
    id: json['id'] as int,
    mine: json['mine'] as bool,
    body: json['body'] as String,
    sentAt: DateTime.parse(json['sentAt'] as String),
  );

  final int id;
  final bool mine;
  final String body;
  final DateTime sentAt;
}

class SocialApi {
  SocialApi({ApiClient? client}) : _api = client ?? ApiClient.instance;

  static const contactPageSize = 20;
  static const messagePageSize = 50;
  static const _base = '/api/social';
  static const _friends = '$_base/friends';

  final ApiClient _api;

  Future<List<SocialContact>> search(String name, int page) async => _contacts(
    await _api.get(
      '$_base/people',
      query: {'q': name, 'page': '$page'},
      logResponseBody: false,
    ),
  );

  Future<List<SocialContact>> contacts(ContactState state, int page) async =>
      _contacts(
        await _api.get(
          _friends,
          query: {'state': state.value, 'page': '$page'},
          logResponseBody: false,
        ),
      );

  Future<SocialContact> request(int peer) async =>
      _contact(await _api.put('$_friends/$peer/request'));

  Future<SocialContact> accept(int peer) async =>
      _contact(await _api.put('$_friends/$peer/accept'));

  Future<void> dismiss(int peer) async {
    await _api.delete('$_friends/$peer/request');
  }

  Future<List<DirectMessage>> messages(
    int peer, {
    int? after,
    int? before,
  }) async {
    final data =
        await _api.get(
              '$_friends/$peer/messages',
              query: {
                if (after != null) 'after': '$after',
                if (before != null) 'before': '$before',
              },
              logResponseBody: false,
            )
            as List<dynamic>;
    return data.map(_message).toList();
  }

  Future<DirectMessage> send(int peer, String clientId, String text) async =>
      _message(
        await _api.post(
          '$_friends/$peer/messages',
          body: {'clientId': clientId, 'body': text},
          logResponseBody: false,
        ),
      );

  List<SocialContact> _contacts(dynamic value) =>
      (value as List<dynamic>).map(_contact).toList();

  SocialContact _contact(dynamic value) =>
      SocialContact.fromJson(value as Map<String, dynamic>);

  DirectMessage _message(dynamic value) =>
      DirectMessage.fromJson(value as Map<String, dynamic>);
}
