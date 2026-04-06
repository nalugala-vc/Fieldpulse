import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    // Provide an in-memory SharedPreferences implementation so that
    // configureDependencies() doesn't hit the missing platform channel.
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    await configureDependencies();
  });

  testWidgets('app builds', (WidgetTester tester) async {
    await tester.pumpWidget(const FieldpulseApp());
    await tester.pump();
  });
}
