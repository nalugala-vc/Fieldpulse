import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';

/// Full-screen-height bottom sheet for assigned technicians to fill the job checklist.
class TechnicianChecklistSheet extends StatefulWidget {
  const TechnicianChecklistSheet({
    super.key,
    required this.jobDetail,
    this.jobsRepository,
  });

  final JobDetail jobDetail;
  final JobsRepository? jobsRepository;

  @override
  State<TechnicianChecklistSheet> createState() => _TechnicianChecklistSheetState();
}

class _TechnicianChecklistSheetState extends State<TechnicianChecklistSheet> {
  late final JobsRepository _jobs = widget.jobsRepository ?? getIt<JobsRepository>();
  final _picker = ImagePicker();

  final Map<String, TextEditingController> _textCtrls = {};
  final Map<String, bool> _checkboxValues = {};
  final Map<String, SignatureController> _signatureCtrls = {};
  final Map<String, List<ChecklistMediaRef>> _mediaByField = {};
  final Map<String, String?> _selectValue = {};
  final Map<String, Set<String>> _multiSelected = {};
  final Map<String, DateTime?> _dateTimeValue = {};

  bool _busy = false;

  JobSummary get _j => widget.jobDetail.summary;
  ChecklistSchemaRef get _schema => widget.jobDetail.checklistSchema!;

  @override
  void initState() {
    super.initState();
    final existing = widget.jobDetail.checklistResponse;
    final values = existing?.fieldValues ?? {};

    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      final key = m['key']?.toString() ?? '';
      if (key.isEmpty) continue;
      final type = m['type']?.toString() ?? 'text';

      switch (type) {
        case 'text':
        case 'text_area':
          _textCtrls[key] = TextEditingController(
            text: values[key]?.toString() ?? '',
          );
          break;
        case 'number':
          final v = values[key];
          _textCtrls[key] = TextEditingController(
            text: v == null ? '' : (v is num ? _stripNumString(v) : v.toString()),
          );
          break;
        case 'select':
          final opts = _optionsFor(m);
          final raw = values[key]?.toString();
          _selectValue[key] =
              raw != null && opts.contains(raw) ? raw : null;
          break;
        case 'multi_select':
          final opts = _optionsFor(m).toSet();
          final chosen = <String>{};
          final raw = values[key];
          if (raw is List) {
            for (final e in raw) {
              final s = e.toString();
              if (opts.contains(s)) chosen.add(s);
            }
          }
          _multiSelected[key] = chosen;
          break;
        case 'date_time':
          final s = values[key]?.toString();
          _dateTimeValue[key] =
              (s != null && s.isNotEmpty) ? DateTime.tryParse(s) : null;
          break;
        case 'checkbox':
          final v = values[key];
          _checkboxValues[key] = v == true || v == 'true' || v == '1';
          break;
        case 'signature':
          _signatureCtrls[key] = SignatureController(
            penStrokeWidth: 2,
            penColor: Colors.black87,
            exportBackgroundColor: Colors.white,
          );
          break;
        case 'photo':
          break;
        default:
          _textCtrls[key] = TextEditingController(
            text: values[key]?.toString() ?? '',
          );
      }
    }

