import 'package:flutter/foundation.dart';

/// Installed application metadata shown on the profile page.
@immutable
class AppInfo {
  const AppInfo({
    required this.name,
    required this.version,
    required this.buildNumber,
  });

  final String name;
  final String version;
  final String buildNumber;
}

/// Injectable, offline-safe source for the current install's metadata.
///
/// The values are build-time `--dart-define` values so they remain available
/// without a network request. CI passes the exact values published by the
/// mobile build job.
abstract interface class AppInfoSource {
  Future<AppInfo> load();
}

class BuildTimeAppInfoSource implements AppInfoSource {
  const BuildTimeAppInfoSource();

  static const _name = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'Daily Gallery',
  );
  static const _version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.1.0',
  );
  static const _buildNumber = String.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: '1',
  );

  @override
  Future<AppInfo> load() async =>
      const AppInfo(name: _name, version: _version, buildNumber: _buildNumber);
}
