import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../scope.dart';

/// Loads photo bytes through the authenticated API for this mounted view.
class PhotoImage extends StatefulWidget {
  const PhotoImage({
    super.key,
    required this.spaceId,
    required this.photoId,
    this.thumbnail = false,
    this.fit = BoxFit.cover,
  });

  final String spaceId;
  final String photoId;
  final bool thumbnail;
  final BoxFit fit;

  @override
  State<PhotoImage> createState() => _PhotoImageState();
}

class _PhotoImageState extends State<PhotoImage> {
  Uint8List? _bytes;
  Object? _error;
  bool _started = false;

  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  @override
  void didUpdateWidget(PhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spaceId != widget.spaceId ||
        oldWidget.photoId != widget.photoId ||
        oldWidget.thumbnail != widget.thumbnail) {
      _evict();
      _bytes = null;
      _error = null;
      _load();
    }
  }

  void _evict() {
    final bytes = _bytes;
    if (bytes != null) unawaited(MemoryImage(bytes).evict());
  }

  @override
  void dispose() {
    _evict();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    final api = GalleryScope.of(context).api.client;
    try {
      final bytes = await api.mediaBytes(
        widget.spaceId,
        widget.photoId,
        thumbnail: widget.thumbnail,
      );
      if (mounted && request == _request) setState(() => _bytes = bytes);
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) =>
            const _Placeholder(icon: Icons.broken_image_outlined),
      );
    }
    if (_error != null) {
      return _Placeholder(
        icon: Icons.image_not_supported_outlined,
        label: 'Expired',
        onTap: () {
          if (_error is PlatformException) HapticFeedback.selectionClick();
        },
      );
    }
    return const _Placeholder(icon: Icons.photo_outlined, loading: true);
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.icon,
    this.label,
    this.loading = false,
    this.onTap,
  });

  final IconData icon;
  final String? label;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ColoredBox(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 1.6),
                )
              else
                Icon(icon, size: 20, color: Theme.of(context).hintColor),
              if (label != null) ...[
                const SizedBox(height: 6),
                Text(
                  label!,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).hintColor,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
