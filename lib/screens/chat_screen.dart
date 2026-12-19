import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/chat_models.dart';
import '../services/chat_service.dart';

/// Meta Messenger-style 1-on-1 conversation screen.
class ChatScreen extends StatefulWidget {
  final AppUser currentUser;
  final ChatConversation conversation;
  final ChatUserProfile? otherUser;
  final ChatBackend? chatBackend;

  const ChatScreen({
    super.key,
    required this.currentUser,
    required this.conversation,
    this.otherUser,
    this.chatBackend,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _typingTimer;
  bool _isTyping = false;
  bool _isSending = false;
  String? _selectedMessageId;
  int _lastMessageCount = 0;

  ChatBackend get _backend => widget.chatBackend ?? FirebaseChatBackend.instance;

  String get _myUid => widget.currentUser.uid;

  String get _otherUid => widget.conversation.otherParticipantId(_myUid);

  @override
  void initState() {
    super.initState();
    _markReadSafe();
    _msgCtrl.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    if (_isTyping) {
      unawaited(
        _backend
            .setTyping(widget.conversation.id, _myUid, false)
            .catchError((_) {}),
      );
    }
    _msgCtrl.removeListener(_onTextChanged);
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _markReadSafe() {
    unawaited(
      _backend
          .markConversationRead(widget.conversation.id, _myUid)
          .catchError((_) {}),
    );
  }

  void _onTextChanged() {
    final hasText = _msgCtrl.text.trim().isNotEmpty;
    if (hasText && !_isTyping) {
      _isTyping = true;
      unawaited(
        _backend
            .setTyping(widget.conversation.id, _myUid, true)
            .catchError((_) {}),
      );
    }
    _typingTimer?.cancel();
    if (hasText) {
      _typingTimer = Timer(const Duration(seconds: 2), () {
        if (_isTyping) {
          _isTyping = false;
          unawaited(
            _backend
                .setTyping(widget.conversation.id, _myUid, false)
                .catchError((_) {}),
          );
        }
      });
    } else if (_isTyping) {
      _isTyping = false;
      unawaited(
        _backend
            .setTyping(widget.conversation.id, _myUid, false)
            .catchError((_) {}),
      );
    }
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isSending) return;

    _typingTimer?.cancel();
    _isTyping = false;
    _msgCtrl.clear();

    setState(() => _isSending = true);
    try {
      await _backend.sendMessage(
        conversationId: widget.conversation.id,
        sender: widget.currentUser,
        otherUid: _otherUid,
        text: text,
      );
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send message: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StreamBuilder<ChatConversation?>(
      stream: _backend.watchConversation(widget.conversation.id),
      initialData: widget.conversation,
      builder: (context, convSnap) {
        final conv = convSnap.data ?? widget.conversation;
        final otherName = conv.otherName(_myUid);
        final otherInitials = conv.otherInitials(_myUid);
        final otherRoleLabel = conv.otherRoleLabel(_myUid);
        final isOtherTyping = conv.isOtherTyping(_myUid);
        final isOnline = widget.otherUser?.isOnline ?? false;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Text(
                        otherInitials,
                        style: TextStyle(
                          fontSize: 13,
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
                          width: 11,
                          height: 11,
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
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              otherName,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              otherRoleLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: theme.colorScheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        isOtherTyping
                            ? 'Typing...'
                            : isOnline
                                ? 'Active now'
                                : _formatLastSeen(widget.otherUser?.lastSeen),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: isOtherTyping
                              ? theme.colorScheme.primary
                              : isOnline
                                  ? const Color(0xFF16A34A)
                                  : theme.colorScheme.onSurfaceVariant,
                          fontWeight: isOtherTyping
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: StreamBuilder<List<ChatMessage>>(
                  stream: _backend.watchMessages(widget.conversation.id),
                  builder: (context, msgSnap) {
                    if (msgSnap.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Could not load messages.\n${msgSnap.error}',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    if (!msgSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final messages = msgSnap.data!;
                    if (messages.length != _lastMessageCount) {
                      _lastMessageCount = messages.length;
                      if (messages.any(
                        (m) => m.senderId != _myUid && !m.isReadBy(_myUid),
                      )) {
                        _markReadSafe();
                      }
                      _scrollToBottom();
                    }

                    if (messages.isEmpty && !isOtherTyping) {
                      return _EmptyChatPlaceholder(
                        otherName: otherName,
                        otherInitials: otherInitials,
                        otherRoleLabel: otherRoleLabel,
                      );
                    }

                    return ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      itemCount: messages.length + (isOtherTyping ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (isOtherTyping && index == messages.length) {
                          return _TypingIndicatorBubble(
                            initials: otherInitials,
                          );
                        }

                        final m = messages[index];
                        final prev = index > 0 ? messages[index - 1] : null;
                        final next = index + 1 < messages.length
                            ? messages[index + 1]
                            : null;

                        final showDateHeader =
                            _shouldShowDateHeader(prev?.createdAt, m.createdAt);
                        final isMine = m.senderId == _myUid;
                        final samePrev =
                            prev != null && prev.senderId == m.senderId && !showDateHeader;
                        final sameNext = next != null &&
                            next.senderId == m.senderId &&
                            !_shouldShowDateHeader(m.createdAt, next.createdAt);

                        final isLastMessage = index == messages.length - 1;
                        final showTimestamp = _selectedMessageId == m.id;

                        return Column(
                          children: [
                            if (showDateHeader)
                              _DateDivider(date: m.createdAt),
                            _MessengerBubble(
                              message: m,
                              isMine: isMine,
                              samePrev: samePrev,
                              sameNext: sameNext,
                              otherInitials: otherInitials,
                              showTimestamp: showTimestamp,
                              onTap: () {
                                setState(() {
                                  _selectedMessageId =
                                      _selectedMessageId == m.id ? null : m.id;
                                });
                              },
                            ),
                            if (isLastMessage && isMine)
                              Padding(
                                padding: const EdgeInsets.only(
                                  right: 4,
                                  top: 2,
                                  bottom: 4,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    m.isReadBy(_otherUid) ? 'Seen' : 'Sent',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 11,
                                      color: m.isReadBy(_otherUid)
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(
                      top: BorderSide(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _msgCtrl,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          minLines: 1,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: 'Message...',
                            filled: true,
                            fillColor:
                                theme.colorScheme.surfaceContainerHighest,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        key: const ValueKey('chat-send-button'),
                        onPressed:
                            _msgCtrl.text.trim().isEmpty || _isSending
                                ? null
                                : _send,
                        icon: const Icon(Icons.send_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static bool _shouldShowDateHeader(DateTime? prev, DateTime? current) {
    if (current == null) return false;
    if (prev == null) return true;
    return prev.year != current.year ||
        prev.month != current.month ||
        prev.day != current.day;
  }

  static String _formatLastSeen(DateTime? lastSeen) {
    if (lastSeen == null) return 'Tap to chat';
    final diff = DateTime.now().difference(lastSeen);
    if (diff.inMinutes < 1) return 'Active just now';
    if (diff.inMinutes < 60) return 'Active ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Active ${diff.inHours}h ago';
    return 'Active ${diff.inDays}d ago';
  }
}

class _EmptyChatPlaceholder extends StatelessWidget {
  final String otherName;
  final String otherInitials;
  final String otherRoleLabel;

  const _EmptyChatPlaceholder({
    required this.otherName,
    required this.otherInitials,
    required this.otherRoleLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                otherInitials,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              otherName,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$otherRoleLabel • Needlefull',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Say hello to start the conversation!',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateDivider extends StatelessWidget {
  final DateTime? date;

  const _DateDivider({required this.date});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        _formatDate(date),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  static String _formatDate(DateTime? dt) {
    if (dt == null) return 'Today';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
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
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }
}

class _MessengerBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;
  final bool samePrev;
  final bool sameNext;
  final String otherInitials;
  final bool showTimestamp;
  final VoidCallback onTap;

  const _MessengerBubble({
    required this.message,
    required this.isMine,
    required this.samePrev,
    required this.sameNext,
    required this.otherInitials,
    required this.showTimestamp,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxWidth = MediaQuery.of(context).size.width * 0.72;

    final radius = BorderRadius.only(
      topLeft: Radius.circular(isMine || !samePrev ? 18 : 6),
      topRight: Radius.circular(!isMine || !samePrev ? 18 : 6),
      bottomLeft: Radius.circular(isMine || !sameNext ? 18 : 6),
      bottomRight: Radius.circular(!isMine || !sameNext ? 18 : 6),
    );

    return Padding(
      padding: EdgeInsets.only(
        top: samePrev ? 2 : 6,
        bottom: sameNext ? 2 : 6,
      ),
      child: Column(
        crossAxisAlignment:
            isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
                isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMine) ...[
                SizedBox(
                  width: 28,
                  child: !sameNext
                      ? CircleAvatar(
                          radius: 13,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: Text(
                            otherInitials,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 6),
              ],
              GestureDetector(
                onTap: onTap,
                child: Container(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: isMine
                        ? theme.colorScheme.primary
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: radius,
                  ),
                  child: Text(
                    message.text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: isMine
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (showTimestamp && message.createdAt != null)
            Padding(
              padding: EdgeInsets.only(
                top: 3,
                left: isMine ? 0 : 38,
                right: isMine ? 4 : 0,
              ),
              child: Text(
                _formatTime(message.createdAt!),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }
}

class _TypingIndicatorBubble extends StatelessWidget {
  final String initials;

  const _TypingIndicatorBubble({required this.initials});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              initials,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              '•••',
              style: theme.textTheme.bodyMedium?.copyWith(
                letterSpacing: 2,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
