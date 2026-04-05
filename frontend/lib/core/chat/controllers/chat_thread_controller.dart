import 'dart:async';
import 'dart:convert';

import 'package:fieldpulse/core/chat/data/chat_repository.dart';
import 'package:fieldpulse/core/chat/models/chat_models.dart';
import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Shared ViewModel for the chat thread (same protocol for managers and technicians).
class ChatThreadController extends BaseController {
  ChatThreadController({
    required ChatRepository repository,
    required this.conversation,
    required this.myId,
  }) : _repo = repository;

  final ChatRepository _repo;
  final Conversation conversation;
  final int myId;

  final inputCtrl = TextEditingController();
  final scrollCtrl = ScrollController();
  final inputFocus = FocusNode();

  final messages = <ChatMessage>[].obs;
  final loadingHistory = true.obs;
  final sending = false.obs;
  final wsConnected = false.obs;

  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _socketSub;

  int get conversationId => conversation.id;

  String get otherParticipantName => conversation.otherParticipantName(myId);

  String get otherParticipantInitials =>
      conversation.otherParticipantInitials(myId);

  @override
  void onInit() {
    super.onInit();
    _loadHistory();
    _connectWs();
  }

  @override
  void onClose() {
    unawaited(_socketSub?.cancel());
    _socket?.sink.close();
    inputFocus.unfocus();
    // Navigator can complete the push Future before the thread route's TextField
    // is fully unmounted; disposing here races the IME overlay and triggers
    // "TextEditingController used after being disposed" / duplicate Overlay keys.
    final ic = inputCtrl;
    final sc = scrollCtrl;
    final fn = inputFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ic.dispose();
      sc.dispose();
      fn.dispose();
    });
    super.onClose();
  }

  Future<void> _loadHistory() async {
    loadingHistory.value = true;
    final res = await _repo.listMessages(conversationId);
    res.fold(
      (f) {
        loadingHistory.value = false;
        final ctx = Get.context;
        if (ctx != null) AppToast.error(ctx, f.message);
      },
      (msgs) {
        messages.assignAll(msgs);
        loadingHistory.value = false;
        _scrollToNewest();
      },
    );
  }

  Future<void> _connectWs() async {
    final channel = await _repo.openChatSocket(conversationId);
    if (channel == null) return;
    _socket = channel;
    wsConnected.value = true;

    _socketSub = channel.stream.listen(
      (raw) {
        try {
          final data = jsonDecode(raw as String) as Map<String, dynamic>;
          if (data['type'] == 'chat_message') {
            final msg = ChatMessage.fromWsPayload(
              data['message'] as Map<String, dynamic>,
            );
            messages.add(msg);
            _scrollToNewest();
          }
        } catch (_) {}
      },
      onDone: () => wsConnected.value = false,
      onError: (_) => wsConnected.value = false,
    );
  }

  Future<void> sendMessage() async {
    final text = inputCtrl.text.trim();
    if (text.isEmpty) return;
    inputCtrl.clear();

    if (wsConnected.value && _socket != null) {
      _repo.sendWsMessage(_socket!, text);
      return;
    }

    sending.value = true;
    final res = await _repo.sendMessage(conversationId, text);
    sending.value = false;
    res.fold(
      (f) {
        final ctx = Get.context;
        if (ctx != null) AppToast.error(ctx, f.message);
      },
      (msg) {
        messages.add(msg);
        _scrollToNewest();
      },
    );
  }

  /// Keeps the viewport pinned to the newest messages (top of the list).
  void _scrollToNewest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollCtrl.hasClients) {
        scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  static bool sameCalendarDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }
}
