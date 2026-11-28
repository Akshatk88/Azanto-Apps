import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../data/models/chat_model.dart';
import '../../../di/chat_providers.dart';
import '../../../di/network_providers.dart';
import '../../../di/push_providers.dart';
import '../../../di/socket_providers.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

/// Identifies one chat thread. For the delivery-partner chat, [orderId]
/// uniquely pins the conversation; support chat (`peerRole: ADMIN`) needs
/// neither [peerId] nor [orderId].
typedef ChatTarget = ({String peerRole, String? peerId, String? orderId});

class ChatState {
  final List<ChatMessage> messages;
  final String? conversationId;
  final bool isLoading;
  final bool isSending;
  final String? error;
  final bool peerTyping;

  const ChatState({
    this.messages = const [],
    this.conversationId,
    this.isLoading = true,
    this.isSending = false,
    this.error,
    this.peerTyping = false,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    String? conversationId,
    bool? isLoading,
    bool? isSending,
    String? error,
    bool? peerTyping,
    bool clearError = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      conversationId: conversationId ?? this.conversationId,
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      error: clearError ? null : (error ?? this.error),
      peerTyping: peerTyping ?? this.peerTyping,
    );
  }
}

// autoDispose: without it the thread lived for the whole app session, so
// reopening a chat showed the old messages and never loaded again.
final chatViewModelProvider =
    NotifierProvider.autoDispose.family<ChatViewModel, ChatState, ChatTarget>(ChatViewModel.new);

/// Oldest first, one copy of each message.
List<ChatMessage> _mergeSorted(List<ChatMessage> a, List<ChatMessage> b) {
  final byId = <String, ChatMessage>{};
  final noId = <ChatMessage>[];
  for (final m in [...a, ...b]) {
    if (m.id.isEmpty) {
      noId.add(m);
    } else {
      byId[m.id] = m;
    }
  }
  final all = [...byId.values, ...noId];
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  all.sort((x, y) => (x.createdAt ?? epoch).compareTo(y.createdAt ?? epoch));
  return all;
}

class ChatViewModel extends Notifier<ChatState> {
  final ChatTarget arg;
  ChatViewModel(this.arg);

  StreamSubscription? _messageSub;
  StreamSubscription? _pushSub;
  StreamSubscription? _typingSub;
  Timer? _typingResetTimer;
  Timer? _syncTimer;

  /// The customer–rider thread's id is the order's Mongo id on the Azanto
  /// server (chat.service.js keys it on `String(order._id)`), so it is known
  /// before any message exists.
  String? get _knownConversationId =>
      arg.peerRole == 'DELIVERY_PARTNER' && (arg.orderId ?? '').isNotEmpty ? arg.orderId : null;

  @override
  ChatState build() {
    ref.onDispose(() {
      _messageSub?.cancel();
      _pushSub?.cancel();
      _typingSub?.cancel();
      _typingResetTimer?.cancel();
      _syncTimer?.cancel();
    });
    _listenSocket();
    _listenPush();
    unawaited(Future.microtask(_init));
    // A message sent while the socket was down is otherwise only seen on the
    // next reopen; a light re-sync while the chat is open catches it.
    _syncTimer = Timer.periodic(const Duration(seconds: 10), (_) => resumeChat());
    return ChatState(conversationId: _knownConversationId);
  }

  void _listenPush() {
    final pushService = ref.read(pushServiceProvider);
    _pushSub = pushService.onForeground.listen((msg) {
      final data = msg.data;
      if (data['type']?.toString() != 'chat_message') return;
      if (!_isForThisThread(data)) return;
      // The push carries no message id or sender, so a bubble built from it
      // duplicated the real one arriving over the socket. Fetch instead.
      unawaited(resumeChat());
    });
  }

  void _listenSocket() {
    final service = ref.read(socketServiceProvider);
    _messageSub = service.chatMessages.listen((msg) {
      final data = msg.data;
      if (!_isForThisThread(data)) return;
      final message = ChatMessage.fromApi(data);
      // Avoid duplicating a message we just sent and already appended
      // optimistically (same id arriving back over the socket).
      if (state.messages.any((m) => m.id == message.id && m.id.isNotEmpty)) return;
      state = state.copyWith(
        messages: _mergeSorted(state.messages, [message]),
        conversationId: state.conversationId ?? message.conversationId,
      );
      final convId = state.conversationId;
      if (convId != null && convId.isNotEmpty) {
        unawaited(ref.read(chatRemoteDataSourceProvider).markRead(convId));
      }
    });
    _typingSub = service.chatTyping.listen((msg) {
      if (!_isForThisThread(msg.data)) return;
      final typing = msg.data['typing'] as bool? ?? false;
      state = state.copyWith(peerTyping: typing);
    });
  }

