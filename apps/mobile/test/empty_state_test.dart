import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('empty state exposes its action and message', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGalleryTheme(brightness: Brightness.light),
        home: Scaffold(
          body: GalleryEmptyState(
            title: 'No photos yet',
            message: 'Share today\'s photo to start the daily rhythm.',
            actionLabel: 'Share a photo',
            onAction: () => tapped++,
            icon: Icons.wb_sunny_outlined,
          ),
        ),
      ),
    );

    expect(find.text('No photos yet'), findsOneWidget);
    expect(
      find.text('Share today\'s photo to start the daily rhythm.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Share a photo'));
    expect(tapped, 1);
  });

  testWidgets('theme uses the warm paper background in light mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGalleryTheme(brightness: Brightness.light),
        home: const Scaffold(body: SizedBox()),
      ),
    );
    final theme = Theme.of(tester.element(find.byType(Scaffold)));
    expect(theme.scaffoldBackgroundColor, GalleryColors.paper);
  });
}
