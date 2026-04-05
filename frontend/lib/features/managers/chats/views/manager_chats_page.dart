import 'package:fieldpulse/core/chat/widgets/chats_inbox_panel.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/managers/chats/controllers/manager_chats_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

class ManagerChatsPage extends StatelessWidget {
  const ManagerChatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ManagerChatsController>(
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
              'Messages',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
          ),
          body: _ManagerChatsBody(controller: controller),
        );
      },
    );
  }
}

class _ManagerChatsBody extends StatelessWidget {
  const _ManagerChatsBody({required this.controller});

  final ManagerChatsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppPallete.cypress),
      );
    }
    if (controller.listError != null) {
      return RefreshIndicator(
        color: AppPallete.cypress,
        onRefresh: controller.loadConversations,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.65,
              child: Center(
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
              ),
            ),
          ],
        ),
      );
    }
    if (controller.conversations.isEmpty) {
      return RefreshIndicator(
        color: AppPallete.cypress,
        onRefresh: controller.loadConversations,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.65,
              child: const _ManagerEmptyChats(),
            ),
          ],
        ),
      );
    }
    return ChatsInboxPanel(
      conversations: controller.conversations,
      myId: controller.myId,
      onRefresh: controller.loadConversations,
      onOpenThread: (ctx, conv) async {
        await controller.openThread(ctx, conv);
        if (ctx.mounted) {
          await controller.loadConversations();
        }
      },
    );
  }
}

class _ManagerEmptyChats extends StatelessWidget {
  const _ManagerEmptyChats();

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
              'Tap Start chat to message managers or technicians.',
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
