import 'package:fieldpulse/core/utils/json_parse.dart';

/// User returned from `GET /api/chat/directory/` for starting a new DM.
class ChatDirectoryUser {
  const ChatDirectoryUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.roles,
  });

  final int id;
  final String email;
  final String fullName;
  /// Legacy single label from the API (`manager` preferred if user has both groups).
  final String role;
  /// All app roles for this user (e.g. technician-to-technician chat uses `technician`).
  final List<String> roles;

  bool get isManager => roles.contains('manager');
  bool get isTechnician => roles.contains('technician');

  String get displayLabel => fullName.isNotEmpty ? fullName : email;

  String get roleLabel {
    if (roles.isEmpty) {
      switch (role) {
        case 'manager':
          return 'Manager';
        case 'technician':
          return 'Technician';
        default:
          return 'Team';
      }
    }
    final parts = <String>[];
    if (isManager) parts.add('Manager');
    if (isTechnician) parts.add('Technician');
    return parts.isEmpty ? 'Team' : parts.join(' · ');
  }

  factory ChatDirectoryUser.fromJson(Map<String, dynamic> j) {
    final rolesRaw = j['roles'];
    List<String> roles;
    if (rolesRaw is List<dynamic>) {
      roles = rolesRaw.map((e) => e.toString()).toList();
    } else {
      roles = [];
      final legacy = j['role']?.toString() ?? '';
      if (legacy.isNotEmpty) roles = [legacy];
    }
    final legacyRole = j['role']?.toString() ?? '';
    return ChatDirectoryUser(
      id: jsonInt(j['id']),
      email: j['email']?.toString() ?? '',
      fullName: j['full_name']?.toString() ?? '',
      role: legacyRole,
      roles: roles,
    );
  }
}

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

  /// Up to two letters for avatar chips (first + last name, or email local part).
  String get initials {
    final label = displayName.trim();
    if (label.isNotEmpty) {
      final parts =
          label.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
      if (parts.length >= 2) {
        return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      }
      if (parts.isNotEmpty) {
        final w = parts[0];
        if (w.length >= 2) return w.substring(0, 2).toUpperCase();
        return w[0].toUpperCase();
      }
    }
    final e = email.trim();
    if (e.isNotEmpty) {
      final local = e.split('@').first;
      if (local.length >= 2) return local.substring(0, 2).toUpperCase();
      return e[0].toUpperCase();
    }
    return '?';
  }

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

  /// Initials for avatar next to [otherParticipantName] (first other, or two letters from two others).
  String otherParticipantInitials(int myId) {
    final others = participants.where((p) => p.id != myId).toList();
    if (others.isEmpty) return '?';
    if (others.length == 1) return others.single.initials;
    final a = others[0].displayName.trim();
    final b = others[1].displayName.trim();
    final ca = a.isNotEmpty ? a[0] : (others[0].email.isNotEmpty ? others[0].email[0] : '?');
    final cb = b.isNotEmpty ? b[0] : (others[1].email.isNotEmpty ? others[1].email[0] : '?');
    return '$ca$cb'.toUpperCase();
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
