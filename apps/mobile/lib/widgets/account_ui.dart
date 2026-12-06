import 'package:flutter/material.dart';

const accountInk = Color(0xff171717);
const accountSurface = Color(0xfffafafa);
const accountBorder = Color(0xffe5e5e5);
const accountMuted = Color(0xff525252);
const accountDanger = Color(0xffb91c1c);
const accountCaption = TextStyle(fontSize: 12, color: accountMuted);

ThemeData buildAccountTheme() => ThemeData(
  fontFamilyFallback: const ['Noto Sans SC'],
  colorScheme: ColorScheme.fromSeed(
    seedColor: accountInk,
  ).copyWith(primary: accountInk, surface: Colors.white, error: accountDanger),
  scaffoldBackgroundColor: accountSurface,
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: accountInk,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 48),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: accountInk,
      minimumSize: const Size(0, 48),
      side: const BorderSide(color: accountBorder),
    ),
  ),
);

class AccountPageHeader extends StatelessWidget {
  const AccountPageHeader({required this.title, required this.backLabel});

  final String title;
  final String backLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: backLabel,
        onPressed: () => Navigator.of(context).pop(),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xfff2f2f2),
          minimumSize: const Size.square(48),
        ),
        icon: const Icon(Icons.arrow_back),
      ),
      Expanded(
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(width: 48),
    ],
  );
}

class AccountNotice extends StatelessWidget {
  const AccountNotice(this.message, {this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: error,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: error ? const Color(0xfffef2f2) : const Color(0xfff4f4f5),
        border: Border.all(
          color: error ? const Color(0xfffecaca) : accountBorder,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (error) ...[
            const Icon(Icons.error_outline, color: accountDanger, size: 18),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: error ? accountDanger : accountMuted,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class AccountCard extends StatelessWidget {
  const AccountCard({
    required this.child,
    this.padding = const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
    this.background = Colors.white,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color background;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: accountBorder),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(padding: padding, child: child),
  );
}
