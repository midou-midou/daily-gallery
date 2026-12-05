import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../widgets/photo_image.dart';
import 'photo_detail_screen.dart';
import 'publish_sheet.dart';

/// The place people actually visit: today's photos, newest first.
class TimelineTab extends StatefulWidget {
  const TimelineTab({super.key, required this.space});

  final Space space;

  @override
  State<TimelineTab> createState() => _TimelineTabState();
}

class _TimelineTabState extends State<TimelineTab> {
  final _scroll = ScrollController();
  final _items = <Photo>[];
  String? _cursor;
  bool _loading = false;
  bool _firstLoad = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        _loadMore();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadMore() async {
    if (_loading || (_cursor == null && !_firstLoad)) return;
    final cursor = _firstLoad ? null : _cursor;
    setState(() {
      _loading = true;
      if (_firstLoad) _error = null;
    });
    try {
      final page = await GalleryScope.of(context).api.client
          .timeline(widget.space.id, cursor: cursor);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _firstLoad = false;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _items.clear();
      _cursor = null;
      _firstLoad = true;
    });
    await _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    if (_firstLoad && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_firstLoad && _error != null) {
      return GalleryEmptyState(
        title: 'Could not load the timeline',
        message: '$_error',
        actionLabel: 'Try again',
        onAction: _refresh,
        icon: Icons.cloud_off_outlined,
      );
    }
    if (_items.isEmpty) {
      return GalleryEmptyState(
        title: 'No photos in this space yet',
        message: 'Share today\'s photo to start the daily rhythm.',
        actionLabel: 'Share a photo',
        onAction: () => PublishSheet.open(context, widget.space),
        icon: Icons.wb_sunny_outlined,
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: GridView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: _items.length + (_cursor != null ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _items.length) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          }
          final photo = _items[index];
          return _PhotoCard(space: widget.space, photo: photo);
        },
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({required this.space, required this.photo});

  final Space space;
  final Photo photo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryPhotoFrame(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PhotoDetailScreen(space: space, photoId: photo.id),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PhotoImage(spaceId: space.id, photoId: photo.id, thumbnail: true),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 22, 10, 10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0x99000000)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    photo.author.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _relativeExpiry(photo.expiresAt),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (photo.location != null)
            const Positioned(
              top: 8,
              right: 8,
              child: Icon(Icons.place_outlined, size: 16, color: Colors.white),
            ),
        ],
      ),
    );
  }
}

String _relativeExpiry(DateTime expiresAt) {
  final left = expiresAt.difference(DateTime.now().toUtc());
  if (left.isNegative) return 'expired';
  if (left.inHours >= 1) return '${left.inHours}h left';
  return '${left.inMinutes}m left';
}
