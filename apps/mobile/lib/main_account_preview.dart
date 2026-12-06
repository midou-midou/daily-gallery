import 'package:flutter/material.dart';

import 'screens/login_screen.dart';

void main() => runApp(const AccountPreviewApp());

class AccountPreviewApp extends StatelessWidget {
  const AccountPreviewApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: LoginScreen(preview: true),
  );
}
