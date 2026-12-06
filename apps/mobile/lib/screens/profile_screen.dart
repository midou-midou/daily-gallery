import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../profile/app_info.dart';
import '../scope.dart';
import '../widgets/account_ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.appInfoSource = const BuildTimeAppInfoSource(),
    this.loadProfile,
    this.onLogout,
  });

  final AppInfoSource appInfoSource;

  /// Test seams. Production uses the authenticated GalleryScope.
  final Future<User> Function()? loadProfile;
  final Future<void> Function()? onLogout;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<User>? _profile;
  late Future<AppInfo> _appInfo;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _appInfo = widget.appInfoSource.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _profile ??= _loadProfile();
  }

  Future<User> _loadProfile() {
    final future =
        widget.loadProfile?.call() ??
        GalleryScope.of(context).api.client.bootstrap();
    // A retry can fail before FutureBuilder subscribes on the next frame.
    // Mark it observed; FutureBuilder still renders the error state.
    future.ignore();
    return future;
  }

  void _retry() {
    setState(() {
      _profile = _loadProfile();
    });
  }

  Future<void> _confirmSignOut() async {
    if (_signingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            const Expanded(child: Text('退出当前设备登录？')),
            IconButton(
              tooltip: '取消退出',
              onPressed: () => Navigator.pop(context, false),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        content: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('退出后将立即结束本机登录会话并返回登录页，清除本机缓存的个人资料与私有照片访问状态，并停止本机以当前账号发起新的分享。'),
            SizedBox(height: 12),
            Text(
              '你的账户、已加入的空间、已成功发布的照片以及其他设备上的登录均不会受到影响。',
              style: accountCaption,
            ),
          ],
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: FilledButton.styleFrom(backgroundColor: accountDanger),
                  child: const Text('确认退出'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    final navigator = Navigator.of(context);
    try {
      final logout =
          widget.onLogout ?? () => GalleryScope.of(context).auth.signOut();
      final pending = logout();
      if (mounted && widget.onLogout == null) {
        navigator.popUntil((route) => route.isFirst);
      }
      await pending;
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: AccountPageHeader(title: '我的', backLabel: '关闭我的页面并返回'),
              ),
              const Divider(height: 1, color: accountBorder),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 56),
                  children: [
                    const _SectionLabel('个人信息'),
                    FutureBuilder(
                      future: _profile,
                      builder: (_, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const AccountCard(child: _ProfileSkeleton());
                        }
                        if (snapshot.hasError || !snapshot.hasData) {
                          return AccountCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const AccountNotice(
                                  '暂时无法读取个人信息，请检查网络后重试。',
                                  error: true,
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: _retry,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('重试读取个人信息'),
                                ),
                              ],
                            ),
                          );
                        }
                        final data = snapshot.requireData;
                        return AccountCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 26,
                                    backgroundColor: accountInk,
                                    foregroundColor: Colors.white,
                                    child: Text(
                                      data.displayName.characters.lastOrNull ??
                                          '·',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          '当前登录账号 · 只读',
                                          style: accountCaption,
                                        ),
                                        Text(
                                          data.displayName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 18,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              AccountCard(
                                background: accountSurface,
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    _InfoRow(
                                      label: '用户名',
                                      value: data.displayName,
                                      stacked: true,
                                    ),
                                    const Divider(
                                      height: 1,
                                      color: accountBorder,
                                    ),
                                    _InfoRow(
                                      label: '注册邮箱',
                                      value: data.email,
                                      stacked: true,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                '个人信息仅支持只读查看。切换账号前，请先退出当前设备登录。',
                                style: accountCaption,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    const _SectionLabel('软件信息'),
                    AccountCard(
                      padding: EdgeInsets.zero,
                      child: FutureBuilder<AppInfo>(
                        future: _appInfo,
                        builder: (_, snapshot) {
                          final info = snapshot.data;
                          return Column(
                            children: [
                              _InfoRow(
                                label: '应用名称',
                                value: info?.name ?? 'Daily Gallery',
                              ),
                              const Divider(height: 1, color: accountBorder),
                              _InfoRow(
                                label: '版本号',
                                value: info?.version ?? '正在加载…',
                              ),
                              const Divider(height: 1, color: accountBorder),
                              _InfoRow(
                                label: '构建号',
                                value: info?.buildNumber ?? '正在加载…',
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accountDanger,
                        backgroundColor: GalleryColors.dangerBackground,
                        side: const BorderSide(color: accountDanger),
                      ),
                      onPressed: _signingOut ? null : _confirmSignOut,
                      icon: const Icon(Icons.logout),
                      label: const Text('退出登录'),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '仅退出当前设备登录并返回登录页。',
                      textAlign: TextAlign.center,
                      style: accountCaption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: accountMuted,
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.stacked = false,
  });

  final String label;
  final String value;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final heading = Text(label, style: accountCaption);
    final text = SelectableText(
      value,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [heading, const SizedBox(height: 4), text],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: heading),
                const SizedBox(width: 12),
                Flexible(child: text),
              ],
            ),
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          CircleAvatar(radius: 26, backgroundColor: accountBorder),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: 0,
                  minHeight: 10,
                  backgroundColor: accountBorder,
                ),
                SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: .55,
                  child: LinearProgressIndicator(
                    value: 0,
                    minHeight: 10,
                    backgroundColor: accountBorder,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: 14),
      Text('正在加载个人信息…', style: accountCaption),
    ],
  );
}
