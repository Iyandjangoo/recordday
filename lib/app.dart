import 'package:flutter/material.dart';

import 'screens/home_shell.dart';
import 'theme.dart';

class RecordDayApp extends StatelessWidget {
  const RecordDayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RecordDay',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeShell(),
    );
  }
}
