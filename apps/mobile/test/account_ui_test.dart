import 'package:daily_gallery_mobile/main_account_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tapText(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 180);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('demo login and confirmed sign-out', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AccountPreviewApp());
    await tapText(tester, '林夏 · 创建者');
    await tapText(tester, '登录');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('我的'), findsOneWidget);
    expect(find.text('linxia@dailygallery.app'), findsOneWidget);
    await tapText(tester, '退出登录');
    await tapText(tester, '取消');
    expect(find.text('我的'), findsOneWidget);
    await tapText(tester, '退出登录');
    await tapText(tester, '确认退出');
    expect(find.text('欢迎回来'), findsOneWidget);
  });

  testWidgets('registration verifies confirmation and returns email to login', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const AccountPreviewApp());
    await tapText(tester, '创建新账户');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'NEW@example.com');
    await tester.enterText(fields.at(1), '林夏');
    await tester.enterText(fields.at(2), '123456789');
    await tester.enterText(fields.at(3), '123456789');
    await tapText(tester, '创建账户');
    expect(find.text('密码须至少 10 个字符且不超过 72 个 UTF-8 字节'), findsOneWidget);
    await tester.enterText(fields.at(2), '1234567890');
    await tester.enterText(fields.at(3), 'different password');
    await tapText(tester, '创建账户');
    expect(find.text('两次输入的密码不一致'), findsOneWidget);
    await tester.enterText(fields.at(3), '1234567890');
    await tapText(tester, '创建账户');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('可前往登录'), findsOneWidget);
    await tapText(tester, '前往登录');
    expect(find.text('new@example.com'), findsOneWidget);
  });
}
