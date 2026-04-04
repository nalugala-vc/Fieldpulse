import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/schemas/data/checklist_schemas_repository.dart';
import 'package:fpdart/fpdart.dart';

class ManagerSchemasController extends BaseController {
  ManagerSchemasController({required ChecklistSchemasRepository repository})
      : _repository = repository;

  final ChecklistSchemasRepository _repository;

  List<ChecklistSchemaModel> schemas = [];
  String? listError;

  @override
  void setBusy(bool value) {
    super.setBusy(value);
    update();
  }

  @override
  void onReady() {
    super.onReady();
    load();
  }

  Future<void> load() async {
    setBusy(true);
    update();
    final r = await _repository.listSchemas();
    r.fold(
      (f) {
        listError = f.message;
        schemas = [];
      },
      (list) {
        listError = null;
        schemas = List<ChecklistSchemaModel>.of(list)
          ..sort((a, b) {
            final j = a.jobType.toLowerCase().compareTo(b.jobType.toLowerCase());
            if (j != 0) return j;
            return a.version.compareTo(b.version);
          });
      },
    );
    setBusy(false);
    update();
  }

  Future<Either<AppFailure, Unit>> deleteSchema(int id) async {
    final r = await _repository.deleteSchema(id);
    if (r.isLeft()) {
      return r;
    }
    await load();
    return const Right(unit);
  }
}
