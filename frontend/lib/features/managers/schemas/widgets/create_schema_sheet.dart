import 'dart:convert';

import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Minimal “new schema” flow: job type + JSON field definitions until the full builder ships.
class CreateSchemaSheet extends StatefulWidget {
  const CreateSchemaSheet({super.key, required this.catalogRepository});

  final ManagerCatalogRepository catalogRepository;

  static Future<bool?> show(
    BuildContext context, {
    required ManagerCatalogRepository catalogRepository,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => CreateSchemaSheet(catalogRepository: catalogRepository),
    );
  }

  @override
  State<CreateSchemaSheet> createState() => _CreateSchemaSheetState();
}

const _defaultFieldsJson = '''
[
  {
    "key": "work_notes",
    "type": "text_area",
    "label": "Work notes",
    "required": false,
    "max_length": 2000
  }
]''';

class _CreateSchemaSheetState extends State<CreateSchemaSheet> {
  final _jobType = TextEditingController();
  final _fieldsJson = TextEditingController(text: _defaultFieldsJson);
  bool _saving = false;
  String? _parseError;

  @override
  void dispose() {
    _jobType.dispose();
    _fieldsJson.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final jt = _jobType.text.trim();
    if (jt.isEmpty) {
      setState(() => _parseError = 'Enter a job type.');
      return;
    }
    List<dynamic> raw;
    try {
      raw = jsonDecode(_fieldsJson.text) as List<dynamic>;
    } catch (e) {
      setState(() => _parseError = 'Invalid JSON: $e');
      return;
    }
    final fields = <Map<String, dynamic>>[];
    for (final e in raw) {
      if (e is Map<String, dynamic>) {
        fields.add(e);
      } else if (e is Map) {
        fields.add(Map<String, dynamic>.from(e));
      } else {
        setState(() => _parseError = 'Each field must be a JSON object.');
        return;
      }
    }
    setState(() {
      _parseError = null;
      _saving = true;
    });
    final res = await widget.catalogRepository.createChecklistSchema(
      jobType: jt,
      fields: fields,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    res.fold(
      (f) => setState(() {
            _parseError = f.message;
          }),
      (_) {
        Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppPallete.fieldpulseGrey,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'New checklist schema',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Creates the next version number for this job type. '
              'Fields are JSON (array of objects) until the visual builder is ready.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                height: 1.35,
                color: AppPallete.greyColor,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _jobType,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Job type',
                hintText: 'e.g. HVAC service',
                labelStyle: GoogleFonts.plusJakartaSans(
                  color: AppPallete.greyColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                color: AppPallete.cypress,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () =>
                    setState(() => _fieldsJson.text = _defaultFieldsJson),
                child: Text(
                  'Reset fields to sample',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w600,
                    color: AppPallete.cypress,
                  ),
                ),
              ),
            ),
            TextField(
              controller: _fieldsJson,
              maxLines: 12,
              decoration: InputDecoration(
                alignLabelWithHint: true,
                labelText: 'Fields (JSON array)',
                hintText: '[{ "key": "...", "type": "...", ... }]',
                labelStyle: GoogleFonts.plusJakartaSans(
                  color: AppPallete.greyColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                height: 1.4,
                color: AppPallete.cypress,
              ),
            ),
            if (_parseError != null) ...[
              const SizedBox(height: 12),
              Text(
                _parseError!,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppPallete.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPallete.cypress,
                      foregroundColor: Colors.white,
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Create',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
