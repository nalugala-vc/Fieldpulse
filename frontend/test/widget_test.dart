import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() async {
    await getIt.reset();
    await configureDependencies();
  });

  testWidgets('app builds', (WidgetTester tester) async {
    await tester.pumpWidget(const FieldpulseApp());
    await tester.pump();
  });
}
