import 'package:fieldpulse/core/chat/controllers/chat_thread_controller.dart';
import 'package:fieldpulse/core/chat/widgets/chat_composer_bar.dart';
import 'package:fieldpulse/core/chat/widgets/chat_date_divider.dart';
import 'package:fieldpulse/core/chat/widgets/chat_message_bubble.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared thread UI for managers and technicians (View in MVVM).
class ChatThreadScreen extends StatelessWidget {
  const ChatThreadScreen({super.key, required this.controllerTag});

  final String controllerTag;

  @override
  Widget build(BuildContext context) {
    final c = Get.find<ChatThreadController>(tag: controllerTag);

    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppPallete.scaffoldBg,
        title: Obx(
          () => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.otherParticipantName,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: AppPallete.cypress,
                ),
              ),
              Text(
                c.wsConnected.value ? 'Online' : 'Connecting…',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: c.wsConnected.value
                      ? Colors.green.shade600
                      : AppPallete.greyColor,
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Obx(() {
              if (c.loadingHistory.value) {
                return const Center(
                  child: CircularProgressIndicator(color: AppPallete.cypress),
                );
              }
              if (c.messages.isEmpty) {
                return Center(
                  child: Text(
                    'No messages yet.\nSay hello!',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: AppPallete.greyColor,
                      fontSize: 15,
                    ),
                  ),
                );
              }
              return ListView.builder(
                controller: c.scrollCtrl,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: c.messages.length,
                itemBuilder: (_, i) {
                  final msg = c.messages[i];
                  final showDate = i == 0 ||
                      !ChatThreadController.sameCalendarDay(
                        c.messages[i - 1].createdAt,
                        msg.createdAt,
                      );
                  return Column(
                    children: [
                      if (showDate) ChatDateDivider(date: msg.createdAt),
                      ChatMessageBubble(message: msg),
                    ],
                  );
                },
              );
            }),
          ),
          Obx(
            () => ChatComposerBar(
              controller: c.inputCtrl,
              sending: c.sending.value,
              onSend: c.sendMessage,
            ),
          ),
        ],
      ),
    );
  }
}
