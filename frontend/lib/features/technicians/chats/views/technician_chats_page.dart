import 'package:fieldpulse/core/chat/widgets/conversation_list_tile.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/technicians/chats/controllers/technician_chats_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

class TechnicianChatsPage extends StatelessWidget {
  const TechnicianChatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<TechnicianChatsController>(
      builder: (controller) {
        return Scaffold(
          backgroundColor: AppPallete.scaffoldBg,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => controller.startNewChat(context),
            backgroundColor: AppPallete.softjade,
            foregroundColor: AppPallete.cypress,
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            label: Text(
              'Start chat',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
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
          body: RefreshIndicator(
            color: AppPallete.cypress,
            onRefresh: controller.loadConversations,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (controller.loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child:
                          CircularProgressIndicator(color: AppPallete.cypress),
                    ),
                  )
                else if (controller.listError != null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            controller.listError!,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              color: AppPallete.greyColor,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: controller.loadConversations,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (controller.conversations.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: _TechnicianEmptyChats(),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final conv = controller.conversations[index];
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (index > 0)
                              const Divider(height: 1, indent: 72),
                            ConversationListTile(
                              conversation: conv,
                              myId: controller.myId,
                              onTap: () async {
                                await controller.openThread(context, conv);
                                if (context.mounted) {
                                  await controller.loadConversations();
                                }
                              },
                            ),
                          ],
                        );
                      },
                      childCount: controller.conversations.length,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TechnicianEmptyChats extends StatelessWidget {
  const _TechnicianEmptyChats();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: 56,
            color: AppPallete.fieldpulseGrey,
          ),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              'Tap Start chat to message a manager or another technician.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: AppPallete.greyColor,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
