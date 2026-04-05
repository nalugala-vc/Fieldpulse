import 'package:fieldpulse/core/chat/data/chat_repository.dart';
import 'package:fieldpulse/core/chat/models/chat_models.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Opens a bottom sheet to pick someone, creates (or reuses) a DM, then calls [onConversationReady].
String _initialLetter(String label) {
  final t = label.trim();
  if (t.isEmpty) return '?';
  return t[0].toUpperCase();
}

Future<void> showStartChatPicker(
  BuildContext context, {
  required ChatRepository repository,
  required Future<void> Function(Conversation conv) onConversationReady,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppPallete.scaffoldBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) => StartChatUserSheet(
      repository: repository,
      onConversationReady: (conv) async {
        Navigator.of(sheetContext).pop();
        await onConversationReady(conv);
      },
    ),
  );
}

class StartChatUserSheet extends StatefulWidget {
  const StartChatUserSheet({
    super.key,
    required this.repository,
    required this.onConversationReady,
  });

  final ChatRepository repository;
  final Future<void> Function(Conversation conv) onConversationReady;

  @override
  State<StartChatUserSheet> createState() => _StartChatUserSheetState();
}

class _StartChatUserSheetState extends State<StartChatUserSheet> {
  final _search = TextEditingController();

  List<ChatDirectoryUser> _all = [];
  bool _loading = true;
  String? _loadError;
  int? _creatingForId;
  /// `null` = everyone, else filter directory by app role.
  String? _roleFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final res = await widget.repository.listChatDirectory();
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
        _loading = false;
        _loadError = f.message;
      }),
      (list) => setState(() {
        _loading = false;
        _all = list;
      }),
    );
  }

  List<ChatDirectoryUser> get _filtered {
    Iterable<ChatDirectoryUser> rows = _all;
    if (_roleFilter == 'manager') {
      rows = rows.where((u) => u.isManager);
    } else if (_roleFilter == 'technician') {
      rows = rows.where((u) => u.isTechnician);
    }
    var list = rows.toList();
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((u) {
        final name = u.displayLabel.toLowerCase();
        final email = u.email.toLowerCase();
        return name.contains(q) || email.contains(q);
      }).toList();
    }
    return list;
  }

  Future<void> _select(ChatDirectoryUser u) async {
    setState(() => _creatingForId = u.id);
    final res = await widget.repository.createConversation(u.id);
    if (!mounted) return;
    setState(() => _creatingForId = null);
    await res.fold(
      (f) async {
        AppToast.error(context, f.message);
      },
      (conv) async {
        await widget.onConversationReady(conv);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final h = MediaQuery.sizeOf(context).height * 0.78;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: h,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppPallete.fieldpulseGrey,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'Start a conversation',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.cypress,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Message a manager or another technician.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppPallete.greyColor,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SegmentedButton<String>(
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppPallete.softjade,
                  foregroundColor: AppPallete.greyColor,
                  selectedForegroundColor: AppPallete.cypress,
                ),
                segments: [
                  ButtonSegment<String>(
                    value: 'all',
                    label: Text(
                      'Everyone',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  ButtonSegment<String>(
                    value: 'manager',
                    label: Text(
                      'Managers',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  ButtonSegment<String>(
                    value: 'technician',
                    label: Text(
                      'Technicians',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                selected: {_roleFilter ?? 'all'},
                onSelectionChanged: (next) {
                  if (next.isEmpty) return;
                  final v = next.first;
                  setState(() {
                    if (v == 'all') {
                      _roleFilter = null;
                    } else {
                      _roleFilter = v;
                    }
                  });
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search by name or email',
                  hintStyle: GoogleFonts.plusJakartaSans(
                    color: AppPallete.greyColor,
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppPallete.cypress,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppPallete.cypress),
      );
    }
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(color: AppPallete.greyColor),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (_all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No teammates found yet.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(color: AppPallete.greyColor),
          ),
        ),
      );
    }
    final rows = _filtered;
    if (rows.isEmpty) {
      return Center(
        child: Text(
          'No matches',
          style: GoogleFonts.plusJakartaSans(color: AppPallete.greyColor),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final u = rows[i];
        final busy = _creatingForId == u.id;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: AppPallete.softjade.withValues(alpha: 0.5),
            foregroundColor: AppPallete.cypress,
            child: Text(_initialLetter(u.displayLabel)),
          ),
          title: Text(
            u.displayLabel,
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w600,
              color: AppPallete.cypress,
            ),
          ),
          subtitle: Text(
            '${u.roleLabel} · ${u.email}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppPallete.greyColor,
            ),
          ),
          trailing: busy
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppPallete.cypress,
                  ),
                )
              : const Icon(Icons.chevron_right_rounded, color: AppPallete.cypress),
          onTap: busy ? null : () => _select(u),
        );
      },
    );
  }
}
