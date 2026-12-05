import 'dart:typed_data';

import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../scope.dart';
import '../sharing/publish_flow.dart';

/// Bottom sheet that walks one photo through the publish attempt: pick, begin,
/// upload, complete. Every step surfaces the server's own refusal message.
class PublishSheet extends StatefulWidget {
  const PublishSheet({super.key, required this.space});

  final Space space;

  static Future<bool?> open(BuildContext context, Space space) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
            _error = 'Photo access is needed to share. You can grant it in Settings.';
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
      setState(() => _error = 'That photo could not be read.');
      return;
    }
    setState(() => _bytes = bytes);
  }

  Future<void> _publish() async {
    final asset = _selected;
    final bytes = _bytes;
    final sharing = _sharing;
    if (asset == null || bytes == null || sharing == null || _publishing)
      return;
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
    final theme = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: 0.86,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Share today\'s photo',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_sharing != null && !_sharing!.canShare)
              Expanded(
                child: GalleryEmptyState(
                  icon: Icons.schedule,
                  title: 'Today\'s photo is already shared',
                  message: _sharing!.nextShareAt == null
                      ? 'The next window opens after the current 24 hours end.'
                      : 'The next window opens ${_formatWhen(_sharing!.nextShareAt!)}.',
                ),
              )
            else if (_error != null && _assets.isEmpty)
              Expanded(
                child: GalleryEmptyState(
                  icon: Icons.photo_library_outlined,
                  title: 'Photos unavailable',
                  message: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                ),
              )
            else ...[
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: _assets.length,
                  itemBuilder: (context, index) {
                    final asset = _assets[index];
                    final selected = _selected?.id == asset.id;
                    return GestureDetector(
                      onTap: () => _select(asset),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _AssetThumbnail(asset: asset),
                          if (selected)
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: GalleryColors.accent,
                                  width: 3,
                                ),
                                color: GalleryColors.accent.withValues(
                                  alpha: 0.15,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (_progress != null) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(value: _progress),
              ],
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _selected == null || _bytes == null || _publishing
                    ? null
                    : _publish,
                child: Text(_publishing ? 'Sharing…' : 'Share this photo'),
              ),
            ],
          ],
        ),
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
      future: asset.thumbnailDataWithSize(const ThumbnailSize(300, 300)),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          );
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
  return sameDay ? 'today at $clock' : '${local.day}/${local.month} at $clock';
}
