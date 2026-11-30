import 'package:flutter/material.dart';

import 'teacher/teacher_home.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TeacherApp());
}

class TeacherApp extends StatelessWidget {
  const TeacherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Marela 教師ツール',
      theme: buildMarelaTheme(),
      home: const Scaffold(
        body: SafeArea(child: TeacherHome()),
      ),
    );
  }
}
