import 'dart:async';
import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../scope.dart';
import '../widgets/photo_image.dart';
import 'photo_detail_screen.dart';

/// Full-bleed Earth/Map page. The visual language follows the prototype:
/// white circular controls, yellow-ringed photo markers and floating cards.
class MapTab extends StatefulWidget {
  const MapTab({
    super.key,
    required this.space,
    required this.active,
    required this.onOpenSettings,
    required this.onOpenSpaces,
    required this.onBack,
    required this.onOpenProfile,
  });

  final Space space;
  final bool active;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenSpaces;
  final VoidCallback onBack;
  final VoidCallback onOpenProfile;

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  WebViewController? _controller;
  List<Photo> _photos = const [];
  bool _ready = false;
  bool _loading = true;
  bool _focused = false;
  Object? _error;
  Photo? _selected;
  String _zoomLabel = 'Lv.19.0';
  String _altitude = '';
  String _coordinates = '';
  bool _globe = false;
  bool _tilted = true;
  double? _lastViewportWidth;
  double? _lastViewportHeight;

  @override
  void initState() {
    super.initState();
    if (widget.active) _activate();
  }

  @override
  void didUpdateWidget(MapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) _activate();
  }

  void _activate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active) return;
      if (_controller == null) unawaited(_initializeMap());
      unawaited(_load());
    });
  }

  Future<void> _initializeMap() async {
    try {
      final (html, engine) = await (
        rootBundle.loadString('assets/map.html'),
        rootBundle.loadString('assets/globe.js'),
      ).wait;
      if (!mounted) return;
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        'GalleryMap',
        onMessageReceived: _onMessage,
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) => request.url == 'about:blank'
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => _ready = true);
            unawaited(_syncPhotos());
          },
        ),
      );
      if (!mounted) return;
      setState(() => _controller = controller);
      await controller.loadHtmlString(
        html.replaceFirst('/* GLOBE_ENGINE */', engine),
      );
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _run(String command) async {
    if (!_ready) return;
    try {
      await _controller?.runJavaScript(command);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _syncPhotos() async {
    if (!_ready) return;
    final coordinates = [
      for (final photo in _photos)
        {
          'id': photo.id,
          'location': {
            'lat': photo.location!.latitude,
            'lng': photo.location!.longitude,
          },
        },
    ];
    final focus = !_focused && _photos.isNotEmpty;
    _focused = _focused || focus;
    await _run(
      'window.galleryMap.setPhotos(${jsonEncode(coordinates)}, $focus)',
    );
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = GalleryScope.of(context).api.client;
      final photos = <Photo>[];
      String? cursor;
      do {
        final page = await api.mapPhotos(
          widget.space.id,
          bbox: '-180,-90,180,90',
          cursor: cursor,
        );
        if (!mounted) return;
        photos.addAll(page.items.where((photo) => photo.location != null));
        cursor = page.nextCursor;
      } while (cursor != null);
      photos.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
      setState(() => _photos = photos);
      await _syncPhotos();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onMessage(JavaScriptMessage event) {
    if (!mounted) return;
    final message = jsonDecode(event.message) as Map<String, dynamic>;
    if (message['ids'] case final List<dynamic> ids) {
      final photos = _photos.where((photo) => ids.contains(photo.id)).toList();
      if (photos.length == 1) _selectPhoto(photos.single);
      if (photos.length > 1) unawaited(_openCluster(photos));
    } else if (message['dismiss'] == true) {
      if (_selected != null) setState(() => _selected = null);
    } else {
      setState(() {
        _zoomLabel = message['zoom'] as String;
        _altitude = message['altitude'] as String;
        _coordinates = message['coords'] as String;
        _globe = message['globe'] == true;
        _tilted = message['tilted'] == true;
      });
    }
  }

  void _selectPhoto(Photo photo) {
    setState(() => _selected = photo);
    unawaited(_run('window.galleryMap.focus(${jsonEncode(photo.id)})'));
  }

  Future<void> _openDetail(Photo photo) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PhotoDetailScreen(space: widget.space, photoId: photo.id),
      ),
    );
    if (!mounted) return;
    setState(() => _selected = null);
    await _load();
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
    final controller = _controller;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (controller != null)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final height = constraints.maxHeight;
                if (width > 0 &&
                    height > 0 &&
                    (width != _lastViewportWidth ||
                        height != _lastViewportHeight)) {
                  _lastViewportWidth = width;
                  _lastViewportHeight = height;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    unawaited(
                      _run(
                        'window.galleryMap.resize(${width.round()}, ${height.round()})',
                      ),
                    );
                  });
                }
                return SizedBox.expand(
                  child: WebViewWidget(controller: controller),
                );
              },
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
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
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
                            ' · ${_photos.length} 张 · $_zoomLabel',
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
        ),
        Positioned(
          right: 16,
          bottom: _selected == null ? 108 : 252,
          child: Column(
            children: [
              _MapSquareButton(
                label: _globe ? '19级' : null,
                icon: _globe ? null : Icons.public_outlined,
                active: _globe,
                onPressed: () => _run('window.galleryMap.toggle()'),
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: _tilted ? Icons.view_in_ar : Icons.map_outlined,
                active: _tilted,
                onPressed: () => _run('window.galleryMap.tilt()'),
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: Icons.add,
                onPressed: () => _run('window.galleryMap.zoom(1)'),
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: Icons.remove,
                onPressed: () => _run('window.galleryMap.zoom(-1)'),
              ),
              const SizedBox(height: 8),
              _MapSquareButton(
                icon: Icons.fit_screen,
                onPressed: () => _run('window.galleryMap.fit()'),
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
                    '$_zoomLabel · $_altitude · $_coordinates',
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
        if (!_loading && _error != null)
          Positioned(
            left: 20,
            right: 76,
            top: MediaQuery.sizeOf(context).height * 0.32,
            child: _MapStateCard(
              icon: Icons.cloud_off_outlined,
              title: '地图暂时无法加载',
              message: '请检查网络后重试，或直接返回时间线。',
              onRetry: () {
                if (!_ready) unawaited(_initializeMap());
                unawaited(_load());
              },
              onBack: widget.onBack,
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
