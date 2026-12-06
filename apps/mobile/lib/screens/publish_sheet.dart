import 'dart:typed_data';

import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:photo_manager/photo_manager.dart' hide LatLng;

import '../scope.dart';
import '../sharing/album_sources.dart';
import '../sharing/publish_flow.dart';
import '../widgets/location_sheet.dart';

/// Select-and-publish flow presented as a 24px bottom sheet.
class PublishSheet extends StatefulWidget {
  const PublishSheet({super.key, required this.space});

  final Space space;

  static Future<bool?> open(BuildContext context, Space space) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => PublishSheet(space: space),
    );
  }

  @override
  State<PublishSheet> createState() => _PublishSheetState();
}

class _PublishSheetState extends State<PublishSheet> {
  SharingState? _sharing;
  static const _pageSize = 30;
  final _galleryScroll = ScrollController();
  List<AssetEntity> _assets = const [];
  AssetPathEntity? _album;
  int _page = 1;
  bool _hasMore = false;
  bool _loadingMore = false;
  AssetEntity? _selected;
  Uint8List? _bytes;
  bool _loading = true;
  bool _publishing = false;
  String? _error;
  bool _preview = false;
  int _selection = 0;
  LatLng? _location;
  String _locationSource = 'exif';

  @override
  void initState() {
    super.initState();
    _galleryScroll.addListener(() {
      if (_galleryScroll.position.extentAfter < 250) _loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = GalleryScope.of(context).api.client;
    try {
      final permission = await PhotoManager.requestPermissionExtend(
        requestOption: photoReadPermission,
      );
      if (!permission.hasAccess) {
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
      final album = albums.firstOrNull;
      final assets =
          await album?.getAssetListPaged(page: 0, size: _pageSize) ??
          <AssetEntity>[];
      final sharing = await api.sharing(widget.space.id);
      if (!mounted) return;
      setState(() {
        _assets = assets;
        _album = album;
        _page = 1;
        _hasMore = assets.length == _pageSize;
        _sharing = sharing;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final album = _album;
    if (album == null || !_hasMore || _loadingMore) return;
    _loadingMore = true;
    try {
      final assets = await album.getAssetListPaged(
        page: _page,
        size: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _assets = [..._assets, ...assets];
        _hasMore = assets.length == _pageSize;
        _page++;
      });
    } on Exception {
      if (mounted) setState(() => _error = '无法加载更多照片，请重试。');
    } finally {
      _loadingMore = false;
    }
  }

  @override
  void dispose() {
    _galleryScroll.dispose();
    super.dispose();
  }

  Future<void> _select(AssetEntity asset) async {
    final selection = ++_selection;
    setState(() {
      _selected = asset;
      _bytes = null;
      _error = null;
      _location = null;
      _locationSource = 'exif';
    });
    try {
      final bytes = await asset.originBytes;
      if (!mounted || selection != _selection) return;
      if (bytes == null || bytes.isEmpty) {
        setState(() => _error = '无法读取这张照片，请选择另一张。');
        return;
      }
      LatLng? point;
      if (_sharing?.autoLocation == true) {
        try {
          final location = await asset.latlngAsync();
          if (location != null &&
              (location.latitude != 0 || location.longitude != 0)) {
            point = LatLng(location.latitude, location.longitude);
          }
        } on Exception {
          // Location metadata may be unavailable when photo access is limited.
        }
      }
      if (!mounted || selection != _selection) return;
      setState(() {
        _bytes = bytes;
        _location = point;
      });
    } on Exception {
      if (mounted && selection == _selection) {
        setState(() => _error = '无法读取这张照片，请选择另一张。');
      }
    }
  }

  Future<void> _pickLocation() async {
    final point = await LocationSheet.open(context, initial: _location);
    if (point == null || !mounted) return;
    setState(() {
      _location = point;
      _locationSource = 'manual';
    });
  }

  Future<void> _publish() async {
    final asset = _selected;
    final bytes = _bytes;
    final sharing = _sharing;
    if (asset == null ||
        bytes == null ||
        sharing == null ||
        _publishing ||
        !_preview) {
      return;
    }
    setState(() {
      _publishing = true;
      _error = null;
    });
    final api = GalleryScope.of(context).api.client;
    final point = _location;
    try {
      await publishAsset(
        api,
        spaceId: widget.space.id,
        sharing: sharing,
        asset: asset,
        bytes: bytes,
        confirmedLocation: point == null
            ? null
            : (
                latitude: point.latitude,
                longitude: point.longitude,
                source: _locationSource,
              ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on MediaTooLargeException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = '$error';
        });
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_publishing,
      child: GallerySheetPanel(
        title: _preview ? '发布前预览' : '选择今日照片',
        onClose: () {
          if (!_publishing) Navigator.pop(context);
        },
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
            : _assets.isEmpty
            ? const GalleryEmptyState(
                icon: Icons.photo_library_outlined,
                title: '没有可访问的照片',
                message: '请在设备相册添加照片，或在系统设置中调整照片访问范围。',
              )
            : _preview
            ? _buildPreview()
            : Column(
                children: [
                  Expanded(
                    child: GridView.builder(
                      controller: _galleryScroll,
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed:
                            _selected == null || _bytes == null || _publishing
                            ? null
                            : () => setState(() => _preview = true),
                        child: const Text('预览照片'),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildPreview() {
    final point = _location;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Image.memory(_bytes!, fit: BoxFit.contain),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                point == null
                    ? '将共享位置：无'
                    : '将共享位置：${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: _publishing ? null : _pickLocation,
                    child: Text(point == null ? '添加位置' : '修改选点'),
                  ),
                  if (point != null)
                    TextButton(
                      onPressed: _publishing
                          ? null
                          : () => setState(() => _location = null),
                      child: const Text('移除位置'),
                    ),
                ],
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: GalleryColors.danger),
                ),
              if (_publishing) const LinearProgressIndicator(),
              FilledButton(
                onPressed: _publishing ? null : _publish,
                child: Text(_publishing ? '正在分享…' : '确认发布'),
              ),
              TextButton(
                onPressed: _publishing
                    ? null
                    : () => setState(() {
                        _preview = false;
                        _error = null;
                      }),
                child: const Text('返回选图'),
              ),
            ],
          ),
        ),
      ],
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
