import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../scope.dart';
import 'profile_screen.dart';

/// Floating "私人空间与邀请" sheet opened from the space pill on both primary
/// pages. It keeps the timeline/map visible underneath while managing spaces.
class SpaceSwitcherSheet extends StatefulWidget {
  const SpaceSwitcherSheet({super.key, required this.currentSpace});

  final Space currentSpace;

  static Future<Space?> open(
    BuildContext context, {
    required Space currentSpace,
  }) {
    return showModalBottomSheet<Space>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SpaceSwitcherSheet(currentSpace: currentSpace),
    );
  }

  @override
  State<SpaceSwitcherSheet> createState() => _SpaceSwitcherSheetState();
}

class _SpaceSwitcherSheetState extends State<SpaceSwitcherSheet> {
  final _joinCode = TextEditingController();
  final _newSpaceName = TextEditingController();
  List<Space> _spaces = const [];
  List<Member> _members = const [];
  InviteView? _invite;
  Map<String, int> _photoCounts = const {};
  User? _user;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _joinCode.dispose();
    _newSpaceName.dispose();
    super.dispose();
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
      final spaces = await api.spaces();
      final members = await api.members(widget.currentSpace.id);
      final user = await api.bootstrap();
      final invite = widget.currentSpace.ownerId == user.id
          ? await api.invite(widget.currentSpace.id)
          : null;
      final counts = <String, int>{};
      for (final space in spaces) {
        try {
          counts[space.id] = (await api.timeline(space.id)).items.length;
        } catch (_) {
          counts[space.id] = 0;
        }
      }
      if (!mounted) return;
      setState(() {
        _spaces = spaces;
        _members = members;
        _invite = invite;
        _user = user;
        _photoCounts = counts;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _join() async {
    final code = _joinCode.text.trim().toUpperCase();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await GalleryScope.of(context).api.client.join(code: code);
      _joinCode.clear();
      await _load();
      if (mounted) setState(() => _message = '已加入空间，请在列表中切换。');
    } catch (error) {
      if (mounted) setState(() => _message = '加入失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final name = _newSpaceName.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final space = await GalleryScope.of(context).api.client.createSpace(name);
      if (!mounted) return;
      Navigator.pop(context, space);
    } catch (error) {
      if (mounted) setState(() => _message = '创建失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetInvite() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final invite = await GalleryScope.of(context).api.client
          .resetInvite(widget.currentSpace.id);
      if (mounted) {
        setState(() {
          _invite = invite;
          _message = '邀请已重置，旧邀请码立即失效。';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _message = '重置失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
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
        content: const Text('退出后将立即停止访问该空间；已分享照片按原 7 天有效期保留。'),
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
    setState(() => _busy = true);
    try {
      await GalleryScope.of(context).api.client
          .leaveSpace(widget.currentSpace.id);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _message = '离开失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _copyInvite() {
    final invite = _invite;
    if (invite == null) return;
    Clipboard.setData(
      ClipboardData(
        text:
            '邀请你加入 Daily Gallery 空间「${widget.currentSpace.name}」，'
            '邀请码：${invite.code}，链接：${invite.link}',
      ),
    );
    setState(() => _message = '已复制邀请码与链接。');
  }

  void _openProfile() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return GallerySheetPanel(
      title: '私人空间与邀请',
      onClose: () => Navigator.pop(context),
      maxHeightFactor: 0.92,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? GalleryEmptyState(
              title: '无法加载空间',
              message: _error!,
              actionLabel: '重试',
              onAction: _load,
              icon: Icons.cloud_off_outlined,
            )
          : _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final user = _user;
    final isOwner =
        widget.currentSpace.ownerId == GalleryScope.of(context).auth.userId;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        if (user != null)
          _Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _openProfile,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: GalleryColors.inkPrimary,
                      foregroundColor: GalleryColors.inkInverse,
                      child: Text(
                        user.displayName.isEmpty
                            ? '?'
                            : user.displayName.substring(0, 1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '我的 · ${user.displayName}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            user.email,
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
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 18),
        const Text(
          '已加入的空间（各空间名额与相册设置独立）',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: GalleryColors.inkSecondary,
          ),
        ),
        const SizedBox(height: 8),
        _Card(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              if (_spaces.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('当前未加入空间'),
                  ),
                )
              else
                for (var i = 0; i < _spaces.length; i++) ...[
                  _SpaceRow(
                    space: _spaces[i],
                    current: _spaces[i].id == widget.currentSpace.id,
                    isOwner:
                        _spaces[i].ownerId ==
                        GalleryScope.of(context).auth.userId,
                    photoCount: _photoCounts[_spaces[i].id] ?? 0,
                    onTap: () => Navigator.pop(context, _spaces[i]),
                  ),
                  if (i != _spaces.length - 1) const Divider(height: 1),
                ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: GalleryColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GalleryColors.borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '当前空间：${widget.currentSpace.name}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  GalleryStatusPill(label: isOwner ? '创建者' : '普通成员'),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '成员：${_members.map((m) => m.displayName).join('、')}',
                style: const TextStyle(
                  fontSize: 12,
                  color: GalleryColors.inkSecondary,
                ),
              ),
              if (_invite != null) ...[
                const SizedBox(height: 12),
                const Text('邀请码', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 4),
                SelectableText(
                  _invite!.code,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _invite!.link,
                  style: const TextStyle(
                    fontSize: 12,
                    color: GalleryColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _copyInvite,
                        icon: const Icon(Icons.copy_outlined, size: 16),
                        label: const Text('复制邀请'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isOwner && !_busy ? _resetInvite : null,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('重置邀请'),
                      ),
                    ),
                  ],
                ),
              ],
              if (!isOwner) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _leave,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: GalleryColors.danger,
                    side: BorderSide(
                      color: GalleryColors.danger.withValues(alpha: 0.28),
                    ),
                    backgroundColor: GalleryColors.dangerBackground,
                  ),
                  icon: const Icon(Icons.logout, size: 16),
                  label: Text('退出「${widget.currentSpace.name}」'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '通过邀请码加入空间',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _joinCode,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        hintText: '输入邀请码，如 DG7K9M',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy ? null : _join,
                    child: const Text('加入'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '创建新的私人空间',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newSpaceName,
                      maxLength: 24,
                      decoration: const InputDecoration(
                        hintText: '输入空间名称，如 东京秋游',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy ? null : _create,
                    child: const Text('创建'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(
            _message!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: GalleryColors.inkSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(14)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: GalleryColors.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GalleryColors.borderHairline),
      ),
      child: child,
    );
  }
}

class _SpaceRow extends StatelessWidget {
  const _SpaceRow({
    required this.space,
    required this.current,
    required this.isOwner,
    required this.photoCount,
    required this.onTap,
  });

  final Space space;
  final bool current;
  final bool isOwner;
  final int photoCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${space.name}${current ? ' · 当前' : ''}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${isOwner ? '创建者' : '成员'} · 7 天内 $photoCount 张',
                    style: const TextStyle(
                      fontSize: 12,
                      color: GalleryColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (current)
              const Icon(Icons.check_circle, size: 20)
            else
              const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}
