import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../widgets/photo_image.dart';
import 'photo_detail_screen.dart';

/// Timeline home: space selector, daily sharing status card and a vertical
/// 168-hour photo stream grouped by day.
class TimelineTab extends StatefulWidget {
  const TimelineTab({
    super.key,
    required this.space,
    required this.onOpenSpaces,
    required this.onOpenSettings,
    required this.onOpenProfile,
    required this.onPublish,
  });

  final Space space;
  final VoidCallback onOpenSpaces;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenProfile;
  final VoidCallback onPublish;

  @override
  State<TimelineTab> createState() => _TimelineTabState();
}

class _TimelineTabState extends State<TimelineTab> {
  final _scroll = ScrollController();
  final _items = <Photo>[];
  SharingState? _sharing;
  String? _cursor;
  bool _loading = false;
  bool _firstLoad = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 500) {
        _loadMore();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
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
      final api = GalleryScope.of(context).api.client;
      final page = await api.timeline(widget.space.id, cursor: cursor);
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

  Future<void> _loadSharing() async {
    try {
      final sharing = await GalleryScope.of(context).api.client
          .sharing(widget.space.id);
      if (mounted) setState(() => _sharing = sharing);
    } catch (_) {
      // The timeline remains usable when sharing status is unavailable.
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _items.clear();
      _cursor = null;
      _firstLoad = true;
      _error = null;
    });
    await Future.wait([_loadMore(), _loadSharing()]);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        edgeOffset: 8,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            16,
            8,
            16,
            GallerySpacing.timelineBottomPadding,
          ),
          children: [
            _TimelineHeader(
              space: widget.space,
              photoCount: _items.length,
              onOpenSpaces: widget.onOpenSpaces,
              onOpenSettings: widget.onOpenSettings,
              onOpenProfile: widget.onOpenProfile,
            ),
            const SizedBox(height: 20),
            _ShareStatusCard(
              sharing: _sharing,
              onOpenSettings: widget.onOpenSettings,
              onPublish: widget.onPublish,
            ),
            const SizedBox(height: 24),
            if (_firstLoad && _loading)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_firstLoad && _error != null)
              GalleryEmptyState(
                title: '无法加载时间线',
                message: '$_error',
                actionLabel: '重试',
                onAction: _refresh,
                icon: Icons.cloud_off_outlined,
              )
            else if (_items.isEmpty)
              GalleryEmptyState(
                title: '这个空间还没有照片',
                message: '本周 0 张有效照片。分享今天的一张照片，开始属于你们的每日记录。',
                actionLabel: '发今日照片',
                onAction: widget.onPublish,
                icon: Icons.wb_sunny_outlined,
              )
            else
              ..._buildGroups(context),
            if (!_firstLoad && _loading)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroups(BuildContext context) {
    final groups = <String, List<Photo>>{};
    for (final photo in _items) {
      groups.putIfAbsent(_groupLabel(photo.publishedAt), () => []).add(photo);
    }
    final widgets = <Widget>[];
    groups.forEach((label, photos) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Text(
                '${photos.length} 张',
                style: const TextStyle(
                  fontSize: 12,
                  color: GalleryColors.inkMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      );
      for (final photo in photos) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: _TimelinePhotoCard(
              space: widget.space,
              photo: photo,
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PhotoDetailScreen(
                      space: widget.space,
                      photoId: photo.id,
                    ),
                  ),
                );
                if (mounted) await _refresh();
              },
            ),
          ),
        );
      }
    });
    return widgets;
  }
}

class _TimelineHeader extends StatelessWidget {
  const _TimelineHeader({
    required this.space,
    required this.photoCount,
    required this.onOpenSpaces,
    required this.onOpenSettings,
    required this.onOpenProfile,
  });

