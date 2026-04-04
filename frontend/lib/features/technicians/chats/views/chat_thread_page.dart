import 'dart:async';
import 'dart:convert';

import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/chat/data/chat_repository.dart';
import 'package:fieldpulse/features/chat/models/chat_models.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Real-time chat thread using WebSocket + REST fallback.
class ChatThreadPage extends StatefulWidget {
  const ChatThreadPage({
    super.key,
    required this.conversation,
    required this.myId,
  });

  final Conversation conversation;
  final int myId;

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  final _repo = getIt<ChatRepository>();
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  List<ChatMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;

  WebSocketChannel? _socket;
  StreamSubscription? _socketSub;
  bool _wsConnected = false;

  int get _convId => widget.conversation.id;
  String get _otherName =>
      widget.conversation.otherParticipantName(widget.myId);

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _connectWs();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _socketSub?.cancel();
    _socket?.sink.close();
    super.dispose();
  }

  // ── Data ───────────────────────────────────────────────────────────────────

  Future<void> _loadHistory() async {
    setState(() => _loading = true);
    final res = await _repo.listMessages(_convId);
    if (!mounted) return;
    res.fold(
      (f) {
        setState(() => _loading = false);
        AppToast.error(context, f.message);
      },
      (msgs) {
        setState(() {
          _messages = msgs;
          _loading = false;
        });
        _scrollToBottom();
      },
    );
  }

  Future<void> _connectWs() async {
    final channel = await _repo.openChatSocket(_convId);
    if (channel == null || !mounted) return;
    _socket = channel;
    setState(() => _wsConnected = true);

    _socketSub = channel.stream.listen(
      (raw) {
        if (!mounted) return;
        try {
          final data = jsonDecode(raw as String) as Map<String, dynamic>;
          if (data['type'] == 'chat_message') {
            final msg = ChatMessage.fromWsPayload(
              data['message'] as Map<String, dynamic>,
            );
            setState(() => _messages.add(msg));
            _scrollToBottom();
          }
        } catch (_) {}
      },
      onDone: () => setState(() => _wsConnected = false),
      onError: (_) => setState(() => _wsConnected = false),
    );
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();

    if (_wsConnected && _socket != null) {
      // Send via WebSocket — the server will broadcast back including to us
      _repo.sendWsMessage(_socket!, text);
    } else {
      // Fallback: HTTP REST
      setState(() => _sending = true);
      final res = await _repo.sendMessage(_convId, text);
      if (!mounted) return;
      setState(() => _sending = false);
      res.fold(
        (f) => AppToast.error(context, f.message),
        (msg) {
          setState(() => _messages.add(msg));
          _scrollToBottom();
        },
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppPallete.scaffoldBg,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _otherName,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: AppPallete.cypress,
              ),
            ),
            Text(
              _wsConnected ? 'Online' : 'Connecting…',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: _wsConnected
                    ? Colors.green.shade600
                    : AppPallete.greyColor,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppPallete.cypress))
                : _messages.isEmpty
                    ? Center(
                        child: Text(
                          'No messages yet.\nSay hello!',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            color: AppPallete.greyColor,
                            fontSize: 15,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) {
                          final msg = _messages[i];
                          final showDate = i == 0 ||
                              !_sameDay(
                                  _messages[i - 1].createdAt, msg.createdAt);
                          return Column(
                            children: [
                              if (showDate) _DateDivider(msg.createdAt),
                              _MessageBubble(message: msg),
                            ],
                          );
                        },
                      ),
          ),
          _InputBar(
            controller: _inputCtrl,
            sending: _sending,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

// ── Message bubble ────────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        decoration: BoxDecoration(
          color: isMine ? AppPallete.cypress : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMine ? 16 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMine)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  message.senderName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppPallete.cypress,
                  ),
                ),
              ),
            Text(
              message.content,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: isMine ? Colors.white : AppPallete.black,
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                DateFormat.jm().format(message.createdAt),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  color: isMine
                      ? Colors.white60
                      : AppPallete.greyColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Date divider ──────────────────────────────────────────────────────────────

class _DateDivider extends StatelessWidget {
  const _DateDivider(this.date);
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final label = _label(date);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppPallete.greyColor,
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }

  static String _label(DateTime d) {
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return 'Today';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (d.year == yesterday.year &&
        d.month == yesterday.month &&
        d.day == yesterday.day) {
      return 'Yesterday';
    }
    return DateFormat('MMM d, yyyy').format(d);
  }
}

// ── Input bar ─────────────────────────────────────────────────────────────────

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              maxLines: 4,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Type a message…',
                hintStyle: GoogleFonts.plusJakartaSans(
                    color: AppPallete.greyColor, fontSize: 14),
                filled: true,
                fillColor: AppPallete.cloudwhite,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
              style:
                  GoogleFonts.plusJakartaSans(fontSize: 14),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: sending ? null : onSend,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppPallete.cypress,
                shape: BoxShape.circle,
              ),
              child: sending
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.send_rounded,
                      color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
