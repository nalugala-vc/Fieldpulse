import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/features/managers/schemas/models/checklist_field_editor_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bottom sheet: pick type, label, required, and type-specific options.
class AddSchemaFieldSheet extends StatefulWidget {
  const AddSchemaFieldSheet({super.key, this.initial});

  final ChecklistFieldEditorModel? initial;

  static Future<ChecklistFieldEditorModel?> show(
    BuildContext context, {
    ChecklistFieldEditorModel? initial,
  }) {
    return showModalBottomSheet<ChecklistFieldEditorModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => AddSchemaFieldSheet(initial: initial),
    );
  }

  @override
  State<AddSchemaFieldSheet> createState() => _AddSchemaFieldSheetState();
}

class _AddSchemaFieldSheetState extends State<AddSchemaFieldSheet> {
  late String _type;
  late final TextEditingController _key;
  late final TextEditingController _label;
  late bool _required;
  String? _textValidation;
  late final TextEditingController _maxLength;
  late final TextEditingController _min;
  late final TextEditingController _max;
  late final TextEditingController _options;
  late final TextEditingController _maxPhotos;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _type = i?.type ?? ChecklistFieldEditorModel.apiTypes.first;
    _key = TextEditingController(text: i?.key ?? '');
    _label = TextEditingController(text: i?.label ?? '');
    _required = i?.required ?? false;
    _textValidation = i?.validation;
    _maxLength =
        TextEditingController(text: i?.maxLength?.toString() ?? '');
    _min = TextEditingController(
      text: i?.min != null ? _stripTrailingZero(i!.min!) : '',
    );
    _max = TextEditingController(
      text: i?.max != null ? _stripTrailingZero(i!.max!) : '',
    );
    _options = TextEditingController(text: i?.options.join('\n') ?? '');
    _maxPhotos =
        TextEditingController(text: i?.maxPhotos?.toString() ?? '3');
  }

  static String _stripTrailingZero(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toString();
  }

  @override
  void dispose() {
    _key.dispose();
    _label.dispose();
    _maxLength.dispose();
    _min.dispose();
    _max.dispose();
    _options.dispose();
    _maxPhotos.dispose();
    super.dispose();
  }

  void _save() {
    final label = _label.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a label.')),
      );
      return;
    }
    var key = _key.text.trim();
    if (key.isEmpty) {
      key = label
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
      if (key.isEmpty) key = 'field_${DateTime.now().millisecondsSinceEpoch}';
    }

    int? maxLen = int.tryParse(_maxLength.text.trim());
    double? minN = double.tryParse(_min.text.trim());
    double? maxN = double.tryParse(_max.text.trim());
    final opts = _options.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    int? maxPh = int.tryParse(_maxPhotos.text.trim());

    final model = ChecklistFieldEditorModel(
      uid: widget.initial?.uid,
      key: key,
      type: _type,
      label: label,
      required: _required,
      validation: _type == 'text' ? _textValidation : null,
      maxLength: _type == 'text_area' ? maxLen : null,
      min: _type == 'number' ? minN : null,
      max: _type == 'number' ? maxN : null,
      options: (_type == 'select' || _type == 'multi_select') ? opts : [],
      maxPhotos: _type == 'photo' ? maxPh : null,
    );
    Navigator.of(context).pop(model);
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
              widget.initial == null ? 'Add field' : 'Edit field',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: InputDecoration(
                labelText: 'Field type',
                labelStyle: GoogleFonts.plusJakartaSans(
                  color: AppPallete.greyColor,
                ),
              ),
              items: ChecklistFieldEditorModel.apiTypes
                  .map(
                    (t) => DropdownMenuItem(
                      value: t,
                      child: Text(ChecklistFieldEditorModel.labelForType(t)),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _type = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _label,
              decoration: InputDecoration(
                labelText: 'Label',
                labelStyle: GoogleFonts.plusJakartaSans(
                  color: AppPallete.greyColor,
                ),
              ),
              style: GoogleFonts.plusJakartaSans(color: AppPallete.cypress),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _key,
              decoration: InputDecoration(
                labelText: 'Key (API id)',
                hintText: 'Auto from label if empty',
                labelStyle: GoogleFonts.plusJakartaSans(
                  color: AppPallete.greyColor,
                ),
              ),
              style: GoogleFonts.plusJakartaSans(color: AppPallete.cypress),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Required',
                style: GoogleFonts.plusJakartaSans(color: AppPallete.cypress),
              ),
              value: _required,
              activeColor: AppPallete.cypress,
              onChanged: (v) => setState(() => _required = v),
            ),
            if (_type == 'text') ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                value: _textValidation,
                decoration: InputDecoration(
                  labelText: 'Validation (optional)',
                  labelStyle: GoogleFonts.plusJakartaSans(
                    color: AppPallete.greyColor,
                  ),
                ),
                items: const [
                  DropdownMenuItem<String?>(value: null, child: Text('None')),
                  DropdownMenuItem<String?>(
                    value: 'email',
                    child: Text('Email'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'phone',
                    child: Text('Phone'),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'numeric',
                    child: Text('Numeric'),
                  ),
                ],
                onChanged: (v) => setState(() => _textValidation = v),
              ),
            ],
            if (_type == 'text_area') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _maxLength,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Max length',
                  labelStyle: GoogleFonts.plusJakartaSans(
                    color: AppPallete.greyColor,
                  ),
                ),
              ),
            ],
            if (_type == 'number') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _min,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Min',
                        labelStyle: GoogleFonts.plusJakartaSans(
                          color: AppPallete.greyColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _max,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Max',
                        labelStyle: GoogleFonts.plusJakartaSans(
                          color: AppPallete.greyColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_type == 'select' || _type == 'multi_select') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _options,
                maxLines: 5,
                decoration: InputDecoration(
                  alignLabelWithHint: true,
                  labelText: 'Options (one per line)',
                  labelStyle: GoogleFonts.plusJakartaSans(
                    color: AppPallete.greyColor,
                  ),
                ),
              ),
            ],
            if (_type == 'photo') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _maxPhotos,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Max photos',
                  labelStyle: GoogleFonts.plusJakartaSans(
                    color: AppPallete.greyColor,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              style: AppTheme.primaryCtaElevatedFullWidth,
              onPressed: _save,
              child: Text(
                'Done',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  color: AppPallete.cypress,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
