import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'common/role_selection_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Supabase.initialize(
      url: 'https://oorsbilbrspcfshhifhd.supabase.co',
      publishableKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9vcnNiaWxicnNwY2ZzaGhpZmhkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODEyNzY5MzEsImV4cCI6MjA5Njg1MjkzMX0.mkoxQALEl5z4OSj1DzeeiBkfCROwO33RXlZzubFPV24',
    );
    debugPrint('✅ Supabase initialized');
  } catch (e) {
    debugPrint('❌ Supabase init error: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FlipKid',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const RoleSelectionScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}