import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:flutter/material.dart';

/// Compatibility aliases for the auth/profile screens. These now point at the
/// shared design-system tokens instead of defining a second app theme.
const accountInk = GalleryColors.inkPrimary;
const accountSurface = GalleryColors.surface;
const accountBorder = GalleryColors.borderStrong;
const accountMuted = GalleryColors.inkSecondary;
const accountDanger = GalleryColors.danger;
const accountCaption = TextStyle(
  fontSize: 12,
  height: 1.45,
  color: GalleryColors.inkMuted,
);

class AccountPageHeader extends StatelessWidget {
  const AccountPageHeader({
    super.key,
    required this.title,
    required this.backLabel,
  });

  final String title;
  final String backLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      GalleryIconCircleButton(
        icon: Icons.arrow_back,
        tooltip: backLabel,
        onPressed: () => Navigator.of(context).pop(),
        subtle: true,
      ),
      Expanded(
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 18),
        ),
      ),
      const SizedBox(width: 48),
    ],
  );
}

class AccountNotice extends StatelessWidget {
  const AccountNotice(this.message, {super.key, this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: error,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: error
            ? GalleryColors.dangerBackground
            : GalleryColors.surfaceSubtle,
        border: Border.all(
          color: error
              ? GalleryColors.danger.withValues(alpha: 0.28)
              : GalleryColors.borderHairline,
        ),
        borderRadius: BorderRadius.circular(GalleryRadii.input),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (error) ...[
            const Icon(
              Icons.error_outline,
              color: GalleryColors.danger,
              size: 18,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: error
                    ? GalleryColors.danger
                    : GalleryColors.inkSecondary,
                fontSize: 13,
                height: 1.45,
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
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
    this.background = GalleryColors.surfaceElevated,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color background;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: GalleryColors.borderHairline),
      borderRadius: BorderRadius.circular(GalleryRadii.sheet),
      boxShadow: GalleryShadows.card,
    ),
    child: Padding(padding: padding, child: child),
  );
}