    if (existing != null) {
      for (final m in existing.mediaUploads) {
        _mediaByField.putIfAbsent(m.fieldKey, () => []).add(m);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    for (final c in _signatureCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  int _maxPhotosFor(Map<String, dynamic> m) {
    final n = m['max_photos'];
    var v = n is int ? n : (int.tryParse('$n') ?? 4);
    if (v < 1) v = 1;
    if (v > 20) v = 20;
    return v;
  }

  int? _maxLengthFor(Map<String, dynamic> m) {
    final n = m['max_length'];
    if (n is int) return n;
    return int.tryParse('$n');
  }

  List<String> _optionsFor(Map<String, dynamic> m) {
    final o = m['options'];
    if (o is! List) return [];
    return o.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
  }

  double? _minDouble(Map<String, dynamic> m) {
    final v = m['min'];
    if (v is num) return v.toDouble();
    return double.tryParse('$v');
  }

  double? _maxDouble(Map<String, dynamic> m) {
    final v = m['max'];
    if (v is num) return v.toDouble();
    return double.tryParse('$v');
  }

  String _stripNumString(num v) {
    final x = v.toDouble();
    if (x == x.roundToDouble()) return x.round().toString();
    return x.toString();
  }

  String? _numberHint(Map<String, dynamic> m) {
    final minV = _minDouble(m);
    final maxV = _maxDouble(m);
    if (minV != null && maxV != null) {
      return 'Between $minV and $maxV';
    }
    if (minV != null) return 'Min $minV';
    if (maxV != null) return 'Max $maxV';
    return null;
  }

  Future<void> _pickDateTime(String key) async {
    final now = DateTime.now();
    final initial = _dateTimeValue[key] ?? now;
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDate: DateTime(initial.year, initial.month, initial.day),
    );
    if (!mounted || d == null) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || t == null) return;
    setState(() {
      _dateTimeValue[key] = DateTime(
        d.year,
        d.month,
        d.day,
        t.hour,
        t.minute,
      );
    });
  }

  Map<String, dynamic> _collectFieldValues() {
    final out = <String, dynamic>{};
    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      final key = m['key']?.toString() ?? '';
      if (key.isEmpty) continue;
      final type = m['type']?.toString() ?? 'text';
      switch (type) {
        case 'checkbox':
          out[key] = _checkboxValues[key] ?? false;
          break;
        case 'text':
        case 'text_area':
          out[key] = _textCtrls[key]?.text ?? '';
          break;
        case 'number':
          final t = _textCtrls[key]?.text.trim() ?? '';
          if (t.isEmpty) {
            out[key] = '';
          } else {
            final n = double.tryParse(t);
            out[key] = n ?? t;
          }
          break;
        case 'select':
          out[key] = _selectValue[key] ?? '';
          break;
        case 'multi_select':
          out[key] = _multiSelected[key]?.toList() ?? <String>[];
          break;
        case 'date_time':
          final dt = _dateTimeValue[key];
          out[key] = dt == null ? '' : dt.toUtc().toIso8601String();
          break;
        case 'photo':
        case 'signature':
          break;
        default:
          out[key] = _textCtrls[key]?.text ?? '';
      }
    }
    return out;
  }

