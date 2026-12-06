import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../scope.dart';
import '../widgets/photo_image.dart';
import 'photo_detail_screen.dart';

/// Full-bleed Earth/Map page. The visual language follows the prototype:
/// white circular controls, yellow-ringed photo markers and floating cards.
class MapTab extends StatefulWidget {
  const MapTab({
    super.key,
    required this.space,
    required this.onOpenSpaces,
    required this.onOpenSettings,
    required this.onOpenProfile,
  });

  final Space space;
  final VoidCallback onOpenSpaces;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenProfile;

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  static const _initialCenter = LatLng(31.2304, 121.4737);
  final _controller = MapController();
  final _photos = <Photo>[];
  Timer? _debounce;
  bool _loading = true;
  Object? _error;
  Photo? _selected;
  LatLng _center = _initialCenter;
  double _zoom = 16.5;
  bool _tilted = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _load);
  }

  Future<void> _load() async {
    final bounds = _controller.camera.visibleBounds;
    final bbox =
        '${bounds.southWest.longitude},${bounds.southWest.latitude},'
        '${bounds.northEast.longitude},${bounds.northEast.latitude}';
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await GalleryScope.of(context).api.client
          .mapPhotos(widget.space.id, bbox: bbox, limit: 100);
      if (mounted) {
        setState(() {
          _photos
            ..clear()
            ..addAll(page.items);
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectPhoto(Photo photo) {
    setState(() => _selected = photo);
    final location = photo.location;
    if (location != null) {
      _controller.move(
        LatLng(location.latitude, location.longitude),
        _zoom < 16 ? 16.5 : _zoom,
      );
    }
  }

  void _openDetail(Photo photo) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PhotoDetailScreen(space: widget.space, photoId: photo.id),
      ),
    );
  }

  Map<String, List<Photo>> get _clusters {
    final clusters = <String, List<Photo>>{};
    for (final photo in _photos) {
      final location = photo.location;
      if (location == null) continue;
      final key =
          '${location.latitude.toStringAsFixed(4)},${location.longitude.toStringAsFixed(4)}';
      clusters.putIfAbsent(key, () => []).add(photo);
    }
    return clusters;
  }

  Future<void> _openCluster(List<Photo> photos) async {
    if (photos.length == 1) {
      _selectPhoto(photos.first);
      return;
    }
    final chosen = await showModalBottomSheet<Photo>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => GallerySheetPanel(
        title: '同一地点的 ${photos.length} 张照片',
        onClose: () => Navigator.pop(context),
        maxHeightFactor: 0.58,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          itemCount: photos.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final photo = photos[index];
            return Material(
              color: GalleryColors.surface,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.pop(context, photo),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: PhotoImage(
                            spaceId: widget.space.id,
                            photoId: photo.id,
                            thumbnail: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              photo.author.displayName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${_formatDate(photo.publishedAt)} · ${_expiry(photo.expiresAt)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: GalleryColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (chosen != null) _selectPhoto(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final clusters = _clusters;
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: GalleryColors.mapLand,
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: _initialCenter,
                initialZoom: _zoom,
                minZoom: 1.6,
                maxZoom: 20,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onPositionChanged: (camera, hasGesture) {
                  setState(() {
                    _center = camera.center;
                    _zoom = camera.zoom;
                  });
                  if (hasGesture) _schedule();
                },
                onTap: (_, __) => setState(() => _selected = null),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.dailygallery.mobile',
                ),
                MarkerLayer(
                  markers: [
                    for (final entry in clusters.entries)
                      _markerFor(entry.value),
                  ],
                ),
              ],
            ),
          ),
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 82,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xE6FFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                GalleryIconCircleButton(
                  icon: Icons.swap_horiz,
                  tooltip: '切换空间',
                  onPressed: widget.onOpenSpaces,
                  size: 44,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: GalleryColors.surfaceElevated.withValues(
                        alpha: 0.94,
                      ),
                      borderRadius: BorderRadius.circular(GalleryRadii.pill),
                      border: Border.all(color: GalleryColors.borderHairline),
                      boxShadow: GalleryShadows.float,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            widget.space.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          ' · ${_photos.length} 张 · Lv.$_zoomLabel',
                          style: const TextStyle(
                            fontSize: 11,
                            color: GalleryColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GalleryIconCircleButton(
                  icon: Icons.tune,
                  tooltip: '每日分享设置',
                  onPressed: widget.onOpenSettings,
                  statusColor: GalleryColors.success,
                  size: 44,
                ),
                const SizedBox(width: 8),
                GalleryIconCircleButton(
                  icon: Icons.person_outline,
                  tooltip: '我的',
                  onPressed: widget.onOpenProfile,
                  size: 44,
                ),
              ],
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: _selected == null ? 108 : 252,
          child: Column(
            children: [
              _MapSquareButton(
                label: '19级',
                active: true,
                onPressed: () {
                  setState(() => _tilted = true);
                  _controller.move(_initialCenter, 16.5);
                },
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: _tilted ? Icons.view_in_ar : Icons.map_outlined,
                active: _tilted,
                onPressed: () => setState(() => _tilted = !_tilted),
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: Icons.add,
                onPressed: () => _controller.move(
                  _controller.camera.center,
                  (_controller.camera.zoom + 1).clamp(1.6, 20).toDouble(),
                ),
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: Icons.remove,
                onPressed: () => _controller.move(
                  _controller.camera.center,
                  (_controller.camera.zoom - 1).clamp(1.6, 20).toDouble(),
                ),
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: Icons.fit_screen,
                onPressed: () {
                  final located = _photos.where((p) => p.location != null);
                  if (located.isNotEmpty) {
                    final first = located.first;
                    _controller.move(
                      LatLng(
                        first.location!.latitude,
                        first.location!.longitude,
                      ),
                      16.5,
                    );
                  }
                },
              ),
            ],
          ),
        ),
        if (_selected == null)
          Positioned(
            left: 16,
            bottom: 92,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: GalleryColors.surfaceElevated.withValues(alpha: 0.84),
                borderRadius: BorderRadius.circular(GalleryRadii.pill),
                border: Border.all(color: GalleryColors.borderHairline),
              ),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: GalleryColors.markerAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Lv.$_zoomLabel · ${_altitude(_zoom)} · '
                    '${_center.latitude.toStringAsFixed(4)}°N '
                    '${_center.longitude.toStringAsFixed(4)}°E',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: GalleryColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_loading)
          const Positioned(
            top: 68,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        if (!_loading && _photos.where((p) => p.location != null).isEmpty)
          Positioned(
            left: 20,
            right: 20,
            top: MediaQuery.sizeOf(context).height * 0.38,
            child: _MapStateCard(
              icon: _error == null
                  ? Icons.location_off_outlined
                  : Icons.cloud_off_outlined,
              title: _error == null ? '本周没有带位置的照片' : '地图暂时无法加载',
              message: _error == null
                  ? '未共享位置的照片仍会完整显示在时间线。'
                  : '请检查网络后重试，或直接返回时间线。',
              onRetry: _load,
              onBack: () => Navigator.of(context).pop(),
            ),
          ),
        if (_selected != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 104,
            child: _PhotoPreviewCard(
              space: widget.space,
              photo: _selected!,
              onClose: () => setState(() => _selected = null),
              onOpen: () => _openDetail(_selected!),
            ),
          ),
      ],
    );
  }

  Marker _markerFor(List<Photo> photos) {
    final photo = photos.first;
    final location = photo.location!;
    final cluster = photos.length > 1;
    return Marker(
      point: LatLng(location.latitude, location.longitude),
      width: cluster ? 60 : 54,
      height: cluster ? 60 : 54,
      child: GestureDetector(
        onTap: () => _openCluster(photos),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: cluster ? 60 : 54,
              height: cluster ? 60 : 54,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: GalleryColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(
                  color: GalleryColors.markerAccent,
                  width: 2.5,
                ),
                boxShadow: GalleryShadows.float,
              ),
              child: ClipOval(
                child: PhotoImage(
                  spaceId: widget.space.id,
                  photoId: photo.id,
                  thumbnail: true,
                ),
              ),
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: GalleryColors.inkPrimary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: GalleryColors.surfaceElevated,
                    width: 2,
                  ),
                ),
                child: Text(
                  photo.author.displayName.isEmpty
                      ? '?'
                      : photo.author.displayName.substring(0, 1),
                  style: const TextStyle(
                    color: GalleryColors.inkInverse,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (cluster)
              Positioned(
                top: -6,
                right: -6,
                child: Container(
                  height: 24,
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: GalleryColors.inkPrimary,
                    borderRadius: BorderRadius.circular(GalleryRadii.pill),
                    border: Border.all(
                      color: GalleryColors.surfaceElevated,
                      width: 2,
                    ),
                  ),
                  child: Text(
                    '${photos.length}',
                    style: const TextStyle(
                      color: GalleryColors.inkInverse,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String get _zoomLabel {
    final normalized = (14 + (_zoom - 10) * 1.2).clamp(1.65, 20.2);
    return normalized.toStringAsFixed(1);
  }

  String _altitude(double zoom) {
    final meters = (205 * (1 / (1 + (zoom - 16.5))) * 10).round();
    return '${meters < 1 ? 1 : meters} m';
  }
}

class _MapSquareButton extends StatelessWidget {
  const _MapSquareButton({
    this.icon,
    this.label,
    this.active = false,
    required this.onPressed,
  });

  final IconData? icon;
  final String? label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? GalleryColors.inkPrimary : GalleryColors.surfaceElevated,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: active
                  ? GalleryColors.inkPrimary
                  : GalleryColors.borderHairline,
            ),
            boxShadow: GalleryShadows.float,
          ),
          child: label != null
              ? Text(
                  label!,
                  style: TextStyle(
                    color: active
                        ? GalleryColors.inkInverse
                        : GalleryColors.inkPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                )
              : Icon(
                  icon,
                  size: 20,
                  color: active
                      ? GalleryColors.inkInverse
                      : GalleryColors.inkPrimary,
                ),
        ),
      ),
    );
  }
}

