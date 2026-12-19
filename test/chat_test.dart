import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:needlefull/models/app_user.dart';
import 'package:needlefull/models/chat_models.dart';
import 'package:needlefull/screens/chat_screen.dart';
import 'package:needlefull/screens/messages_screen.dart';
import 'package:needlefull/services/chat_service.dart';

class FakeChatBackend implements ChatBackend {
  final List<ChatUserProfile> users = [];
  final Map<String, ChatConversation> conversations = {};
  final Map<String, List<ChatMessage>> messages = {};

  final _usersCtrl = StreamController<List<ChatUserProfile>>.broadcast();
  final _convsCtrl = StreamController<List<ChatConversation>>.broadcast();
  final Map<String, StreamController<ChatConversation?>> _convCtrls = {};
  final Map<String, StreamController<List<ChatMessage>>> _msgCtrls = {};

  void seedUsers(List<ChatUserProfile> initial) {
    users
      ..clear()
      ..addAll(initial);
    _usersCtrl.add(List.unmodifiable(users));
  }

  void _emitConversations() {
    final list = conversations.values.toList()
      ..sort((a, b) {
        final aTime = a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
    _convsCtrl.add(list);
    for (final entry in _convCtrls.entries) {
      entry.value.add(conversations[entry.key]);
    }
  }

  @override
  Future<void> ensureUserProfile(AppUser user, {bool isOnline = true}) async {
    final idx = users.indexWhere((u) => u.uid == user.uid);
    final profile = ChatUserProfile.fromAppUser(user, isOnline: isOnline);
    if (idx >= 0) {
      users[idx] = profile;
    } else {
      users.add(profile);
    }
    _usersCtrl.add(List.unmodifiable(users));
  }

  @override
  Future<void> setOnlineStatus(String uid, bool isOnline) async {}

  @override
  Stream<List<ChatUserProfile>> watchAllUsers() {
    return Stream<List<ChatUserProfile>>.multi((controller) {
      controller.add(List.unmodifiable(users));
      final sub = _usersCtrl.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<ChatConversation>> watchUserConversations(String myUid) {
    return Stream<List<ChatConversation>>.multi((controller) {
      List<ChatConversation> filtered() => conversations.values
          .where((c) => c.participants.contains(myUid))
          .toList()
        ..sort((a, b) {
          final aTime =
              a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime =
              b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });
      controller.add(filtered());
      final sub = _convsCtrl.stream.listen((_) => controller.add(filtered()));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<ChatConversation?> watchConversation(String conversationId) {
    final ctrl = _convCtrls.putIfAbsent(
      conversationId,
      () => StreamController<ChatConversation?>.broadcast(),
    );
    return Stream<ChatConversation?>.multi((controller) {
      controller.add(conversations[conversationId]);
      final sub = ctrl.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    final ctrl = _msgCtrls.putIfAbsent(
      conversationId,
      () => StreamController<List<ChatMessage>>.broadcast(),
    );
    return Stream<List<ChatMessage>>.multi((controller) {
      controller.add(List.unmodifiable(messages[conversationId] ?? const []));
      final sub = ctrl.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<ChatConversation> getOrCreateConversation({
    required AppUser currentUser,
    required ChatUserProfile otherUser,
  }) async {
    final id = dmConversationId(currentUser.uid, otherUser.uid);
    final existing = conversations[id];
    if (existing != null) return existing;

    final myProfile = ChatUserProfile.fromAppUser(currentUser);
    final conv = ChatConversation(
      id: id,
      participants: [currentUser.uid, otherUser.uid]..sort(),
      participantNames: {
        currentUser.uid: myProfile.effectiveName,
        otherUser.uid: otherUser.effectiveName,
      },
      participantEmails: {
        currentUser.uid: currentUser.email,
        otherUser.uid: otherUser.email,
      },
      participantRoles: {
        currentUser.uid: myProfile.role,
        otherUser.uid: otherUser.role,
      },
      lastMessage: '',
      lastMessageSenderId: '',
      lastMessageAt: DateTime.now(),
      unreadCounts: {currentUser.uid: 0, otherUser.uid: 0},
      typing: {currentUser.uid: false, otherUser.uid: false},
    );
    conversations[id] = conv;
    messages.putIfAbsent(id, () => []);
    _emitConversations();
    return conv;
  }

  @override
  Future<void> sendMessage({
    required String conversationId,
    required AppUser sender,
    required String otherUid,
    required String text,
  }) async {
    final list = messages.putIfAbsent(conversationId, () => []);
    final msg = ChatMessage(
      id: 'msg-${list.length + 1}',
      senderId: sender.uid,
      senderName: sender.displayName ?? sender.email,
      text: text.trim(),
      createdAt: DateTime.now(),
      readBy: [sender.uid],
    );
    list.add(msg);
    _msgCtrls[conversationId]?.add(List.unmodifiable(list));

    final old = conversations[conversationId];
    if (old != null) {
      final newUnread = Map<String, int>.from(old.unreadCounts);
      newUnread[sender.uid] = 0;
      newUnread[otherUid] = (newUnread[otherUid] ?? 0) + 1;
      conversations[conversationId] = ChatConversation(
        id: old.id,
        participants: old.participants,
        participantNames: old.participantNames,
        participantEmails: old.participantEmails,
        participantRoles: old.participantRoles,
        lastMessage: text.trim(),
        lastMessageSenderId: sender.uid,
        lastMessageAt: DateTime.now(),
        unreadCounts: newUnread,
        typing: {...old.typing, sender.uid: false},
      );
      _emitConversations();
    }
  }

  @override
  Future<void> markConversationRead(String conversationId, String myUid) async {
    final old = conversations[conversationId];
    if (old != null) {
      conversations[conversationId] = ChatConversation(
        id: old.id,
        participants: old.participants,
        participantNames: old.participantNames,
        participantEmails: old.participantEmails,
        participantRoles: old.participantRoles,
        lastMessage: old.lastMessage,
        lastMessageSenderId: old.lastMessageSenderId,
        lastMessageAt: old.lastMessageAt,
        unreadCounts: {...old.unreadCounts, myUid: 0},
        typing: old.typing,
      );
      _emitConversations();
    }
  }

  @override
  Future<void> setTyping(
    String conversationId,
    String myUid,
    bool isTyping,
  ) async {}

  void dispose() {
    _usersCtrl.close();
    _convsCtrl.close();
    for (final c in _convCtrls.values) {
      c.close();
    }
    for (final c in _msgCtrls.values) {
      c.close();
    }
  }
}

void main() {
  test('dmConversationId is deterministic regardless of argument order', () {
    expect(dmConversationId('uid_b', 'uid_a'), 'uid_a_uid_b');
    expect(dmConversationId('uid_a', 'uid_b'), 'uid_a_uid_b');
  });

  testWidgets(
    'Any user can discover other users, start a chat, and send messages',
    (WidgetTester tester) async {
      final backend = FakeChatBackend();
      addTearDown(backend.dispose);

      const customer = AppUser(
        uid: 'cust-1',
        email: 'olivia@example.com',
        role: 'customer',
        displayName: 'Olivia Bennett',
      );
      const tailor = ChatUserProfile(
        uid: 'emp-1',
        email: 'amara@needlefull.com',
        displayName: 'Amara Okafor',
        role: 'employee',
        isOnline: true,
      );
      const admin = ChatUserProfile(
        uid: 'adm-1',
        email: 'manager@needlefull.com',
        displayName: 'Daniel Cruz',
        role: 'admin',
        isOnline: false,
      );

      backend.seedUsers([tailor, admin]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessagesScreen(
              currentUser: customer,
              heading: 'Messages',
              subtitle: 'Chat with anyone',
              chatBackend: backend,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Both other users appear in the active/people strip.
      expect(find.text('Amara'), findsOneWidget);
      expect(find.text('Daniel'), findsOneWidget);

      // Tap Amara to open a 1-on-1 Messenger chat.
      await tester.tap(find.text('Amara'));
      await tester.pumpAndSettle();

      expect(find.byType(ChatScreen), findsOneWidget);
      expect(find.text('Amara Okafor'), findsAtLeastNWidgets(1));
      expect(find.text('Active now'), findsOneWidget);

      // Send a message.
      await tester.enterText(
        find.byType(TextField),
        'Hi Amara, is my suit ready?',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('chat-send-button')));
      await tester.pumpAndSettle();

      expect(find.text('Hi Amara, is my suit ready?'), findsOneWidget);
      expect(find.text('Sent'), findsOneWidget);

      // Navigate back to MessagesScreen and verify conversation preview.
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.text('You: Hi Amara, is my suit ready?'),
        findsOneWidget,
      );

      // Search by email and verify the matching user appears under PEOPLE.
      await tester.enterText(
        find.widgetWithText(TextField, 'Search people or messages'),
        'manager@needlefull.com',
      );
      await tester.pumpAndSettle();

      expect(find.text('PEOPLE'), findsOneWidget);
      expect(find.text('Daniel Cruz'), findsOneWidget);
      expect(find.text('Manager • manager@needlefull.com'), findsOneWidget);
    },
  );
}
