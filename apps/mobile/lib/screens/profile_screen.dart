import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../profile/app_info.dart';
import '../scope.dart';

/// Account-level auxiliary page: read-only profile, software metadata and a
/// local-first sign-out. It never becomes a third parallel space tab.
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
        title: const Text('Log out?'),
        content: const Text(
          'You will return to the login screen. Photos already shared stay '
          'available to the space until they expire.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    try {
      final logout =
          widget.onLogout ?? () => GalleryScope.of(context).auth.signOut();
      await logout();
      // AuthGate replaces the protected navigator after the session is gone.
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          GallerySpacing.gutter,
          GallerySpacing.sm,
          GallerySpacing.gutter,
          GallerySpacing.xl,
        ),
        children: [
          Text('Account', style: theme.textTheme.titleMedium),
          const SizedBox(height: GallerySpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(GallerySpacing.md),
              child: FutureBuilder<User>(
                future: _profile!,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const _ProfileStatus(
                      icon: Icons.person_outline,
                      message: 'Loading account details…',
                      loading: true,
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return _ProfileStatus(
                      icon: Icons.cloud_off_outlined,
                      message: 'Account details are unavailable right now.',
                      actionLabel: 'Try again',
                      onAction: _retry,
                    );
                  }
                  final user = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InfoRow(label: 'Username', value: user.displayName),
                      const Divider(height: GallerySpacing.lg),
                      _InfoRow(
                        label: 'Email',
                        value: user.email.isEmpty ? 'Unavailable' : user.email,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: GallerySpacing.lg),
          Text('Software', style: theme.textTheme.titleMedium),
          const SizedBox(height: GallerySpacing.sm),
          Card(
            child: FutureBuilder<AppInfo>(
              future: _appInfo,
              builder: (context, snapshot) {
                final info = snapshot.data;
                return Padding(
                  padding: const EdgeInsets.all(GallerySpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InfoRow(
                        label: 'Application',
                        value: info?.name ?? 'Daily Gallery',
                      ),
                      const Divider(height: GallerySpacing.lg),
                      _InfoRow(
                        label: 'Version',
                        value: info == null
                            ? 'Loading…'
                            : '${info.version} (${info.buildNumber})',
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: GallerySpacing.xl),
          OutlinedButton.icon(
            onPressed: _signingOut ? null : _confirmSignOut,
            icon: _signingOut
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout),
            label: Text(_signingOut ? 'Logging out…' : 'Log out'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(color: theme.colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$label: $value',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(color: theme.hintColor),
          ),
          const SizedBox(height: GallerySpacing.xxs),
          SelectableText(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _ProfileStatus extends StatelessWidget {
  const _ProfileStatus({
    required this.icon,
    required this.message,
    this.loading = false,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final bool loading;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        if (loading)
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Icon(icon, color: theme.hintColor),
        const SizedBox(width: GallerySpacing.sm),
        Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}
