import 'package:fieldpulse/core/chat/models/chat_models.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class ConversationListTile extends StatelessWidget {
  const ConversationListTile({
    super.key,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          if (time.isNotEmpty)
            Text(
              time,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: unread > 0 ? AppPallete.cypress : AppPallete.greyColor,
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
                fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.normal,
                color: unread > 0 ? AppPallete.black : AppPallete.greyColor,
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
    final local = dt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) return DateFormat.jm().format(local);
    if (diff.inDays < 7) return DateFormat('EEE').format(local);
    return DateFormat('MMM d').format(local);
  }
}
