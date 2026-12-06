import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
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

  Future<void> _editLocation() async {
    final photo = _photo;
    if (photo == null ||
        photo.author.id != GalleryScope.of(context).auth.userId) {
      return;
    }
    final lat = TextEditingController(
      text: photo.location?.latitude.toString() ?? '',
    );
    final lng = TextEditingController(
      text: photo.location?.longitude.toString() ?? '',
    );
    final result = await showModalBottomSheet<({double lat, double lng})?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => GallerySheetPanel(
        title: photo.location == null ? '补充位置' : '修改位置',
        onClose: () => Navigator.pop(context),
        maxHeightFactor: 0.52,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 28,
          ),
          children: [
            const Text(
              '位置仅用于在这张照片上展示，不会开启实时定位，也不会改变发布时间或 168 小时有效期。',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: GalleryColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: lat,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: '纬度 Latitude'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: lng,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: '经度 Longitude'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                final latitude = double.tryParse(lat.text.trim());
                final longitude = double.tryParse(lng.text.trim());
                if (latitude == null || longitude == null) return;
                Navigator.pop(context, (lat: latitude, lng: longitude));
              },
              child: const Text('保存位置'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    try {
      final updated = await GalleryScope.of(context).api.client.patchLocation(
        widget.space.id,
        photo.id,
        expectedVersion: photo.version,
        latitude: result.lat,
        longitude: result.lng,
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
                                    ? '未共享位置'
                                    : '${photo.location!.latitude.toStringAsFixed(4)}, ${photo.location!.longitude.toStringAsFixed(4)}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            if (photo.author.id ==
                                GalleryScope.of(context).auth.userId)
                              TextButton(
                                onPressed: _editLocation,
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                ),
                                child: Text(
                                  photo.location == null ? '补充位置' : '修改位置',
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
