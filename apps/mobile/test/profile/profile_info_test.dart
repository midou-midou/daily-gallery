import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:daily_gallery_mobile/profile/app_info.dart';
import 'package:daily_gallery_mobile/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAppInfo implements AppInfoSource {
  const _FakeAppInfo();

  @override
  Future<AppInfo> load() async =>
      const AppInfo(name: 'Daily Gallery', version: '1.2.3', buildNumber: '45');
}

Widget _app(Widget child) => MaterialApp(
  theme: buildGalleryTheme(brightness: Brightness.light),
  home: child,
);

void main() {
  testWidgets('shows the current user, email and offline version', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        ProfileScreen(
          appInfoSource: const _FakeAppInfo(),
          loadProfile: () async => const User(
            id: 'user-1',
            displayName: 'Alice',
            email: 'alice@example.com',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alice'), findsNWidgets(2));
    expect(find.text('alice@example.com'), findsOneWidget);
    expect(find.text('1.2.3'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
  });

  testWidgets('failed profile keeps software info and logout available', (
    tester,
  ) async {
    var retries = 0;
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        ProfileScreen(
          appInfoSource: const _FakeAppInfo(),
          loadProfile: () async {
            retries++;
            throw StateError('offline');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('暂时无法读取个人信息，请检查网络后重试。'), findsOneWidget);
    expect(find.text('1.2.3'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('退出登录'), findsOneWidget);

    await tester.tap(find.text('重试读取个人信息'));
    await tester.pumpAndSettle();
    expect(retries, 2);
  });

  testWidgets('logout requires confirmation and runs once', (tester) async {
    var logouts = 0;
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        ProfileScreen(
          appInfoSource: const _FakeAppInfo(),
          loadProfile: () async => const User(
            id: 'user-1',
            displayName: 'Alice',
            email: 'alice@example.com',
          ),
          onLogout: () async => logouts++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    expect(logouts, 0);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(logouts, 0);

    await tester.ensureVisible(find.text('退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '确认退出'));
    await tester.pumpAndSettle();
    expect(logouts, 1);
  });
}
