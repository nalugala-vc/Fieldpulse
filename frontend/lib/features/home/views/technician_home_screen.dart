import 'package:flutter/material.dart';

class TechnicianHomeScreen extends StatelessWidget {
  const TechnicianHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Technician')),
      body: const Center(
        child: Text('Technician home'),
      ),
    );
  }
}
