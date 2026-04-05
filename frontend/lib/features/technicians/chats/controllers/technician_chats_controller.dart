import 'package:fieldpulse/core/chat/controllers/chat_thread_controller.dart';
import 'package:fieldpulse/core/chat/data/chat_repository.dart';
import 'package:fieldpulse/core/chat/models/chat_models.dart';
import 'package:fieldpulse/core/chat/views/chat_thread_screen.dart';
import 'package:fieldpulse/core/chat/widgets/start_chat_user_sheet.dart';
import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Technician conversation list (MVVM).
class TechnicianChatsController extends BaseController {
  TechnicianChatsController({
    required ChatRepository chatRepository,
    required SessionStore sessionStore,
  })  : _repo = chatRepository,
        _session = sessionStore;

  final ChatRepository _repo;
  final SessionStore _session;

  List<Conversation> conversations = [];
  String? listError;
  bool loading = true;

  int get myId => _session.currentUser?.id ?? 0;

  @override
  void onReady() {
    super.onReady();
    loadConversations();
  }

  Future<void> loadConversations() async {
    setBusy(true);
    loading = true;
    listError = null;
    update();
    final res = await _repo.listConversations();
    res.fold(
      (f) {
        listError = f.message;
        loading = false;
        setBusy(false);
        update();
      },
      (list) {
        final sorted = List<Conversation>.from(list)
          ..sort((a, b) {
            final ta = a.lastMessage?.createdAt ?? a.updatedAt;
            final tb = b.lastMessage?.createdAt ?? b.updatedAt;
            return tb.compareTo(ta);
          });
        conversations = sorted;
        loading = false;
        setBusy(false);
        update();
      },
    );
  }

  Future<void> startNewChat(BuildContext context) async {
    await showStartChatPicker(
      context,
      repository: _repo,
      onConversationReady: (conv) async {
        await openThread(context, conv);
        await loadConversations();
      },
    );
  }

  /// Opens a thread after FCM / notification deep-link (refreshes list if needed).
  Future<void> openConversationById(BuildContext context, int conversationId) async {
    Conversation? found = _conversationById(conversationId);
    if (found == null) {
      await loadConversations();
      found = _conversationById(conversationId);
    }
    if (!context.mounted) return;
    if (found != null) {
      await openThread(context, found);
      await loadConversations();
    } else {
      AppToast.error(
        context,
        'Pull down on Chats to refresh, then try opening the chat from the list.',
        title: 'Could not open chat',
      );
    }
  }

  Conversation? _conversationById(int id) {
    for (final c in conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> openThread(BuildContext context, Conversation conv) async {
    final tag = 'chat_thread_${conv.id}';
    Get.put(
      ChatThreadController(
        repository: _repo,
        conversation: conv,
        myId: myId,
      ),
      tag: tag,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChatThreadScreen(controllerTag: tag),
      ),
    );
    Get.delete<ChatThreadController>(tag: tag);
  }
}
