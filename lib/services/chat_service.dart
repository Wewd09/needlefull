import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_user.dart';
import '../models/chat_models.dart';

/// Abstraction over chat persistence so screens can run against Firestore
/// in production and against an in-memory fake in widget tests.
abstract class ChatBackend {
  Future<void> ensureUserProfile(AppUser user, {bool isOnline = true});

  Future<void> setOnlineStatus(String uid, bool isOnline);

  Stream<List<ChatUserProfile>> watchAllUsers();

  Stream<List<ChatConversation>> watchUserConversations(String myUid);

  Stream<ChatConversation?> watchConversation(String conversationId);

  Stream<List<ChatMessage>> watchMessages(String conversationId);

  Future<ChatConversation> getOrCreateConversation({
    required AppUser currentUser,
    required ChatUserProfile otherUser,
  });

  Future<void> sendMessage({
    required String conversationId,
    required AppUser sender,
    required String otherUid,
    required String text,
  });

  Future<void> markConversationRead(String conversationId, String myUid);

  Future<void> setTyping(String conversationId, String myUid, bool isTyping);
}

/// Deterministic 1-on-1 conversation ID for two user UIDs.
String dmConversationId(String uidA, String uidB) {
  return uidA.compareTo(uidB) <= 0 ? '${uidA}_$uidB' : '${uidB}_$uidA';
}

/// Production Firestore implementation of [ChatBackend].
class FirebaseChatBackend implements ChatBackend {
  FirebaseChatBackend._();

  static final FirebaseChatBackend instance = FirebaseChatBackend._();

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _profiles =>
      _db.collection('chat_profiles');

  static CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  static CollectionReference<Map<String, dynamic>> get _conversations =>
      _db.collection('conversations');

