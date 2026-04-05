import 'package:fieldpulse/core/chat/controllers/chat_thread_controller.dart';
import 'package:fieldpulse/core/chat/data/chat_repository.dart';
import 'package:fieldpulse/core/chat/models/chat_models.dart';
import 'package:fieldpulse/core/chat/views/chat_thread_screen.dart';
import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/session/session_store.dart';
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
        conversations = list;
        loading = false;
        setBusy(false);
        update();
      },
    );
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