class _PhotoPreviewCard extends StatelessWidget {
  const _PhotoPreviewCard({
    required this.space,
    required this.photo,
    required this.onClose,
    required this.onOpen,
  });

  final Space space;
  final Photo photo;
  final VoidCallback onClose;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GalleryColors.surfaceElevated,
        borderRadius: BorderRadius.circular(GalleryRadii.sheet),
        border: Border.all(color: GalleryColors.borderHairline),
        boxShadow: GalleryShadows.sheet,
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: 82,
              height: 82,
              child: PhotoImage(
                spaceId: space.id,
                photoId: photo.id,
                thumbnail: true,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  photo.location == null ? '共享照片' : '已共享位置',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${photo.author.displayName} · ${_formatDate(photo.publishedAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: GalleryColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _expiry(photo.expiresAt),
                  style: const TextStyle(
                    fontSize: 12,
                    color: GalleryColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilledButton(
                      onPressed: onOpen,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Text('查看大图'),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: onClose,
                      style: IconButton.styleFrom(
                        backgroundColor: GalleryColors.surfaceSubtle,
                        minimumSize: const Size.square(34),
                      ),
                      icon: const Icon(Icons.close, size: 16),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapStateCard extends StatelessWidget {
  const _MapStateCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
    required this.onBack,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(GalleryRadii.sheet),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: GalleryColors.surfaceElevated.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(GalleryRadii.sheet),
            border: Border.all(color: GalleryColors.borderHairline),
            boxShadow: GalleryShadows.sheet,
          ),
          child: Column(
            children: [
              Icon(icon, size: 30),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: GalleryColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: onRetry,
                      child: const Text('重试加载'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onBack,
                      child: const Text('返回时间线'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatDate(DateTime utc) {
  final local = utc.toLocal();
  return '${local.month}/${local.day} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _expiry(DateTime expiresAt) {
  final left = expiresAt.difference(DateTime.now().toUtc());
  if (left.isNegative) return '已到期';
  if (left.inHours >= 1) return '${left.inHours} 小时后到期';
  return '${left.inMinutes} 分钟后到期';
}
