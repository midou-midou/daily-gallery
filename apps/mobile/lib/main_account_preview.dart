import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:flutter/material.dart';

import 'screens/login_screen.dart';

void main() => runApp(const AccountPreviewApp());

class AccountPreviewApp extends StatelessWidget {
  const AccountPreviewApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildGalleryTheme(brightness: Brightness.light),
    home: const LoginScreen(preview: true),
  );
}
