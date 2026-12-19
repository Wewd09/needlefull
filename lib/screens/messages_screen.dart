import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/chat_models.dart';
import '../services/chat_service.dart';
import 'chat_screen.dart';

/// Meta Messenger-style conversations & people directory screen.
class MessagesScreen extends StatefulWidget {
  final AppUser currentUser;
  final String heading;
  final String subtitle;
  final ChatBackend? chatBackend;

  const MessagesScreen({
    super.key,
    required this.currentUser,
    required this.heading,
    required this.subtitle,
    this.chatBackend,
  });

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _searchCtrl = TextEditingController();
  bool _unreadOnly = false;
  bool _openingChat = false;

  ChatBackend get _backend => widget.chatBackend ?? FirebaseChatBackend.instance;

  String get _myUid => widget.currentUser.uid;

  @override
  void initState() {
    super.initState();
    unawaited(
      _backend
          .ensureUserProfile(widget.currentUser, isOnline: true)
          .catchError((_) {}),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openChatWithUser(ChatUserProfile otherUser) async {
    if (_openingChat) return;
    setState(() => _openingChat = true);
    try {
      final conversation = await _backend.getOrCreateConversation(
        currentUser: widget.currentUser,
        otherUser: otherUser,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            currentUser: widget.currentUser,
            conversation: conversation,
            otherUser: otherUser,
            chatBackend: widget.chatBackend,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open chat: $e')),
      );
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  Future<void> _openExistingConversation(
    ChatConversation conversation,
    ChatUserProfile? otherUser,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          currentUser: widget.currentUser,
          conversation: conversation,
          otherUser: otherUser,
          chatBackend: widget.chatBackend,
        ),
      ),
    );
  }

  void _showNewChatSheet(List<ChatUserProfile> otherUsers) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => _NewChatPickerSheet(
        users: otherUsers,
        onSelectUser: (user) {
          Navigator.of(sheetCtx).pop();
          _openChatWithUser(user);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    return StreamBuilder<List<ChatUserProfile>>(
      stream: _backend.watchAllUsers(),
      builder: (context, usersSnap) {
        final allUsers = usersSnap.data ?? const <ChatUserProfile>[];
        final myEmail = widget.currentUser.email.trim().toLowerCase();
        final otherUsers = allUsers.where((u) {
          if (u.uid == _myUid) return false;
          final uEmail = u.email.trim().toLowerCase();
          if (myEmail.isNotEmpty && uEmail == myEmail) return false;
          return true;
        }).toList();
        final usersById = {for (final u in otherUsers) u.uid: u};

        return StreamBuilder<List<ChatConversation>>(
          stream: _backend.watchUserConversations(_myUid),
          builder: (context, convSnap) {
            final allConvs = convSnap.data ?? const <ChatConversation>[];
            final unreadTotal = allConvs.fold<int>(
              0,
              (sum, c) => sum + (c.unreadFor(_myUid) > 0 ? 1 : 0),
            );

            final filteredConvs = allConvs.where((c) {
              if (_unreadOnly && c.unreadFor(_myUid) == 0) return false;
              if (query.isEmpty) return true;
              final name = c.otherName(_myUid).toLowerCase();
              final email = c.otherEmail(_myUid).toLowerCase();
              final role = c.otherRoleLabel(_myUid).toLowerCase();
              final preview = c.lastMessage.toLowerCase();
              return name.contains(query) ||
                  email.contains(query) ||
                  role.contains(query) ||
                  preview.contains(query);
            }).toList();

            final matchingPeople = query.isEmpty
                ? const <ChatUserProfile>[]
                : otherUsers.where((u) {
                    return u.effectiveName.toLowerCase().contains(query) ||
                        u.email.toLowerCase().contains(query) ||
                        u.roleLabel.toLowerCase().contains(query);
                  }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.heading,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  widget.subtitle,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton.filledTonal(
                            key: const ValueKey('new-chat-button'),
                            tooltip: 'New message',
                            onPressed: () => _showNewChatSheet(otherUsers),
                            icon: const Icon(Icons.edit_square),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search people or messages',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor:
                              theme.colorScheme.surfaceContainerHighest,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
                if (otherUsers.isNotEmpty && query.isEmpty)
                  SizedBox(
                    height: 92,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      itemCount: otherUsers.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 14),
                      itemBuilder: (context, index) {
                        final person = otherUsers[index];
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _openChatWithUser(person),
                          child: SizedBox(
                            width: 64,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _AvatarWithStatus(
                                  initials: person.initials,
                                  isOnline: person.isOnline,
                                  radius: 24,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  person.effectiveName.split(' ').first,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All chats'),
                        selected: !_unreadOnly,
                        onSelected: (_) => setState(() => _unreadOnly = false),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text('Unread ($unreadTotal)'),
                        selected: _unreadOnly,
                        onSelected: (_) => setState(() => _unreadOnly = true),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _buildListBody(
                    context,
                    convSnap: convSnap,
                    filteredConvs: filteredConvs,
                    matchingPeople: matchingPeople,
                    otherUsers: otherUsers,
                    usersById: usersById,
                    query: query,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildListBody(
    BuildContext context, {
    required AsyncSnapshot<List<ChatConversation>> convSnap,
    required List<ChatConversation> filteredConvs,
    required List<ChatUserProfile> matchingPeople,
    required List<ChatUserProfile> otherUsers,
    required Map<String, ChatUserProfile> usersById,
    required String query,
  }) {
    final theme = Theme.of(context);

    if (convSnap.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load conversations.\n${convSnap.error}',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (!convSnap.hasData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (filteredConvs.isEmpty && matchingPeople.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 48,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                _unreadOnly
                    ? 'No unread conversations'
                    : query.isNotEmpty
                        ? 'No matching chats or people'
                        : 'No conversations yet',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                otherUsers.isEmpty
                    ? 'Other users will appear here once they sign in.'
                    : 'Tap someone above or start a new chat.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              if (otherUsers.isNotEmpty && !_unreadOnly) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _showNewChatSheet(otherUsers),
                  icon: const Icon(Icons.add_comment_outlined),
                  label: const Text('Start a chat'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        if (matchingPeople.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(
              'PEOPLE',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
                letterSpacing: 1.1,
              ),
            ),
          ),
          for (final person in matchingPeople)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _AvatarWithStatus(
                initials: person.initials,
                isOnline: person.isOnline,
              ),
              title: Text(
                person.effectiveName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('${person.roleLabel} • ${person.email}'),
              trailing: const Icon(Icons.chat_outlined, size: 20),
              onTap: () => _openChatWithUser(person),
            ),
          const Divider(height: 16),
        ],
        for (int i = 0; i < filteredConvs.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          _ConversationTile(
            conversation: filteredConvs[i],
            myUid: _myUid,
            otherUser: usersById[filteredConvs[i].otherParticipantId(_myUid)],
            onTap: () => _openExistingConversation(
              filteredConvs[i],
              usersById[filteredConvs[i].otherParticipantId(_myUid)],
            ),
          ),
        ],
      ],
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final ChatConversation conversation;
  final String myUid;
  final ChatUserProfile? otherUser;
  final VoidCallback onTap;

  const _ConversationTile({
    required this.conversation,
    required this.myUid,
    required this.otherUser,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unread = conversation.unreadFor(myUid);
    final isUnread = unread > 0;
    final isTyping = conversation.isOtherTyping(myUid);
    final sentByMe = conversation.lastMessageSenderId == myUid;

    final previewText = isTyping
        ? 'Typing...'
        : conversation.lastMessage.isEmpty
            ? 'Tap to say hello'
            : sentByMe
                ? 'You: ${conversation.lastMessage}'
                : conversation.lastMessage;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: _AvatarWithStatus(
        initials: conversation.otherInitials(myUid),
        isOnline: otherUser?.isOnline ?? false,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              conversation.otherName(myUid),
              style: TextStyle(
                fontWeight: isUnread ? FontWeight.w700 : FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatTimestamp(conversation.lastMessageAt),
            style: theme.textTheme.labelSmall?.copyWith(
              color: isUnread
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: isUnread ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            previewText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isTyping
                  ? theme.colorScheme.primary
                  : isUnread
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
              fontWeight:
                  isUnread || isTyping ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            conversation.otherRoleLabel(myUid),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      trailing: isUnread
          ? CircleAvatar(
              radius: 10,
              backgroundColor: theme.colorScheme.primary,
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : null,
      onTap: onTap,
    );
  }

  static String _formatTimestamp(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final dayDiff = today.difference(target).inDays;
    if (dayDiff == 0) {
      final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final m = dt.minute.toString().padLeft(2, '0');
      final p = dt.hour >= 12 ? 'PM' : 'AM';
      return '$h:$m $p';
    }
    if (dayDiff == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }
}

class _AvatarWithStatus extends StatelessWidget {
  final String initials;
  final bool isOnline;
  final double radius;

  const _AvatarWithStatus({
    required this.initials,
    required this.isOnline,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Text(
            initials,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.colorScheme.surface,
                  width: 2,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _NewChatPickerSheet extends StatefulWidget {
  final List<ChatUserProfile> users;
  final ValueChanged<ChatUserProfile> onSelectUser;

  const _NewChatPickerSheet({
    required this.users,
    required this.onSelectUser,
  });

  @override
  State<_NewChatPickerSheet> createState() => _NewChatPickerSheetState();
}

class _NewChatPickerSheetState extends State<_NewChatPickerSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _ctrl.text.trim().toLowerCase();
    final filtered = widget.users.where((u) {
      if (q.isEmpty) return true;
      return u.effectiveName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.roleLabel.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, scrollCtrl) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'New message',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ctrl,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by name, email, or role',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('No users found'))
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final user = filtered[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: _AvatarWithStatus(
                            initials: user.initials,
                            isOnline: user.isOnline,
                          ),
                          title: Text(
                            user.effectiveName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('${user.roleLabel} • ${user.email}'),
                          onTap: () => widget.onSelectUser(user),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
