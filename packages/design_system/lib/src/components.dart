import 'package:flutter/material.dart';

import 'theme.dart';

/// A quiet state for empty collections: one sentence, one action.
class GalleryEmptyState extends StatelessWidget {
  const GalleryEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon = Icons.photo_outlined,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(GallerySpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 36,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(height: GallerySpacing.md),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: GallerySpacing.xs),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.hintColor,
              ),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: GallerySpacing.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small capsule used for expiry and sharing state.
class GalleryStatusPill extends StatelessWidget {
  const GalleryStatusPill({super.key, required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.onSurface.withValues(alpha: 0.55);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: GallerySpacing.sm,
        vertical: GallerySpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelLarge?.copyWith(color: tint, fontSize: 12),
      ),
    );
  }
}

/// Section header with an optional trailing action, used across settings.
class GallerySectionHeader extends StatelessWidget {
  const GallerySectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GallerySpacing.gutter,
        GallerySpacing.lg,
        GallerySpacing.gutter,
        GallerySpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Rounded photo surface with a stable aspect and subtle border.
class GalleryPhotoFrame extends StatelessWidget {
  const GalleryPhotoFrame({
    super.key,
    required this.child,
    this.aspectRatio = 4 / 5,
    this.onTap,
  });

  final Widget child;
  final double aspectRatio;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(GalleryRadii.md),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Material(
          color: Theme.of(context).colorScheme.onSurface
              .withValues(alpha: 0.05),
          child: InkWell(onTap: onTap, child: child),
        ),
      ),
    );
  }
}