  /// Whether a socket/push payload belongs to this thread.
  ///
  /// A support (ADMIN) thread about the same order shares its orderId, so the
  /// orderId alone mixed the two chats; the conversation id is matched first,
  /// and the orderId only together with this thread's peer role.
  bool _isForThisThread(Map<String, dynamic> data) {
    final convId = state.conversationId;
    final msgConv = data['conversationId']?.toString();
    if (convId != null && msgConv != null && msgConv.isNotEmpty) return msgConv == convId;
    if (arg.orderId == null || data['orderId']?.toString() != arg.orderId) return false;
    final roles = {data['senderRole']?.toString(), data['recipientRole']?.toString()};
    return roles.contains(arg.peerRole) || roles.every((r) => r == null);
  }

  Future<void> _init() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      var conversationId = _knownConversationId;
      if (conversationId == null) {
        final conversations = await ref.read(chatRemoteDataSourceProvider).getConversations();
        final existing = conversations.where((c) {
          if (c.peerRole != arg.peerRole) return false;
          return arg.orderId == null || c.orderId == arg.orderId;
        }).toList();
        if (existing.isEmpty) {
          // No messages exchanged yet — start with an empty thread; the first
          // send establishes the conversation.
          state = state.copyWith(isLoading: false, messages: const []);
          return;
        }
        conversationId = existing.first.conversationId;
      }

      final List<ChatMessage> messages;
      try {
        messages = (await ref.read(chatRemoteDataSourceProvider).getMessages(conversationId: conversationId)).messages;
      } on AuthFailure {
        // 403 "Not your conversation": the server checks an arbitrary earlier
        // message's participants, which a reassigned rider's thread fails. The
        // thread is still usable for sending, so show it empty, not broken.
        state = state.copyWith(isLoading: false, messages: const [], conversationId: conversationId);
        return;
      }
      state = state.copyWith(
        isLoading: false,
        messages: _mergeSorted(const [], messages),
        conversationId: conversationId,
      );
      unawaited(ref.read(chatRemoteDataSourceProvider).markRead(conversationId));
    } catch (_) {
      state = state.copyWith(isLoading: false, error: 'Could not load messages. Pull down to retry.');
    }
  }

  Future<void> resumeChat() async {
    final convId = state.conversationId;
    if (convId == null || convId.isEmpty) return;

    // 1. Reconnect socket if needed
    final socketService = ref.read(socketServiceProvider);
    if (!socketService.isConnected) {
      final token = await ref.read(tokenStorageProvider).accessToken;
      if (token != null && token.isNotEmpty) {
        socketService.disconnect();
        socketService.connect(token);
      }
    }

    // 2. Fetch recent messages to sync any missed ones
    try {
      final result = await ref.read(chatRemoteDataSourceProvider).getMessages(
            conversationId: convId,
            page: 1,
            limit: 20,
          );

      final existingIds = state.messages.map((m) => m.id).toSet();
      final newMessages = result.messages.where((m) => !existingIds.contains(m.id)).toList();
      if (newMessages.isNotEmpty) {
        state = state.copyWith(messages: _mergeSorted(state.messages, newMessages));
      }
      unawaited(ref.read(chatRemoteDataSourceProvider).markRead(convId));
    } catch (_) {
      // Keep existing state if offline
    }
  }

  Future<void> retry() => _init();

  Future<String?> sendMessage(String text) async {
    final trimmed = text.trim();
    // The keyboard's send action isn't disabled while a send is in flight
    // the way the button is — a quick double submit sent the text twice.
    if (trimmed.isEmpty || state.isSending) return null;
    state = state.copyWith(isSending: true, clearError: true);
    try {
      final message = await ref.read(chatRemoteDataSourceProvider).sendMessage(
            peerRole: arg.peerRole,
            peerId: arg.peerId,
            orderId: arg.orderId,
            text: trimmed,
          );
      // The socket echo of this same message often lands before the HTTP
      // response does and is appended first — skip it here then.
      final alreadyShown =
          message.id.isNotEmpty && state.messages.any((m) => m.id == message.id);
      state = state.copyWith(
        messages: alreadyShown ? state.messages : _mergeSorted(state.messages, [message]),
        conversationId: state.conversationId ?? message.conversationId,
        isSending: false,
      );
      return null;
    } catch (_) {
      state = state.copyWith(isSending: false);
      return 'Could not send. Check your connection and try again.';
    }
  }

  /// Debounced typing signal — call on every keystroke; auto-clears after 3s
  /// of inactivity so a forgotten field doesn't show "typing" forever.
  void notifyTyping() {
    final convId = state.conversationId;
    if (convId == null) return;
    ref.read(socketServiceProvider).emitChatTyping(
          toRole: arg.peerRole,
          toId: arg.peerId,
          conversationId: convId,
          typing: true,
        );
    _typingResetTimer?.cancel();
    _typingResetTimer = Timer(const Duration(seconds: 3), () {
      ref.read(socketServiceProvider).emitChatTyping(
            toRole: arg.peerRole,
            toId: arg.peerId,
            conversationId: convId,
            typing: false,
          );
    });
  }
}

/// The signed-in user's id, so message bubbles can tell "mine" from "theirs".
final currentUserIdProvider = Provider<String?>((ref) {
  return ref.watch(authViewModelProvider).value?.id;
});
