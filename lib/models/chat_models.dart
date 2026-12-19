import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_user.dart';

/// Public chat directory profile stored in `chat_profiles/{uid}` so any
/// signed-in user (admin, employee, or customer) can discover and message
/// any other user.
class ChatUserProfile {
  final String uid;
  final String email;
  final String displayName;
  final String role;
  final bool isOnline;
  final DateTime? lastSeen;

  const ChatUserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    this.isOnline = false,
    this.lastSeen,
  });

  String get effectiveName {
    final trimmed = displayName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final atIndex = email.indexOf('@');
    if (atIndex > 0) return email.substring(0, atIndex);
    return email.isNotEmpty ? email : 'User';
  }

  String get initials {
    final parts = effectiveName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get roleLabel {
    switch (AppUser.normalizeRole(role)) {
      case 'admin':
        return 'Manager';
      case 'employee':
        return 'Staff';
      case 'customer':
        return 'Customer';
      default:
        return 'Member';
    }
  }

  factory ChatUserProfile.fromAppUser(
    AppUser user, {
    bool isOnline = true,
    DateTime? lastSeen,
  }) {
    final name = (user.displayName ?? '').trim();
    final fallback = user.email.contains('@')
        ? user.email.split('@').first
        : user.email;
    return ChatUserProfile(
      uid: user.uid,
      email: user.email,
      displayName: name.isNotEmpty ? name : fallback,
      role: AppUser.normalizeRole(user.role),
      isOnline: isOnline,
      lastSeen: lastSeen,
    );
  }

  factory ChatUserProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ChatUserProfile.fromMap(doc.id, data);
  }

  factory ChatUserProfile.fromMap(String id, Map<String, dynamic> data) {
    return ChatUserProfile(
      uid: (data['uid'] as String?)?.trim().isNotEmpty == true
          ? (data['uid'] as String).trim()
          : id,
      email: (data['email'] as String?) ?? '',
      displayName: (data['displayName'] as String?) ?? '',
      role: AppUser.normalizeRole(data['role']),
      isOnline: data['isOnline'] == true,
      lastSeen: (data['lastSeen'] as Timestamp?)?.toDate(),
    );
  }
}

/// A 1-on-1 Messenger-style conversation stored in `conversations/{id}`.
class ChatConversation {
  final String id;
  final List<String> participants;
  final Map<String, String> participantNames;
  final Map<String, String> participantEmails;
  final Map<String, String> participantRoles;
  final String lastMessage;
  final String lastMessageSenderId;
  final DateTime? lastMessageAt;
  final Map<String, int> unreadCounts;
  final Map<String, bool> typing;

  const ChatConversation({
    required this.id,
    required this.participants,
    required this.participantNames,
    required this.participantEmails,
    required this.participantRoles,
    required this.lastMessage,
    required this.lastMessageSenderId,
    this.lastMessageAt,
    this.unreadCounts = const {},
    this.typing = const {},
  });

  String otherParticipantId(String myUid) {
    for (final uid in participants) {
      if (uid != myUid) return uid;
    }
    return myUid;
  }

  String otherName(String myUid) {
    final otherUid = otherParticipantId(myUid);
    final name = participantNames[otherUid]?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final email = participantEmails[otherUid]?.trim() ?? '';
    if (email.contains('@')) return email.split('@').first;
    return email.isNotEmpty ? email : 'User';
  }

  String otherEmail(String myUid) {
    final otherUid = otherParticipantId(myUid);
    return participantEmails[otherUid] ?? '';
  }

  String otherRole(String myUid) {
    final otherUid = otherParticipantId(myUid);
    return AppUser.normalizeRole(participantRoles[otherUid]);
  }

  String otherRoleLabel(String myUid) {
    switch (otherRole(myUid)) {
      case 'admin':
        return 'Manager';
      case 'employee':
        return 'Staff';
      case 'customer':
        return 'Customer';
      default:
        return 'Member';
    }
  }

  String otherInitials(String myUid) {
    final parts = otherName(myUid)
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  int unreadFor(String myUid) => unreadCounts[myUid] ?? 0;

  bool isOtherTyping(String myUid) {
    final otherUid = otherParticipantId(myUid);
    return typing[otherUid] == true;
  }

  factory ChatConversation.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ChatConversation.fromMap(doc.id, data);
  }

  factory ChatConversation.fromMap(String id, Map<String, dynamic> data) {
    final rawParticipants = data['participants'];
    final participants = rawParticipants is List
        ? rawParticipants.whereType<String>().toList()
        : const <String>[];

    return ChatConversation(
      id: id,
      participants: participants,
      participantNames: _stringMap(data['participantNames']),
      participantEmails: _stringMap(data['participantEmails']),
      participantRoles: _stringMap(data['participantRoles']),
      lastMessage: (data['lastMessage'] as String?) ?? '',
      lastMessageSenderId: (data['lastMessageSenderId'] as String?) ?? '',
      lastMessageAt: (data['lastMessageAt'] as Timestamp?)?.toDate(),
      unreadCounts: _intMap(data['unreadCounts']),
      typing: _boolMap(data['typing']),
    );
  }

  static Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        if (entry.key is String && entry.value is String)
          entry.key as String: entry.value as String,
    };
  }

  static Map<String, int> _intMap(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        if (entry.key is String && entry.value is num)
          entry.key as String: (entry.value as num).toInt(),
    };
  }

  static Map<String, bool> _boolMap(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        if (entry.key is String && entry.value is bool)
          entry.key as String: entry.value as bool,
    };
  }
}

/// A single message inside `conversations/{id}/messages/{messageId}`.
class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime? createdAt;
  final List<String> readBy;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.createdAt,
    this.readBy = const [],
  });

  bool isReadBy(String uid) => readBy.contains(uid);

  factory ChatMessage.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawReadBy = data['readBy'];
    return ChatMessage(
      id: doc.id,
      senderId: (data['senderId'] as String?) ?? '',
      senderName: (data['senderName'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      readBy: rawReadBy is List
          ? rawReadBy.whereType<String>().toList()
          : const [],
    );
  }
}
