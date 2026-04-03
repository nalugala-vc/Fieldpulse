import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/routes/app_router.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureDependencies();
  runApp(const FieldpulseApp());
}

class FieldpulseApp extends StatelessWidget {
  const FieldpulseApp({super.key});

  @override
  Widget build(BuildContext context) {
    final router = getIt<AppRouter>().goRouter;
    return MaterialApp.router(
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
    );
  }
}
