import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../scope.dart';
import '../widgets/location_sheet.dart';
import '../widgets/photo_image.dart';

/// Full-screen lightbox: dark stage, uncropped photo and author/location
/// actions. Only the author can add or edit a location.
class PhotoDetailScreen extends StatefulWidget {
  const PhotoDetailScreen({
    super.key,
    required this.space,
    required this.photoId,
  });

  final Space space;
  final String photoId;

  @override
  State<PhotoDetailScreen> createState() => _PhotoDetailScreenState();
}

class _PhotoDetailScreenState extends State<PhotoDetailScreen> {
  Photo? _photo;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final photo = await GalleryScope.of(context).api.client
          .photo(widget.space.id, widget.photoId);
      if (mounted) setState(() => _photo = photo);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  bool _savingLocation = false;

  Future<void> _editLocation(Photo photo, LatLng? initial) async {
    final point = await LocationSheet.open(context, initial: initial);
    if (point != null && mounted) await _saveLocation(photo, point);
  }

  Future<void> _saveLocation(Photo photo, LatLng? point) async {
    if (_savingLocation ||
        photo.author.id != GalleryScope.of(context).auth.userId) {
      return;
    }
    setState(() => _savingLocation = true);
    try {
      final updated = await GalleryScope.of(context).api.client.patchLocation(
        widget.space.id,
        photo.id,
        expectedVersion: photo.version,
        latitude: point?.latitude,
        longitude: point?.longitude,
        source: point == null ? null : 'manual',
      );
      if (mounted) setState(() => _photo = updated);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存位置失败：$error')));
      }
    } finally {
      if (mounted) setState(() => _savingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    final location = photo?.location;
    final point = location == null
        ? null
        : LatLng(location.latitude, location.longitude);
    final isAuthor = photo?.author.id == GalleryScope.of(context).auth.userId;
    final actionStyle = TextButton.styleFrom(foregroundColor: Colors.white);
    return Scaffold(
      backgroundColor: const Color(0xFF111111),
      body: SafeArea(
        child: _error != null
            ? const Center(
                child: Text(
                  '这张照片已不可访问。',
                  style: TextStyle(color: Colors.white70),
                ),
              )
            : photo == null
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        _LightboxCircleButton(
                          icon: Icons.close,
                          tooltip: '关闭',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const Spacer(),
                        Text(
                          _expiry(photo.expiresAt),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: PhotoImage(
                              spaceId: photo.spaceId,
                              photoId: photo.id,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00111111), Color(0xE6111111)],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: GalleryColors.inkInverse,
                              foregroundColor: GalleryColors.inkPrimary,
                              child: Text(
                                photo.author.displayName.isEmpty
                                    ? '?'
                                    : photo.author.displayName.substring(0, 1),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    photo.author.displayName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${_formatDate(photo.publishedAt)} · ${photo.mode == ShareMode.automatic ? '自动分享' : '手动自选'}',
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 16,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                photo.location == null
                                    ? '未共享位置'
                                    : '${photo.location!.latitude.toStringAsFixed(4)}, ${photo.location!.longitude.toStringAsFixed(4)}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            if (point != null)
                              TextButton(
                                onPressed: () => LocationSheet.open(
                                  context,
                                  initial: point,
                                  editable: false,
                                ),
                                style: actionStyle,
                                child: const Text('在地图定位'),
                              ),
                            if (isAuthor)
                              TextButton(
                                onPressed: _savingLocation
                                    ? null
                                    : () => _editLocation(photo, point),
                                style: actionStyle,
                                child: Text(point == null ? '补充位置' : '修改位置'),
                              ),
                            if (isAuthor && point != null)
                              TextButton(
                                onPressed: _savingLocation
                                    ? null
                                    : () => _saveLocation(photo, null),
                                style: actionStyle,
                                child: const Text('移除位置'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _LightboxCircleButton extends StatelessWidget {
  const _LightboxCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
      ),
    );
  }
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}

String _expiry(DateTime expiresAt) {
  final left = expiresAt.difference(DateTime.now().toUtc());
  if (left.isNegative) return '已到期';
  if (left.inHours >= 1) return '${left.inHours} 小时后到期';
  return '${left.inMinutes} 分钟后到期';
}
