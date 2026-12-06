import 'dart:typed_data';

import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../scope.dart';
import '../sharing/publish_flow.dart';

/// Select-and-publish flow presented as a 24px bottom sheet.
class PublishSheet extends StatefulWidget {
  const PublishSheet({super.key, required this.space});

  final Space space;

  static Future<bool?> open(BuildContext context, Space space) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PublishSheet(space: space),
    );
  }

  @override
  State<PublishSheet> createState() => _PublishSheetState();
}

class _PublishSheetState extends State<PublishSheet> {
  SharingState? _sharing;
  List<AssetEntity> _assets = const [];
  AssetEntity? _selected;
  Uint8List? _bytes;
  bool _loading = true;
  bool _publishing = false;
  String? _error;
  double? _progress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (!permission.isAuth) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = '需要相册权限才能分享照片，请在系统设置中授权。';
          });
        }
        return;
      }
      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: true,
      );
      final assets = albums.isEmpty
          ? <AssetEntity>[]
          : await albums.first.getAssetListRange(start: 0, end: 30);
      final sharing = await GalleryScope.of(context).api.client
          .sharing(widget.space.id);
      if (!mounted) return;
      setState(() {
        _assets = assets;
        _sharing = sharing;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _select(AssetEntity asset) async {
    setState(() {
      _selected = asset;
      _bytes = null;
    });
    final bytes = await asset.originBytes;
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _error = '无法读取这张照片，请选择另一张。');
      return;
    }
    setState(() => _bytes = bytes);
  }

  Future<void> _publish() async {
    final asset = _selected;
    final bytes = _bytes;
    final sharing = _sharing;
    if (asset == null || bytes == null || sharing == null || _publishing) {
      return;
    }
    setState(() {
      _publishing = true;
      _error = null;
      _progress = 0;
    });
    final api = GalleryScope.of(context).api.client;
    try {
      await publishAsset(
        api,
        spaceId: widget.space.id,
        sharing: sharing,
        asset: asset,
        bytes: bytes,
        attachLocation: sharing.autoLocation,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on MediaTooLargeException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _progress = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = '$error';
          _progress = null;
        });
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GallerySheetPanel(
      title: '发今日照片',
      onClose: () => Navigator.pop(context),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _sharing != null && !_sharing!.canShare
          ? GalleryEmptyState(
              icon: Icons.schedule,
              title: '今天已经分享过了',
              message: _sharing!.nextShareAt == null
                  ? '当前 24 小时窗口结束后即可再次分享。'
                  : '下一次分享窗口：${_formatWhen(_sharing!.nextShareAt!)}。',
            )
          : _error != null && _assets.isEmpty
          ? GalleryEmptyState(
              icon: Icons.photo_library_outlined,
              title: '无法读取相册',
              message: _error!,
              actionLabel: '重试',
              onAction: _load,
            )
          : Column(
              children: [
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.82,
                        ),
                    itemCount: _assets.length,
                    itemBuilder: (context, index) {
                      final asset = _assets[index];
                      final selected = _selected?.id == asset.id;
                      return GestureDetector(
                        onTap: () => _select(asset),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              GalleryRadii.thumbnail,
                            ),
                            border: Border.all(
                              color: selected
                                  ? GalleryColors.inkPrimary
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _AssetThumbnail(asset: asset),
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? GalleryColors.inkPrimary
                                          : GalleryColors.surfaceElevated
                                                .withValues(alpha: 0.88),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: selected
                                            ? GalleryColors.inkPrimary
                                            : GalleryColors.borderStrong,
                                      ),
                                    ),
                                    child: selected
                                        ? const Icon(
                                            Icons.check,
                                            size: 16,
                                            color: GalleryColors.inkInverse,
                                          )
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: GalleryColors.danger,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (_progress != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: LinearProgressIndicator(value: _progress),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed:
                          _selected == null || _bytes == null || _publishing
                          ? null
                          : _publish,
                      child: Text(_publishing ? '正在分享…' : '分享这张照片'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _AssetThumbnail extends StatelessWidget {
  const _AssetThumbnail({required this.asset});

  final AssetEntity asset;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(const ThumbnailSize(500, 500)),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return const ColoredBox(color: GalleryColors.surfaceSubtle);
        }
        return Image.memory(bytes, fit: BoxFit.cover);
      },
    );
  }
}

String _formatWhen(DateTime when) {
  final local = when.toLocal();
  final now = DateTime.now();
  final sameDay =
      local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  final clock =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  return sameDay ? '今天 $clock' : '${local.day}/${local.month} $clock';
}
