import 'package:flutter/material.dart';

import 'theme.dart';

/// A quiet, photo-first empty state.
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
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: GalleryColors.surfaceElevated,
            borderRadius: BorderRadius.circular(GalleryRadii.card),
            border: Border.all(color: GalleryColors.borderHairline),
            boxShadow: GalleryShadows.card,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: GalleryColors.surfaceSubtle,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: GalleryColors.inkPrimary),
              ),
              const SizedBox(height: GallerySpacing.md),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: GallerySpacing.xs),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: GalleryColors.inkSecondary,
                  fontSize: 13,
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
      ),
    );
  }
}

/// Small capsule used for expiry, mode and sharing state.
class GalleryStatusPill extends StatelessWidget {
  const GalleryStatusPill({
    super.key,
    required this.label,
    this.color,
    this.background,
    this.icon,
  });

  final String label;
  final Color? color;
  final Color? background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? GalleryColors.inkSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background ?? GalleryColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: tint),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: tint,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// White circular floating action used on the timeline and map.
class GalleryIconCircleButton extends StatelessWidget {
  const GalleryIconCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.active = false,
    this.subtle = false,
    this.statusColor,
    this.size = 48,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool active;
  final bool subtle;
  final Color? statusColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: size,
      height: size,
      child: Material(
        color: active
            ? GalleryColors.inkPrimary
            : subtle
            ? GalleryColors.surfaceSubtle
            : GalleryColors.surfaceElevated,
        shape: CircleBorder(
          side: BorderSide(
            color: active
                ? GalleryColors.inkPrimary
                : subtle
                ? Colors.transparent
                : GalleryColors.borderHairline,
          ),
        ),
        elevation: subtle || active ? 0 : 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                size: size * 0.46,
                color: active
                    ? GalleryColors.inkInverse
                    : GalleryColors.inkPrimary,
              ),
              if (statusColor != null)
                Positioned(
                  top: size * 0.18,
                  right: size * 0.18,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: GalleryColors.surfaceElevated,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// One capsule inside the floating bottom dual-navigation dock.
class GalleryDockCapsule extends StatelessWidget {
  const GalleryDockCapsule({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.dark = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool dark;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final background = dark
        ? GalleryColors.inkPrimary
        : GalleryColors.surfaceElevated;
    final foreground = dark
        ? GalleryColors.inkInverse
        : GalleryColors.inkPrimary;
    return Opacity(
      opacity: enabled ? 1 : 0.48,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(GalleryRadii.pill),
          onTap: enabled ? onPressed : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(GalleryRadii.pill),
              border: Border.all(
                color: dark
                    ? GalleryColors.inkPrimary
                    : GalleryColors.borderHairline,
              ),
              boxShadow: GalleryShadows.float,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: foreground),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom dual-capsule dock shared by both primary screens.
class GalleryBottomDock extends StatelessWidget {
  const GalleryBottomDock({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

/// White 24px-radius bottom sheet with a drag handle and header.
class GallerySheetPanel extends StatelessWidget {
  const GallerySheetPanel({
    super.key,
    required this.title,
    required this.child,
    this.onClose,
    this.trailing,
    this.maxHeightFactor = 0.86,
  });

  final String title;
  final Widget child;
  final VoidCallback? onClose;
  final Widget? trailing;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: maxHeightFactor,
      child: Container(
        decoration: const BoxDecoration(
          color: GalleryColors.surfaceElevated,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(GalleryRadii.sheet),
          ),
          boxShadow: GalleryShadows.sheet,
        ),
        child: Column(
          children: [
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              decoration: BoxDecoration(
                color: GalleryColors.inkPrimary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 18),
                    ),
                  ),
                  if (trailing != null) trailing!,
                  if (onClose != null)
                    IconButton(
                      onPressed: onClose,
                      tooltip: '关闭',
                      icon: const Icon(Icons.close, size: 20),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Section header used inside sheets and settings lists.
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

/// Rounded photo surface with a stable 4:5 aspect and 28px radius.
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
    return Container(
      decoration: BoxDecoration(
        color: GalleryColors.surfaceElevated,
        borderRadius: BorderRadius.circular(GalleryRadii.card),
        border: Border.all(color: GalleryColors.borderHairline),
        boxShadow: GalleryShadows.card,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(GalleryRadii.card),
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: Material(
            color: GalleryColors.surfaceSubtle,
            child: InkWell(onTap: onTap, child: child),
          ),
        ),
      ),
    );
  }
}
