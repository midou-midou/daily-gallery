import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import 'profile_screen.dart';
import 'space_screen.dart';

class SpacesScreen extends StatefulWidget {
  const SpacesScreen({super.key});

  @override
  State<SpacesScreen> createState() => _SpacesScreenState();
}

class _SpacesScreenState extends State<SpacesScreen> {
  Future<List<Space>>? _future;
  bool _wasCurrent = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    if (_future == null ||
        (isCurrent &&
            !_wasCurrent &&
            GalleryScope.of(context).auth.session != null)) {
      _future = _load()..ignore();
    }
    _wasCurrent = isCurrent;
  }

  Future<List<Space>> _load() => GalleryScope.of(context).api.client.spaces();

  Future<void> _refresh() async {
    if (GalleryScope.of(context).auth.session == null) return;
    final future = _load()..ignore();
    setState(() => _future = future);
    await future;
  }

  Future<void> _create() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.sheet),
        ),
        title: const Text('新建空间'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: '空间名称',
            hintText: '例如：周末小屋',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('创建'),
          ),
        ],
      ),
    );
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || !mounted) return;
    try {
      final space = await GalleryScope.of(context).api.client
          .createSpace(trimmed);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SpaceScreen(space: space)),
      );
    } catch (error) {
      if (mounted) _showError('创建空间失败', error);
    }
  }

  Future<void> _join() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.sheet),
        ),
        title: const Text('使用邀请码加入'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: '邀请码',
            hintText: 'ABCD2345',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('加入'),
          ),
        ],
      ),
    );
    final trimmed = code?.trim() ?? '';
    if (trimmed.isEmpty || !mounted) return;
    try {
      await GalleryScope.of(context).api.client
          .join(code: trimmed.toUpperCase());
      if (!mounted) return;
      await _refresh();
    } catch (error) {
      if (mounted) _showError('邀请码不可用', error);
    }
  }

  void _showError(String message, Object error) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$message：$error')));
  }

  void _openProfile() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的空间'),
        actions: [
          IconButton(
            onPressed: _join,
            icon: const Icon(Icons.qr_code_2_outlined),
            tooltip: '使用邀请码加入',
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GalleryIconCircleButton(
              icon: Icons.person_outline,
              tooltip: '我的',
              onPressed: _openProfile,
              subtle: true,
              size: 44,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Space>>(
          future: _future!,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 80),
                  GalleryEmptyState(
                    title: '无法加载空间',
                    message: '${snapshot.error}',
                    actionLabel: '重试',
                    onAction: _refresh,
                    icon: Icons.cloud_off_outlined,
                  ),
                ],
              );
            }
            final spaces = snapshot.data ?? const [];
            if (spaces.isEmpty) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                children: [
                  GalleryEmptyState(
                    title: '还没有空间',
                    message: '创建一个和亲友分享每日照片的私人空间，或使用邀请码加入。',
                    actionLabel: '新建空间',
                    onAction: _create,
                    icon: Icons.landscape_outlined,
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: _join,
                      icon: const Icon(Icons.qr_code_2_outlined, size: 18),
                      label: const Text('我已有邀请码'),
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: spaces.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index == spaces.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      onPressed: _create,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('新建空间'),
                    ),
                  );
                }
                final space = spaces[index];
                return Material(
                  color: GalleryColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(GalleryRadii.sheet),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(GalleryRadii.sheet),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SpaceScreen(space: space),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(GalleryRadii.sheet),
                        border: Border.all(color: GalleryColors.borderHairline),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: GalleryColors.inkPrimary,
                            foregroundColor: GalleryColors.inkInverse,
                            child: Text(
                              space.name.isEmpty
                                  ? '?'
                                  : space.name.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  space.name,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  space.ownerId ==
                                          GalleryScope.of(context).auth.userId
                                      ? '你是创建者'
                                      : '共享给你的空间',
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
                );
              },
            );
          },
        ),
      ),
    );
  }
}
