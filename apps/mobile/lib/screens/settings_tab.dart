import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../sharing/auto_share.dart';
import 'publish_sheet.dart';

/// "我的分享设置" bottom sheet from the prototype. It only controls the current
/// member's sharing mode/quota; members and invites live in the space sheet.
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
      final sharing = await GalleryScope.of(context).api.client
          .sharing(widget.space.id);
      if (mounted) setState(() => _sharing = sharing);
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

  Future<void> _switchMode(String mode) async {
    final current = _sharing;
    if (current == null || current.mode == mode || _saving) return;
    if (mode == 'automatic') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(GalleryRadii.sheet),
          ),
          title: const Text('开启自动随机分享？'),
          content: Text(
            '开启后，系统会在满足 24 小时间隔且网络可用时，'
            '从你已授权的手机相册随机选择 1 张照片发布到「${widget.space.name}」。'
            '照片保留 168 小时后自动清除，手机原图不受影响。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认开启'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _patch(mode: mode);
  }

  Future<void> _openManualPicker() async {
    final published = await PublishSheet.open(context, widget.space);
    if (published == true && mounted) Navigator.pop(context);
  }

  Future<void> _runAutoNow() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final photo = await AutoShare(GalleryScope.of(context).api.client)
          .shareIfDue(widget.space);
      if (!mounted) return;
      if (photo != null) {
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('当前没有可分享的照片或仍在冷却中。')));
        await _load();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('自动分享失败：$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GallerySheetPanel(
      title: '我的分享设置',
      onClose: () => Navigator.pop(context),
      maxHeightFactor: 0.9,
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
    final canShare = !sharing.paused && sharing.canShare;
    final automatic = sharing.mode == 'automatic';
    final nextText = _formatRemaining(sharing.nextShareAt);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Text(
          '${widget.space.name} · 仅影响本人',
          style: const TextStyle(
            fontSize: 12,
            color: GalleryColors.inkSecondary,
          ),
        ),
        const SizedBox(height: 14),
        _ModeSegmented(
          automatic: automatic,
          disabled: _saving,
          onManual: () => _switchMode('manual'),
          onAutomatic: () => _switchMode('automatic'),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: GalleryColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GalleryColors.borderHairline),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '24 小时发布名额',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sharing.lastPublishedAt == null
                          ? '尚未在此空间发布过照片'
                          : '上次成功：${_formatWhen(sharing.lastPublishedAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: GalleryColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              GalleryStatusPill(
                label: canShare ? '当前可分享' : '$nextText后',
                icon: canShare ? Icons.check_circle_outline : Icons.schedule,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!automatic) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: GalleryColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(GalleryRadii.input),
            ),
            child: const Text(
              '手动模式下始终等待你主动选图，不会在后台自动随机代发。',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: GalleryColors.inkSecondary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: canShare ? _openManualPicker : null,
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
            label: Text(canShare ? '从手机相册选择今日照片' : '冷却中（$nextText后可分享）'),
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: GalleryColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: GalleryColors.borderHairline),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: sharing.paused,
                  onChanged: _saving ? null : (value) => _patch(paused: value),
                  title: const Text('暂停我的自动分享'),
                  subtitle: const Text('暂停后不再抽图，既有照片与其他成员不受影响'),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: sharing.autoLocation,
                  onChanged: _saving
                      ? null
                      : (value) => _patch(autoLocation: value),
                  title: const Text('自动共享照片拍摄位置'),
                  subtitle: const Text('默认关闭；关闭时随机照片仅进时间线、不打点'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '选择自动抽图相册（可多选去重）',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: GalleryColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: GalleryColors.borderHairline),
            ),
            child: const Row(
              children: [
                Icon(Icons.photo_library_outlined, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '系统相册（已授权范围）',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '仅抽取已授权的可读静态图片；多相册重复照片自动去重，并排除上次分享的同一张。',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: GalleryColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: canShare && !_saving ? _runAutoNow : null,
            icon: const Icon(Icons.shuffle, size: 18),
            label: Text(
              sharing.paused
                  ? '已暂停自动分享'
                  : canShare
                  ? '立即执行本轮自动抽图'
                  : '冷却中（$nextText后可分享）',
            ),
          ),
        ],
        if (sharing.lastError != null) ...[
          const SizedBox(height: 14),
          Text(
            sharing.lastError!,
            style: const TextStyle(fontSize: 12, color: GalleryColors.danger),
          ),
        ],
      ],
    );
  }
}

class _ModeSegmented extends StatelessWidget {
  const _ModeSegmented({
    required this.automatic,
    required this.disabled,
    required this.onManual,
    required this.onAutomatic,
  });

  final bool automatic;
  final bool disabled;
  final VoidCallback onManual;
  final VoidCallback onAutomatic;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: GalleryColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: '手动自选',
              active: !automatic,
              onPressed: disabled ? null : onManual,
            ),
          ),
          Expanded(
            child: _SegmentButton(
              label: '自动随机',
              active: automatic,
              onPressed: disabled ? null : onAutomatic,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.active,
    required this.onPressed,
  });

  final String label;
  final bool active;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? GalleryColors.surfaceElevated : Colors.transparent,
      borderRadius: BorderRadius.circular(GalleryRadii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GalleryRadii.pill),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x14171717),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: active
                  ? GalleryColors.inkPrimary
                  : GalleryColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

String _formatWhen(DateTime? when) {
  if (when == null) return '尚未发布';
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

String _formatRemaining(DateTime? next) {
  if (next == null) return '可分享';
  final left = next.difference(DateTime.now().toUtc());
  if (left.isNegative) return '可分享';
  if (left.inHours >= 1) return '${left.inHours} 小时';
  if (left.inMinutes >= 1) return '${left.inMinutes} 分钟';
  return '${left.inSeconds} 秒';
}