  @override
  Future<void> ensureUserProfile(AppUser user, {bool isOnline = true}) async {
    if (Firebase.apps.isEmpty) return;
    final profile = ChatUserProfile.fromAppUser(user, isOnline: isOnline);
    await _profiles.doc(user.uid).set({
      'uid': user.uid,
      'email': profile.email,
      'displayName': profile.displayName,
      'role': profile.role.isEmpty ? 'customer' : profile.role,
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> setOnlineStatus(String uid, bool isOnline) async {
    if (uid.isEmpty || Firebase.apps.isEmpty) return;
    await _profiles.doc(uid).update({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<List<ChatUserProfile>> watchAllUsers() {
    if (Firebase.apps.isEmpty) return Stream.value(const []);

    return Stream<List<ChatUserProfile>>.multi((controller) {
      var profileDocs = <ChatUserProfile>[];
      var userDocs = <ChatUserProfile>[];

      void emitMerged() {
        final mergedByKey = <String, ChatUserProfile>{};

        String keyFor(ChatUserProfile u) {
          final email = u.email.trim().toLowerCase();
          return email.isNotEmpty ? 'email:$email' : 'uid:${u.uid}';
        }

        for (final u in userDocs) {
          mergedByKey[keyFor(u)] = u;
        }
        // `chat_profiles` has live online status, displayName, and Auth UID.
        for (final p in profileDocs) {
          mergedByKey[keyFor(p)] = p;
        }

        final merged = mergedByKey.values.toList()
          ..sort((a, b) {
            if (a.isOnline != b.isOnline) {
              return a.isOnline ? -1 : 1;
            }
            return a.effectiveName.toLowerCase().compareTo(
                  b.effectiveName.toLowerCase(),
                );
          });
        if (!controller.isClosed) {
          controller.add(merged);
        }
      }

      final profilesSub = _profiles.snapshots().listen(
        (snapshot) {
          profileDocs = snapshot.docs.map(ChatUserProfile.fromFirestore).toList();
          emitMerged();
        },
        onError: (Object error, StackTrace stack) {
          if (!controller.isClosed) controller.addError(error, stack);
        },
      );

      final usersSub = _users.snapshots().listen(
        (snapshot) {
          userDocs = snapshot.docs.map((doc) {
            final data = doc.data();
            final rawEmail = (data['email'] as String?)?.trim() ?? '';
            final email = rawEmail.isNotEmpty
                ? rawEmail
                : (doc.id.contains('@') ? doc.id : '');
            final rawUid = (data['uid'] as String?)?.trim() ?? '';
            final uid = rawUid.isNotEmpty ? rawUid : doc.id;
            return ChatUserProfile.fromMap(uid, {
              ...data,
              'uid': uid,
              'email': email,
            });
          }).toList();
          emitMerged();
        },
        onError: (_) {
          // If `/users` read is restricted by older rules, still serve `chat_profiles`.
          emitMerged();
        },
      );

      controller.onCancel = () async {
        await profilesSub.cancel();
        await usersSub.cancel();
      };
    });
  }

  @override
  Stream<List<ChatConversation>> watchUserConversations(String myUid) {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    return _conversations
        .where('participants', arrayContains: myUid)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map(ChatConversation.fromFirestore).toList();
      list.sort((a, b) {
        final aTime = a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  @override
  Stream<ChatConversation?> watchConversation(String conversationId) {
    if (Firebase.apps.isEmpty) return Stream.value(null);
    return _conversations.doc(conversationId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return ChatConversation.fromFirestore(doc);
    });
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    return _conversations
        .doc(conversationId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map(ChatMessage.fromFirestore).toList();
    });
  }

  @override
  Future<ChatConversation> getOrCreateConversation({
    required AppUser currentUser,
    required ChatUserProfile otherUser,
  }) async {
    final convId = dmConversationId(currentUser.uid, otherUser.uid);
    final docRef = _conversations.doc(convId);

    try {
      final existing = await docRef.get();
      if (existing.exists) {
        return ChatConversation.fromFirestore(existing);
      }
    } on FirebaseException catch (e) {
      // Reading a non-existent conversation can return permission-denied when
      // rules check `resource.data.participants`. Proceed to create it.
      if (e.code != 'permission-denied') rethrow;
    }

    final myProfile = ChatUserProfile.fromAppUser(currentUser);
    final participants = [currentUser.uid, otherUser.uid]..sort();
    final participantNames = {
      currentUser.uid: myProfile.effectiveName,
      otherUser.uid: otherUser.effectiveName,
    };
    final participantEmails = {
      currentUser.uid: currentUser.email,
      otherUser.uid: otherUser.email,
    };
    final participantRoles = {
      currentUser.uid: myProfile.role,
      otherUser.uid: otherUser.role,
    };
    final unreadCounts = {
      currentUser.uid: 0,
      otherUser.uid: 0,
    };
    final typing = {
      currentUser.uid: false,
      otherUser.uid: false,
    };

    await docRef.set({
      'participants': participants,
      'participantNames': participantNames,
      'participantEmails': participantEmails,
      'participantRoles': participantRoles,
      'lastMessage': '',
      'lastMessageSenderId': '',
      'lastMessageAt': FieldValue.serverTimestamp(),
      'unreadCounts': unreadCounts,
      'typing': typing,
    });

    return ChatConversation(
      id: convId,
      participants: participants,
      participantNames: participantNames,
      participantEmails: participantEmails,
      participantRoles: participantRoles,
      lastMessage: '',
      lastMessageSenderId: '',
      lastMessageAt: DateTime.now(),
      unreadCounts: unreadCounts,
      typing: typing,
    );
  }

  @override
  Future<void> sendMessage({
    required String conversationId,
    required AppUser sender,
    required String otherUid,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final senderProfile = ChatUserProfile.fromAppUser(sender);
    final convRef = _conversations.doc(conversationId);
    final msgRef = convRef.collection('messages').doc();

    final batch = _db.batch();
    batch.set(msgRef, {
      'senderId': sender.uid,
      'senderName': senderProfile.effectiveName,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
      'readBy': [sender.uid],
    });
    batch.update(convRef, {
      'lastMessage': trimmed,
      'lastMessageSenderId': sender.uid,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'unreadCounts.${sender.uid}': 0,
      'unreadCounts.$otherUid': FieldValue.increment(1),
      'typing.${sender.uid}': false,
    });
    await batch.commit();
  }

  @override
  Future<void> markConversationRead(String conversationId, String myUid) async {
    final convRef = _conversations.doc(conversationId);
    await convRef.update({
      'unreadCounts.$myUid': 0,
    });

    final recent = await convRef
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(30)
        .get();

    final batch = _db.batch();
    var hasUpdates = false;
    for (final doc in recent.docs) {
      final readBy = doc.data()['readBy'];
      final alreadyRead = readBy is List && readBy.contains(myUid);
      if (!alreadyRead) {
        batch.update(doc.reference, {
          'readBy': FieldValue.arrayUnion([myUid]),
        });
        hasUpdates = true;
      }
    }
    if (hasUpdates) {
      await batch.commit();
    }
  }

  @override
  Future<void> setTyping(
    String conversationId,
    String myUid,
    bool isTyping,
  ) async {
    await _conversations.doc(conversationId).update({
      'typing.$myUid': isTyping,
    });
  }
}
