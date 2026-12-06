import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../scope.dart';

/// Daily sharing settings presented as the prototype's 24px bottom sheet.
class SharingSettingsSheet extends StatefulWidget {
  const SharingSettingsSheet({super.key, required this.space});

  final Space space;

  static Future<void> open(BuildContext context, Space space) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SharingSettingsSheet(space: space),
    );
  }

  @override
  State<SharingSettingsSheet> createState() => _SharingSettingsSheetState();
}

class _SharingSettingsSheetState extends State<SharingSettingsSheet> {
  SharingState? _sharing;
  List<Member> _members = const [];
  InviteView? _invite;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final api = GalleryScope.of(context).api.client;
      final results = await Future.wait([
        api.sharing(widget.space.id),
        api.members(widget.space.id),
        api.invite(widget.space.id),
      ]);
      if (!mounted) return;
      setState(() {
        _sharing = results[0] as SharingState;
        _members = results[1] as List<Member>;
        _invite = results[2] as InviteView;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _patch({bool? paused, bool? autoLocation, String? mode}) async {
    final current = _sharing;
    if (current == null || _saving) return;
    setState(() => _saving = true);
    try {
      final next = await GalleryScope.of(context).api.client.patchSharing(
        widget.space.id,
        expectedRevision: current.revision,
        paused: paused,
        autoLocation: autoLocation,
        mode: mode,
      );
      if (mounted) setState(() => _sharing = next);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('设置已在别处更新，正在重新加载。')));
      await _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetInvite() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.sheet),
        ),
        title: const Text('更换邀请码？'),
        content: const Text('当前邀请码和链接会立即失效。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('更换'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final invite = await GalleryScope.of(context).api.client
          .resetInvite(widget.space.id);
      if (mounted) setState(() => _invite = invite);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('更换邀请码失败：$error')));
      }
    }
  }

  Future<void> _leave() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.sheet),
        ),
        title: const Text('离开这个空间？'),
        content: const Text('你的照片会保留到到期，但你将停止分享并失去访问权限。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('离开'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await GalleryScope.of(context).api.client.leaveSpace(widget.space.id);
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('离开空间失败：$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GallerySheetPanel(
      title: '每日分享设置',
      onClose: () => Navigator.pop(context),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? GalleryEmptyState(
              title: '无法加载分享设置',
              message: _error!,
              actionLabel: '重试',
              onAction: _load,
              icon: Icons.cloud_off_outlined,
            )
          : _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final sharing = _sharing!;
    final theme = Theme.of(context);
    final isOwner =
        widget.space.ownerId == GalleryScope.of(context).auth.userId;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: GalleryColors.surface,
            borderRadius: BorderRadius.circular(GalleryRadii.sheet),
            border: Border.all(color: GalleryColors.borderHairline),
          ),
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: !sharing.paused,
                onChanged: _saving ? null : (value) => _patch(paused: !value),
                title: const Text('每日自动分享'),
                subtitle: Text(
                  sharing.paused
                      ? '已暂停，不会自动分享任何照片。'
                      : sharing.canShare
                      ? '今天可以分享一张照片。'
                      : '下一次分享窗口：${_formatWhen(sharing.nextShareAt)}。',
                ),
              ),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: sharing.autoLocation,
                onChanged: _saving
                    ? null
                    : (value) => _patch(autoLocation: value),
                title: const Text('携带拍摄位置'),
                subtitle: const Text('仅对带 GPS 信息的照片添加位置，不会实时定位。'),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  const Expanded(child: Text('分享模式')),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'manual', label: Text('手动')),
                      ButtonSegment(value: 'automatic', label: Text('自动')),
                    ],
                    selected: {sharing.mode},
                    onSelectionChanged: _saving
                        ? null
                        : (values) => _patch(mode: values.first),
                  ),
                ],
              ),
              if (sharing.lastError != null) ...[
                const SizedBox(height: 12),
                Text(
                  sharing.lastError!,
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(
              child: Text(
                '邀请成员',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(onPressed: _resetInvite, child: const Text('更换邀请码')),
          ],
        ),
        if (_invite != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: GalleryColors.surface,
              borderRadius: BorderRadius.circular(GalleryRadii.thumbnail),
              border: Border.all(color: GalleryColors.borderHairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('邀请码', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        _invite!.code,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 4,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '复制邀请码',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: _invite!.code),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('邀请码已复制')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _invite!.link,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: GalleryColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        const Text(
          '成员',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final member in _members)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: GalleryColors.inkPrimary,
              foregroundColor: GalleryColors.inkInverse,
              child: Text(
                member.displayName.isEmpty
                    ? '?'
                    : member.displayName.substring(0, 1).toUpperCase(),
              ),
            ),
            title: Text(member.displayName),
            subtitle: Text(member.role == 'owner' ? '创建者' : '成员'),
            trailing: member.id == GalleryScope.of(context).auth.userId
                ? const GalleryStatusPill(label: '我')
                : null,
          ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: isOwner ? null : _leave,
          style: OutlinedButton.styleFrom(
            foregroundColor: GalleryColors.danger,
            side: BorderSide(
              color: GalleryColors.danger.withValues(alpha: 0.28),
            ),
            backgroundColor: GalleryColors.dangerBackground,
          ),
          icon: const Icon(Icons.logout, size: 18),
          label: Text(isOwner ? '创建者不能离开自己的空间' : '离开空间'),
        ),
      ],
    );
  }
}

String _formatWhen(DateTime? when) {
  if (when == null) return '稍后';
  final local = when.toLocal();
  final now = DateTime.now();
  final clock =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return '今天 $clock';
  }
  return '${local.day}/${local.month} $clock';
}
