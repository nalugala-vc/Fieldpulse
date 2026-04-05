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
          body: controller.loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppPallete.cypress),
                )
              : controller.listError != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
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
                  : controller.conversations.isEmpty
                      ? _TechnicianEmptyChats()
                      : RefreshIndicator(
                          color: AppPallete.cypress,
                          onRefresh: controller.loadConversations,
                          child: ListView.separated(
                            itemCount: controller.conversations.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, indent: 72),
                            itemBuilder: (_, i) {
                              final conv = controller.conversations[i];
                              return ConversationListTile(
                                conversation: conv,
                                myId: controller.myId,
                                onTap: () async {
                                  await controller.openThread(context, conv);
                                  if (context.mounted) {
                                    await controller.loadConversations();
                                  }
                                },
                              );
                            },
                          ),
                        ),
        );
      },
    );
  }
}

class _TechnicianEmptyChats extends StatelessWidget {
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
              'Your manager will start a chat with you here.',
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
