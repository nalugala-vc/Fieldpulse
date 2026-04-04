import 'package:fieldpulse/core/utils/json_parse.dart';

class ChatParticipant {
  const ChatParticipant({
    required this.id,
    required this.email,
    required this.fullName,
  });

  final int id;
  final String email;
  final String fullName;

  String get displayName => fullName.isNotEmpty ? fullName : email;

  factory ChatParticipant.fromJson(Map<String, dynamic> j) => ChatParticipant(
        id: jsonInt(j['id']),
        email: j['email']?.toString() ?? '',
        fullName: j['full_name']?.toString() ?? '',
      );
}

class LastMessage {
  const LastMessage({
    required this.id,
    required this.content,
    required this.senderId,
    required this.createdAt,
  });

  final int id;
  final String content;
  final int senderId;
  final DateTime createdAt;

  factory LastMessage.fromJson(Map<String, dynamic> j) => LastMessage(
        id: jsonInt(j['id']),
        content: j['content']?.toString() ?? '',
        senderId: jsonInt(j['sender_id']),
        createdAt: jsonDateTime(j['created_at']?.toString()),
      );
}

class Conversation {
  const Conversation({
    required this.id,
    required this.participants,
    required this.unreadCount,
    required this.createdAt,
    required this.updatedAt,
    this.lastMessage,
  });

  final int id;
  final List<ChatParticipant> participants;
  final int unreadCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final LastMessage? lastMessage;

  /// Returns the display name excluding [myId].
  String otherParticipantName(int myId) {
    final others = participants.where((p) => p.id != myId).toList();
    if (others.isEmpty) return 'Unknown';
    return others.map((p) => p.displayName).join(', ');
  }

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
        id: jsonInt(j['id']),
        participants: (j['participants'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ChatParticipant.fromJson)
            .toList(),
        unreadCount: j['unread_count'] is int ? j['unread_count'] as int : 0,
        createdAt: jsonDateTime(j['created_at']?.toString()),
        updatedAt: jsonDateTime(j['updated_at']?.toString()),
        lastMessage: j['last_message'] is Map<String, dynamic>
            ? LastMessage.fromJson(
                j['last_message'] as Map<String, dynamic>)
            : null,
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.createdAt,
    required this.isMine,
  });

  final int id;
  final int conversationId;
  final int senderId;
  final String senderName;
  final String content;
  final DateTime createdAt;
  final bool isMine;

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: jsonInt(j['id']),
        conversationId: jsonInt(j['conversation']),
        senderId: jsonInt(j['sender_id']),
        senderName: j['sender_name']?.toString() ?? '',
        content: j['content']?.toString() ?? '',
        createdAt: jsonDateTime(j['created_at']?.toString()),
        isMine: j['is_mine'] == true,
      );

  /// Construct from a WebSocket broadcast payload.
  factory ChatMessage.fromWsPayload(Map<String, dynamic> j) =>
      ChatMessage.fromJson(j);

  ChatMessage copyWith({bool? isMine}) => ChatMessage(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        senderName: senderName,
        content: content,
        createdAt: createdAt,
        isMine: isMine ?? this.isMine,
      );
}
