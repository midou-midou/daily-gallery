import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../widgets/photo_image.dart';
import 'location_picker_sheet.dart';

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

  Future<void> _editLocation() async {
    final photo = _photo;
    if (photo == null ||
        photo.author.id != GalleryScope.of(context).auth.userId) {
      return;
    }
    final result = await LocationPickerSheet.open(
      context,
      initialLocation: photo.location,
      title: photo.location == null ? '补充位置' : '修改位置',
    );
    if (result == null || !mounted) return;
    try {
      final updated = await GalleryScope.of(context).api.client.patchLocation(
        widget.space.id,
        photo.id,
        expectedVersion: photo.version,
        latitude: result.latitude,
        longitude: result.longitude,
        source: 'manual',
      );
      if (mounted) setState(() => _photo = updated);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存位置失败：$error')));
      }
    }
  }

  Future<void> _removeLocation() async {
    final photo = _photo;
    if (photo == null ||
        photo.location == null ||
        photo.author.id != GalleryScope.of(context).auth.userId) {
      return;
    }
    try {
      final updated = await GalleryScope.of(context).api.client.patchLocation(
        widget.space.id,
        photo.id,
        expectedVersion: photo.version,
        latitude: null,
        longitude: null,
      );
      if (mounted) {
        setState(() => _photo = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已移除位置：地图标记消失，时间线和有效期不变。')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('移除位置失败：$error')));
      }
    }
  }

  void _showLocationOnMap() {
    final location = _photo?.location;
    if (location == null) return;
    PhotoLocationMapSheet.open(context, location: location);
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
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
                                    ? '未共享位置（仅在时间线可见）'
                                    : '已共享位置 · ${photo.location!.latitude.toStringAsFixed(4)}, ${photo.location!.longitude.toStringAsFixed(4)}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (photo.location != null)
                              _LightboxPill(
                                icon: Icons.map_outlined,
                                label: '在地图定位',
                                onPressed: _showLocationOnMap,
                              ),
                            if (photo.author.id ==
                                GalleryScope.of(context).auth.userId)
                              _LightboxPill(
                                icon: Icons.place_outlined,
                                label: photo.location == null ? '补充位置' : '修改位置',
                                onPressed: _editLocation,
                              ),
                            if (photo.location != null &&
                                photo.author.id ==
                                    GalleryScope.of(context).auth.userId)
                              _LightboxPill(
                                icon: Icons.location_off_outlined,
                                label: '移除位置',
                                danger: true,
                                onPressed: _removeLocation,
                              ),
                            if (photo.author.id !=
                                GalleryScope.of(context).auth.userId)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  '仅照片作者本人可补充或移除位置',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12,
                                  ),
                                ),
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

class _LightboxPill extends StatelessWidget {
  const _LightboxPill({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: danger
          ? const Color(0x47DC2626)
          : Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(GalleryRadii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: danger ? const Color(0xFFFECACA) : Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: danger ? const Color(0xFFFECACA) : Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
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
