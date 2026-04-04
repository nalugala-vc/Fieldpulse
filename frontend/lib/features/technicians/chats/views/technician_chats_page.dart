import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/chat/data/chat_repository.dart';
import 'package:fieldpulse/features/chat/models/chat_models.dart';
import 'package:fieldpulse/features/technicians/chats/views/chat_thread_page.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class TechnicianChatsPage extends StatefulWidget {
  const TechnicianChatsPage({super.key});

  @override
  State<TechnicianChatsPage> createState() => _TechnicianChatsPageState();
}

class _TechnicianChatsPageState extends State<TechnicianChatsPage> {
  final _repo = getIt<ChatRepository>();
  final _session = getIt<SessionStore>();

  List<Conversation> _conversations = [];
  bool _loading = true;

  int get _myId => _session.currentUser?.id ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _repo.listConversations();
    if (!mounted) return;
    res.fold(
      (f) {
        setState(() => _loading = false);
        AppToast.error(context, f.message);
      },
      (list) => setState(() {
        _conversations = list;
        _loading = false;
      }),
    );
  }

  Future<void> _openThread(Conversation conv) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatThreadPage(
          conversation: conv,
          myId: _myId,
        ),
      ),
    );
    // Refresh unread counts on return
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppPallete.scaffoldBg,
        title: Text(
          'Chats',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: AppPallete.cypress,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppPallete.cypress))
          : _conversations.isEmpty
              ? _buildEmpty()
              : RefreshIndicator(
                  color: AppPallete.cypress,
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _conversations.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 72),
                    itemBuilder: (_, i) =>
                        _ConversationTile(
                          conversation: _conversations[i],
                          myId: _myId,
                          onTap: () => _openThread(_conversations[i]),
                        ),
                  ),
                ),
    );
  }

  Widget _buildEmpty() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline_rounded,
                size: 56, color: AppPallete.fieldpulseGrey),
            const SizedBox(height: 16),
            Text(
              'No conversations yet',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppPallete.greyColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your manager will start a chat with you here.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: AppPallete.greyColor,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.myId,
    required this.onTap,
  });

  final Conversation conversation;
  final int myId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final last = conversation.lastMessage;
    final unread = conversation.unreadCount;
    final name = conversation.otherParticipantName(myId);
    final initials = _initials(name);
    final time = last != null ? _formatTime(last.createdAt) : '';

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: AppPallete.softjade,
        child: Text(
          initials,
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppPallete.cypress,
          ),
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: GoogleFonts.plusJakartaSans(
                fontWeight:
                    unread > 0 ? FontWeight.w700 : FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          if (time.isNotEmpty)
            Text(
              time,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: unread > 0
                    ? AppPallete.cypress
                    : AppPallete.greyColor,
              ),
            ),
        ],
      ),
      subtitle: last != null
          ? Text(
              last.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight:
                    unread > 0 ? FontWeight.w600 : FontWeight.normal,
                color: unread > 0
                    ? AppPallete.black
                    : AppPallete.greyColor,
              ),
            )
          : null,
      trailing: unread > 0
          ? Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                color: AppPallete.cypress,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
          : null,
      onTap: onTap,
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  static String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) return DateFormat.jm().format(dt);
    if (diff.inDays < 7) return DateFormat('EEE').format(dt);
    return DateFormat('MMM d').format(dt);
  }
}
