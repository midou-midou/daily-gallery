import 'package:flutter/widgets.dart';

import 'auth/auth_controller.dart';
import 'data/api.dart';

/// App-wide dependency scope: session state and the typed API client.
class GalleryScope extends InheritedWidget {
  const GalleryScope({
    super.key,
    required this.auth,
    required this.api,
    required super.child,
  });

  final AuthController auth;
  final GalleryApi api;

  static GalleryScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GalleryScope>();
    assert(scope != null, 'GalleryScope is missing above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(GalleryScope oldWidget) =>
      auth != oldWidget.auth || api != oldWidget.api;
}
