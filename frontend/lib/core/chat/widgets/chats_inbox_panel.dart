import 'package:fieldpulse/core/chat/models/chat_models.dart';
import 'package:fieldpulse/core/chat/widgets/conversation_list_tile.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';

/// Bordered card-style list of conversations for manager/technician chat tabs.
class ChatsInboxPanel extends StatelessWidget {
  const ChatsInboxPanel({
    super.key,
    required this.conversations,
    required this.myId,
    required this.onRefresh,
    required this.onOpenThread,
    this.bottomInset = 88,
  });

  final List<Conversation> conversations;
  final int myId;
  final Future<void> Function() onRefresh;
  final Future<void> Function(BuildContext context, Conversation conv)
      onOpenThread;
  /// Bottom padding so content clears the FAB (extended FAB ~72 + margin).
  final double bottomInset;

  static final Color _listDivider =
      AppPallete.fieldpulseGrey.withValues(alpha: 0.35);

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppPallete.cypress,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset),
        children: [
          Material(
            color: AppPallete.cloudwhite,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: AppPallete.fieldpulseGrey.withValues(alpha: 0.55),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: conversations.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                indent: 72,
                color: _listDivider,
              ),
              itemBuilder: (context, index) {
                final conv = conversations[index];
                return ConversationListTile(
                  conversation: conv,
                  myId: myId,
                  onTap: () => onOpenThread(context, conv),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
