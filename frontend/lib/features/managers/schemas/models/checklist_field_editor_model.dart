import 'package:fieldpulse/core/utils/json_parse.dart';

/// One field row in the manager schema editor (serializes to API JSON).
class ChecklistFieldEditorModel {
  ChecklistFieldEditorModel({
    String? uid,
    required this.key,
    required this.type,
    required this.label,
    required this.required,
    this.validation,
    this.maxLength,
    this.min,
    this.max,
    this.options = const [],
    this.maxPhotos,
  }) : uid = uid ?? '${DateTime.now().microsecondsSinceEpoch}';

  final String uid;
  final String key;
  final String type;
  final String label;
  final bool required;
  final String? validation;
  final int? maxLength;
  final double? min;
  final double? max;
  final List<String> options;
  final int? maxPhotos;

  static const List<String> apiTypes = [
    'text',
    'text_area',
    'number',
    'select',
    'multi_select',
    'date_time',
    'photo',
    'signature',
    'checkbox',
  ];

  static String labelForType(String type) {
    switch (type) {
      case 'text':
        return 'Text';
      case 'text_area':
        return 'Text area';
      case 'number':
        return 'Number';
      case 'select':
        return 'Select';
      case 'multi_select':
        return 'Multi-select';
      case 'date_time':
        return 'Date & time';
      case 'photo':
        return 'Photo';
      case 'signature':
        return 'Signature';
      case 'checkbox':
        return 'Checkbox';
      default:
        return type;
    }
  }

  ChecklistFieldEditorModel copyWith({
    String? key,
    String? type,
    String? label,
    bool? required,
    String? validation,
    int? maxLength,
    double? min,
    double? max,
    List<String>? options,
    int? maxPhotos,
  }) {
    return ChecklistFieldEditorModel(
      uid: uid,
      key: key ?? this.key,
      type: type ?? this.type,
      label: label ?? this.label,
      required: required ?? this.required,
      validation: validation ?? this.validation,
      maxLength: maxLength ?? this.maxLength,
      min: min ?? this.min,
      max: max ?? this.max,
      options: options ?? this.options,
      maxPhotos: maxPhotos ?? this.maxPhotos,
    );
  }

  Map<String, dynamic> toApiJson() {
    final m = <String, dynamic>{
      'key': key,
      'type': type,
      'label': label,
      'required': required,
    };
    if (type == 'text' && validation != null && validation!.isNotEmpty) {
      m['validation'] = validation;
    }
    if (type == 'text_area' && maxLength != null) {
      m['max_length'] = maxLength;
    }
    if (type == 'number') {
      if (min != null) m['min'] = min;
      if (max != null) m['max'] = max;
    }
    if ((type == 'select' || type == 'multi_select') && options.isNotEmpty) {
      m['options'] = options;
    }
    if (type == 'photo' && maxPhotos != null) {
      m['max_photos'] = maxPhotos;
    }
    return m;
  }

  factory ChecklistFieldEditorModel.fromDynamic(Map<String, dynamic> json) {
    final optsRaw = json['options'];
    List<String> opts = [];
    if (optsRaw is List) {
      opts = optsRaw.map((e) => e.toString()).toList();
    }
    return ChecklistFieldEditorModel(
      key: json['key']?.toString() ?? 'field',
      type: json['type']?.toString() ?? 'text',
      label: json['label']?.toString() ?? '',
      required: json['required'] == true,
      validation: json['validation']?.toString(),
      maxLength: json['max_length'] != null ? jsonInt(json['max_length']) : null,
      min: _parseDouble(json['min']),
      max: _parseDouble(json['max']),
      options: opts,
      maxPhotos:
          json['max_photos'] != null ? jsonInt(json['max_photos']) : null,
    );
  }

  static double? _parseDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}