  String? _validationError() {
    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      if (m['required'] != true) continue;
      final key = m['key']?.toString() ?? '';
      if (key.isEmpty) continue;
      final type = m['type']?.toString() ?? 'text';
      final label = m['label']?.toString() ?? key;

      switch (type) {
        case 'text':
        case 'text_area':
          if ((_textCtrls[key]?.text ?? '').trim().isEmpty) {
            return '$label is required.';
          }
          break;
        case 'number':
          final t = (_textCtrls[key]?.text ?? '').trim();
          if (t.isEmpty) {
            return '$label is required.';
          }
          final n = double.tryParse(t);
          if (n == null) {
            return 'Enter a valid number for $label.';
          }
          final minV = _minDouble(m);
          final maxV = _maxDouble(m);
          if (minV != null && n < minV) {
            return '$label must be at least $minV.';
          }
          if (maxV != null && n > maxV) {
            return '$label must be at most $maxV.';
          }
          break;
        case 'select':
          if (_optionsFor(m).isEmpty && m['required'] == true) {
            return '$label has no choices configured.';
          }
          if ((_selectValue[key] ?? '').isEmpty) {
            return 'Choose an option for $label.';
          }
          break;
        case 'multi_select':
          if (_optionsFor(m).isEmpty && m['required'] == true) {
            return '$label has no choices configured.';
          }
          if ((_multiSelected[key] ?? {}).isEmpty) {
            return 'Select at least one option for $label.';
          }
          break;
        case 'date_time':
          if (_dateTimeValue[key] == null) {
            return '$label is required.';
          }
          break;
        case 'checkbox':
          if (!(_checkboxValues[key] ?? false)) {
            return '$label is required.';
          }
          break;
        case 'photo':
          final maxP = _maxPhotosFor(m);
          final n = _mediaByField[key]?.length ?? 0;
          if (n < 1) {
            return 'Add at least one photo for $label.';
          }
          if (n > maxP) {
            return 'Too many photos for $label (max $maxP).';
          }
          break;
        case 'signature':
          final ctrl = _signatureCtrls[key];
          final hasUpload =
              (_mediaByField[key] ?? []).any((u) => u.mediaType == 'signature');
          if (!hasUpload && (ctrl == null || ctrl.isEmpty)) {
            return '$label signature is required.';
          }
          break;
      }
    }
    return null;
  }

  Future<void> _uploadSignature(String fieldKey) async {
    final ctrl = _signatureCtrls[fieldKey];
    if (ctrl == null || ctrl.isEmpty) {
      AppToast.warning(context, 'Draw a signature first.');
      return;
    }
    setState(() => _busy = true);
    final bytes = await ctrl.toPngBytes();
    if (bytes == null || bytes.isEmpty) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppToast.error(context, 'Could not export signature.');
      return;
    }
    final res = await _jobs.uploadChecklistSignature(
      jobId: _j.id,
      fieldKey: fieldKey,
      bytes: bytes,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold(
      (f) {
        if (!mounted) return;
        AppToast.error(context, f.message);
      },
      (data) {
        if (!mounted) return;
        ctrl.clear();
        final id = data['id'];
        final url = data['url']?.toString() ?? '';
        setState(() {
          _mediaByField.putIfAbsent(fieldKey, () => []).add(
                ChecklistMediaRef(
                  id: id is int ? id : int.tryParse('$id') ?? 0,
                  fieldKey: fieldKey,
                  mediaType: 'signature',
                  url: url,
                  uploadStatus: 'uploaded',
                ),
              );
        });
        AppToast.success(context, 'Signature saved');
      },
    );
  }

  Future<void> _pickPhoto(Map<String, dynamic> field) async {
    final key = field['key']?.toString() ?? '';
    final maxP = _maxPhotosFor(field);
    final current = _mediaByField[key]?.length ?? 0;
    if (current >= maxP) {
      AppToast.warning(
        context,
        'Photo limit reached',
        description: 'Maximum $maxP photo(s) for this field.',
      );
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final xfile = await _picker.pickImage(source: source, imageQuality: 82);
    if (xfile == null) return;

    setState(() => _busy = true);
    final bytes = await xfile.readAsBytes();
    final res = await _jobs.uploadChecklistPhoto(
      jobId: _j.id,
      fieldKey: key,
      bytes: bytes,
      filename: xfile.name,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold(
      (f) {
        if (!mounted) return;
        AppToast.error(context, f.message);
      },
      (data) {
        if (!mounted) return;
        final id = data['id'];
        final url = data['url']?.toString() ?? '';
        setState(() {
          _mediaByField.putIfAbsent(key, () => []).add(
                ChecklistMediaRef(
                  id: id is int ? id : int.tryParse('$id') ?? 0,
                  fieldKey: key,
                  mediaType: 'photo',
                  url: url,
                  uploadStatus: 'uploaded',
                ),
              );
        });
      },
    );
  }

  Future<void> _saveDraft() async {
    setState(() => _busy = true);
    final res = await _jobs.postJobChecklist(
      jobId: _j.id,
      fieldValues: _collectFieldValues(),
      status: 'draft',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold(
      (f) {
        if (!mounted) return;
        AppToast.error(context, f.message);
      },
      (_) {
        if (!mounted) return;
        AppToast.success(context, 'Draft saved');
        Navigator.of(context).pop(false);
      },
    );
  }

  Future<void> _submit() async {
    final err = _validationError();
    if (err != null) {
      AppToast.warning(
        context,
        'Checklist incomplete',
        description: err,
      );
      return;
    }

    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      if (m['type']?.toString() != 'signature') continue;
      if (m['required'] != true) continue;
      final key = m['key']?.toString() ?? '';
      final ctrl = _signatureCtrls[key];
      if (ctrl == null || ctrl.isEmpty) continue;
      final bytes = await ctrl.toPngBytes();
      if (bytes == null || bytes.isEmpty) continue;
      setState(() => _busy = true);
      final up = await _jobs.uploadChecklistSignature(
        jobId: _j.id,
        fieldKey: key,
        bytes: bytes,
      );
      setState(() => _busy = false);
      if (!mounted) return;
      final stop = up.fold(
        (f) {
          if (mounted) AppToast.error(context, f.message);
          return true;
        },
        (data) {
          final id = data['id'];
          final url = data['url']?.toString() ?? '';
          _mediaByField.putIfAbsent(key, () => []).add(
                ChecklistMediaRef(
                  id: id is int ? id : int.tryParse('$id') ?? 0,
                  fieldKey: key,
                  mediaType: 'signature',
                  url: url,
                  uploadStatus: 'uploaded',
                ),
              );
          ctrl.clear();
          return false;
        },
      );
      if (stop) return;
    }

    setState(() => _busy = true);
    final res = await _jobs.postJobChecklist(
      jobId: _j.id,
      fieldValues: _collectFieldValues(),
      status: 'submitted',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    res.fold(
      (f) {
        if (!mounted) return;
        AppToast.error(context, f.message);
      },
      (_) {
        if (!mounted) return;
        AppToast.success(
          context,
          'Job complete',
          description: 'The job is marked complete.',
        );
        Navigator.of(context).pop(true);
      },
    );
  }

  Widget _fieldTile(Map<String, dynamic> m) {
    final key = m['key']?.toString() ?? '';
    final type = m['type']?.toString() ?? 'text';
    final label = m['label']?.toString() ?? key;
    final required = m['required'] == true;
    final star = required ? ' *' : '';

    switch (type) {
      case 'text':
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH6,
              TextField(
                controller: _textCtrls[key],
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppPallete.cloudwhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                style: GoogleFonts.plusJakartaSans(fontSize: 15),
              ),
            ],
          ),
        );
      case 'text_area':
        final maxLen = _maxLengthFor(m);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH6,
              TextField(
                controller: _textCtrls[key],
                minLines: 3,
                maxLines: 8,
                maxLength: maxLen,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppPallete.cloudwhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                style: GoogleFonts.plusJakartaSans(fontSize: 15),
              ),
            ],
          ),
        );
      case 'number':
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH6,
              TextField(
                controller: _textCtrls[key],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.\-]')),
                ],
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppPallete.cloudwhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  hintText: _numberHint(m),
                ),
                style: GoogleFonts.plusJakartaSans(fontSize: 15),
              ),
            ],
          ),
        );
      case 'select':
        final opts = _optionsFor(m);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH6,
              if (opts.isEmpty)
                Text(
                  'No options configured for this field.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: AppPallete.greyColor,
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  value: _selectValue[key] != null &&
                          opts.contains(_selectValue[key])
                      ? _selectValue[key]
                      : null,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppPallete.cloudwhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  hint: Text(
                    'Select…',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppPallete.greyColor,
                    ),
                  ),
                  isExpanded: true,
                  items: opts
                      .map(
                        (o) => DropdownMenuItem<String>(
                          value: o,
                          child: Text(
                            o,
                            style: GoogleFonts.plusJakartaSans(fontSize: 15),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _selectValue[key] = v),
                ),
            ],
          ),
        );
      case 'multi_select':
        final opts = _optionsFor(m);
        final sel = _multiSelected[key] ?? {};
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH8,
              if (opts.isEmpty)
                Text(
                  'No options configured for this field.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: AppPallete.greyColor,
                  ),
                )
              else
                ...opts.map(
                  (o) => CheckboxListTile(
                    value: sel.contains(o),
                    onChanged: _busy
                        ? null
                        : (checked) {
                            setState(() {
                              _multiSelected.putIfAbsent(key, () => {});
                              if (checked == true) {
                                _multiSelected[key]!.add(o);
                              } else {
                                _multiSelected[key]!.remove(o);
                              }
                            });
                          },
                    title: Text(
                      o,
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    activeColor: AppPallete.cypress,
                    checkColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ),
            ],
          ),
        );
      case 'date_time':
        final dt = _dateTimeValue[key];
        final fmt = DateFormat.yMMMd().add_jm();
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH6,
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _busy ? null : () => _pickDateTime(key),
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppPallete.cloudwhite,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      suffixIcon: const Icon(
                        Icons.event_rounded,
                        color: AppPallete.cypress,
                      ),
                    ),
                    child: Text(
                      dt == null ? 'Tap to choose date & time' : fmt.format(dt),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        color: dt == null
                            ? AppPallete.greyColor
                            : AppPallete.black,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case 'checkbox':
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: CheckboxListTile(
            value: _checkboxValues[key] ?? false,
            onChanged: (v) => setState(() => _checkboxValues[key] = v ?? false),
            title: Text(
              '$label$star',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            activeColor: AppPallete.cypress,
            checkColor: Colors.white,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
          ),
        );
      case 'photo':
        final list = _mediaByField[key] ?? [];
        final maxP = _maxPhotosFor(m);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH8,
              if (list.isNotEmpty)
                SizedBox(
                  height: 88,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: list.length,
                    separatorBuilder: (_, __) => spaceW8,
                    itemBuilder: (_, i) {
                      final u = list[i].url;
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: u.isNotEmpty
                              ? Image.network(
                                  u,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: AppPallete.fieldpulseGrey,
                                    alignment: Alignment.center,
                                    child: const Icon(Icons.broken_image),
                                  ),
                                )
                              : Container(color: AppPallete.fieldpulseGrey),
                        ),
                      );
                    },
                  ),
                ),
              if (list.length < maxP)
                TextButton.icon(
                  onPressed: _busy ? null : () => _pickPhoto(m),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Add photo'),
                ),
              Text(
                '${list.length}/$maxP photos',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppPallete.greyColor,
                ),
              ),
            ],
          ),
        );
      case 'signature':
        final ctrl = _signatureCtrls[key]!;
        final uploaded =
            (_mediaByField[key] ?? []).where((x) => x.mediaType == 'signature');
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label$star',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH8,
              if (uploaded.isNotEmpty)
                Text(
                  'Signature on file.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppPallete.cypress,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              spaceH8,
              Container(
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppPallete.fieldpulseGrey),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Signature(
                    controller: ctrl,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              spaceH8,
              Row(
                children: [
                  TextButton(
                    onPressed: _busy ? null : () => ctrl.clear(),
                    child: const Text('Clear'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _uploadSignature(key),
                    child: const Text('Save signature'),
                  ),
                ],
              ),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Material(
      color: AppPallete.scaffoldBg,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppPallete.fieldpulseGrey,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Checklist · ${_schema.jobType} v${_schema.version}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  color: AppPallete.cypress,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                ListView(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
                  children: [
                    Text(
                      _j.customerName,
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    spaceH16,
                    ..._schema.fields.map((raw) {
                      if (raw is Map<String, dynamic>) {
                        return _fieldTile(raw);
                      }
                      if (raw is Map) {
                        return _fieldTile(raw.cast<String, dynamic>());
                      }
                      return const SizedBox.shrink();
                    }),
                    spaceH20,
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy ? null : _saveDraft,
                            child: Text(
                              'Save draft',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        spaceW12,
                        Expanded(
                          child: ElevatedButton(
                            style: AppTheme.primaryCtaElevated,
                            onPressed: _busy ? null : _submit,
                            child: Text(
                              'Submit & complete job',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8 + bottom),
                  ],
                ),
                if (_busy)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0x33000000),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppPallete.cypress,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
