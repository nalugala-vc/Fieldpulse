import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/schemas/controllers/manager_schemas_controller.dart';
import 'package:fieldpulse/features/managers/schemas/data/checklist_schemas_repository.dart';
import 'package:fieldpulse/features/managers/schemas/models/checklist_field_editor_model.dart';
import 'package:fieldpulse/features/managers/schemas/widgets/add_schema_field_sheet.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

/// Create a new schema (POST) or fork a new version (PUT) with the visual field list.
class SchemaEditorScreen extends StatefulWidget {
  const SchemaEditorScreen({super.key, this.forkSourceSchema});

  /// When set, job type is fixed and save calls [ChecklistSchemasRepository.forkNewVersion].
  final ChecklistSchemaModel? forkSourceSchema;

  @override
  State<SchemaEditorScreen> createState() => _SchemaEditorScreenState();
}

class _SchemaEditorScreenState extends State<SchemaEditorScreen> {
  final _repo = getIt<ChecklistSchemasRepository>();
  late final TextEditingController _jobType;
  final _fields = <ChecklistFieldEditorModel>[];
  bool _saving = false;

  bool get _isFork => widget.forkSourceSchema != null;

  @override
  void initState() {
    super.initState();
    final src = widget.forkSourceSchema;
    _jobType = TextEditingController(text: src?.jobType ?? '');
    if (src != null) {
      for (final row in src.fields) {
        if (row is Map<String, dynamic>) {
          _fields.add(ChecklistFieldEditorModel.fromDynamic(row));
        } else if (row is Map) {
          _fields.add(
            ChecklistFieldEditorModel.fromDynamic(
              Map<String, dynamic>.from(row),
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _jobType.dispose();
    super.dispose();
  }

  Future<void> _addField() async {
    final m = await AddSchemaFieldSheet.show(context);
    if (m != null && mounted) setState(() => _fields.add(m));
  }

  Future<void> _editField(int index) async {
    final m = await AddSchemaFieldSheet.show(context, initial: _fields[index]);
    if (m != null && mounted) setState(() => _fields[index] = m);
  }

  void _removeField(int index) {
    setState(() => _fields.removeAt(index));
  }

  Future<void> _confirmSave() async {
    final jt = _jobType.text.trim();
    if (jt.isEmpty) {
      AppToast.error(context, 'Enter a job type.');
      return;
    }
    if (_fields.isEmpty) {
      AppToast.error(context, 'Add at least one field.');
      return;
    }

    if (_isFork) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'Save as new version?',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'This creates version ${widget.forkSourceSchema!.version + 1} '
            'for "${widget.forkSourceSchema!.jobType}". The current version stays unchanged.',
            style: GoogleFonts.plusJakartaSans(height: 1.35),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: AppTheme.primaryCtaElevated,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'Save',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  color: AppPallete.cypress,
                ),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    final payload =
        _fields.map((e) => e.toApiJson()).toList(growable: false);

    setState(() => _saving = true);

    final res = _isFork
        ? await _repo.forkNewVersion(
            schemaId: widget.forkSourceSchema!.id,
            fields: payload,
          )
        : await _repo.createSchema(jobType: jt, fields: payload);

    if (!mounted) return;
    setState(() => _saving = false);

    res.fold(
      (f) => AppToast.error(context, f.message),
      (_) {
        if (Get.isRegistered<ManagerSchemasController>()) {
          Get.find<ManagerSchemasController>().load();
        }
        AppToast.success(
          context,
          _isFork ? 'New schema version saved' : 'Schema created',
        );
        context.pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        title: Text(
          _isFork ? 'New schema version' : 'New checklist schema',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Job type',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppPallete.greyColor,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _jobType,
                  readOnly: _isFork,
                  decoration: InputDecoration(
                    hintText: 'e.g. HVAC service',
                    filled: true,
                    fillColor: AppPallete.cloudwhite,
                  ),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    color: AppPallete.cypress,
                  ),
                ),
                if (_isFork) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Version ${widget.forkSourceSchema!.version} → '
                    '${widget.forkSourceSchema!.version + 1} after save',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppPallete.greyColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  'Fields',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppPallete.cypress,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _addField,
                  icon: const Icon(Icons.add, color: AppPallete.cypress),
                  label: Text(
                    'Add field',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _fields.isEmpty
                ? Center(
                    child: Text(
                      'No fields yet. Tap “Add field”.',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppPallete.greyColor,
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    itemCount: _fields.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = _fields.removeAt(oldIndex);
                        _fields.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) {
                      final f = _fields[index];
                      return Card(
                        key: ValueKey(f.uid),
                        margin: const EdgeInsets.only(bottom: 10),
                        elevation: 0,
                        color: AppPallete.cloudwhite,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: AppPallete.fieldpulseGrey),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          leading: ReorderableDragStartListener(
                            index: index,
                            child: const Icon(
                              Icons.drag_handle,
                              color: AppPallete.greyColor,
                            ),
                          ),
                          title: Text(
                            f.label,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w600,
                              color: AppPallete.cypress,
                            ),
                          ),
                          subtitle: Text(
                            '${ChecklistFieldEditorModel.labelForType(f.type)} · ${f.key}'
                            '${f.required ? ' · required' : ''}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: AppPallete.greyColor,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined,
                                    color: AppPallete.cypress),
                                onPressed: () => _editField(index),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: AppPallete.error),
                                onPressed: () => _removeField(index),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ElevatedButton(
                style: AppTheme.primaryCtaElevatedFullWidth,
                onPressed: _saving ? null : _confirmSave,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppPallete.cypress,
                        ),
                      )
                    : Text(
                        _isFork ? 'Save new version' : 'Create schema',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600,
                          color: AppPallete.cypress,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