  final Space space;
  final int photoCount;
  final VoidCallback onOpenSpaces;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final initial = space.name.isEmpty ? '?' : space.name.substring(0, 1);
    return Row(
      children: [
        Expanded(
          child: Material(
            color: GalleryColors.surfaceElevated,
            borderRadius: BorderRadius.circular(GalleryRadii.pill),
            child: InkWell(
              borderRadius: BorderRadius.circular(GalleryRadii.pill),
              onTap: onOpenSpaces,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(GalleryRadii.pill),
                  border: Border.all(color: GalleryColors.borderHairline),
                  boxShadow: GalleryShadows.card,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      height: 30,
                      child: Stack(
                        children: [
                          _AvatarDot(label: initial),
                          Positioned(
                            left: 16,
                            child: _AvatarDot(
                              label: '•',
                              background: GalleryColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            space.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          Text(
                            '7 天内有效 · $photoCount 张',
                            style: const TextStyle(
                              fontSize: 11,
                              color: GalleryColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GalleryIconCircleButton(
          icon: Icons.tune,
          tooltip: '每日分享设置',
          onPressed: onOpenSettings,
          statusColor: GalleryColors.success,
        ),
        const SizedBox(width: 8),
        GalleryIconCircleButton(
          icon: Icons.person_outline,
          tooltip: '我的',
          onPressed: onOpenProfile,
        ),
      ],
    );
  }
}

class _AvatarDot extends StatelessWidget {
  const _AvatarDot({
    required this.label,
    this.background = GalleryColors.inkPrimary,
  });

  final String label;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: Border.all(color: GalleryColors.surfaceElevated, width: 2),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: GalleryColors.inkInverse,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ShareStatusCard extends StatelessWidget {
  const _ShareStatusCard({
    required this.sharing,
    required this.onOpenSettings,
    required this.onPublish,
  });

  final SharingState? sharing;
  final VoidCallback onOpenSettings;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final state = sharing;
    final paused = state?.paused == true;
    final mode = state?.mode == 'automatic' ? '自动随机' : '手动自选';
    final status = state == null
        ? '正在读取分享状态…'
        : paused
        ? '已暂停，不会自动分享'
        : state.canShare
        ? '今天还没有分享，选一张照片吧'
        : '下一次分享窗口 ${_formatWhen(state.nextShareAt)}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GalleryColors.surfaceElevated,
        borderRadius: BorderRadius.circular(GalleryRadii.sheet),
        border: Border.all(color: GalleryColors.borderHairline),
        boxShadow: GalleryShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GalleryStatusPill(
                label: paused ? '已暂停' : mode,
                icon: paused ? Icons.pause_circle_outline : Icons.bolt,
              ),
              const Spacer(),
              Text(
                state?.lastPublishedAt == null
                    ? '尚未分享'
                    : '上次 ${_formatWhen(state!.lastPublishedAt)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: GalleryColors.inkSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '我的每日分享',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      status,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: GalleryColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: state?.canShare == true ? onPublish : onOpenSettings,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                child: Text(state?.canShare == true ? '去分享' : '设置'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelinePhotoCard extends StatelessWidget {
  const _TimelinePhotoCard({
    required this.space,
    required this.photo,
    required this.onTap,
  });

  final Space space;
  final Photo photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final left = photo.expiresAt.difference(DateTime.now().toUtc());
    final expiring = left.inHours <= 12;
    final isMine = photo.author.id == GalleryScope.of(context).auth.userId;
    return Container(
      decoration: BoxDecoration(
        color: GalleryColors.surfaceElevated,
        borderRadius: BorderRadius.circular(GalleryRadii.card),
        border: Border.all(color: GalleryColors.borderHairline),
        boxShadow: GalleryShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 4 / 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Material(
                  color: GalleryColors.surfaceSubtle,
                  child: InkWell(
                    onTap: onTap,
                    child: PhotoImage(
                      spaceId: space.id,
                      photoId: photo.id,
                      thumbnail: true,
                    ),
                  ),
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: expiring
                          ? GalleryColors.danger.withValues(alpha: 0.86)
                          : GalleryColors.inkPrimary.withValues(alpha: 0.56),
                      borderRadius: BorderRadius.circular(GalleryRadii.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.schedule,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _expiryLabel(left),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: GalleryColors.inkPrimary,
                  foregroundColor: GalleryColors.inkInverse,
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
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              photo.author.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GalleryStatusPill(
                            label: photo.mode == ShareMode.automatic
                                ? '自动'
                                : '自选',
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_formatClock(photo.publishedAt)} · 7 天内可见',
                        style: const TextStyle(
                          fontSize: 12,
                          color: GalleryColors.inkMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  constraints: const BoxConstraints(maxWidth: 136),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: photo.location == null
                        ? Colors.transparent
                        : GalleryColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(GalleryRadii.pill),
                    border: photo.location == null && isMine
                        ? Border.all(color: GalleryColors.borderStrong)
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        photo.location == null
                            ? Icons.add_location_alt_outlined
                            : Icons.place_outlined,
                        size: 14,
                        color: GalleryColors.inkSecondary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          photo.location == null
                              ? (isMine ? '补充位置' : '未共享位置')
                              : '已共享位置',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _groupLabel(DateTime utc) {
  final local = utc.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return '24 小时内';
  if (days == 1) return '昨天 · 1 天前';
  return '$days 天前';
}

String _expiryLabel(Duration left) {
  if (left.isNegative) return '已到期';
  if (left.inHours >= 1) return '${left.inHours} 小时后到期';
  return '${left.inMinutes} 分钟后到期';
}

String _formatClock(DateTime utc) {
  final local = utc.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _formatWhen(DateTime? value) {
  if (value == null) return '稍后';
  final local = value.toLocal();
  final now = DateTime.now();
  final clock = _formatClock(value);
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return '今天 $clock';
  }
  return '${local.day}/${local.month} $clock';
}
