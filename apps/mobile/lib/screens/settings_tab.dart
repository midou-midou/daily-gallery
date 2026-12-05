import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../scope.dart';

/// Sharing controls, invite management and membership for one space.
class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key, required this.space});

  final Space space;

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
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
    setState(() {
      _loading = true;
      _error = null;
    });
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
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Settings changed elsewhere. Reloaded the latest values.',
          ),
        ),
      );
      await _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetInvite() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace the invite?'),
        content: const Text(
          'The current code and link stop working immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace'),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not replace the invite: $error')),
        );
      }
    }
  }

  Future<void> _leave() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this space?'),
        content: const Text(
          'Your photos stay until they expire, but you stop sharing and lose access.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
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
            .showSnackBar(SnackBar(content: Text('Could not leave: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return GalleryEmptyState(
        title: 'Could not load settings',
        message: _error!,
        actionLabel: 'Try again',
        onAction: _load,
        icon: Icons.cloud_off_outlined,
      );
    }
    final sharing = _sharing!;
    final theme = Theme.of(context);
    final isOwner =
        widget.space.ownerId == GalleryScope.of(context).auth.userId;
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const GallerySectionHeader(title: 'Sharing'),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GallerySpacing.gutter,
          ),
          child: Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: !sharing.paused,
                  onChanged: _saving ? null : (value) => _patch(paused: !value),
                  title: const Text('Daily sharing'),
                  subtitle: Text(
                    sharing.paused
                        ? 'Paused — nothing is shared automatically.'
                        : sharing.canShare
                        ? 'Ready for today\'s photo.'
                        : 'Next photo opens ${_formatWhen(sharing.nextShareAt)}.',
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  value: sharing.autoLocation,
                  onChanged: _saving
                      ? null
                      : (value) => _patch(autoLocation: value),
                  title: const Text('Attach location'),
                  subtitle: const Text(
                    'Adds the place to photos that have GPS data.',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Mode'),
                  subtitle: Text(
                    sharing.mode == 'automatic'
                        ? 'Automatic: shares the latest photo'
                        : 'Manual: you choose each photo',
                  ),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'manual', label: Text('Manual')),
                      ButtonSegment(value: 'automatic', label: Text('Auto')),
                    ],
                    selected: {sharing.mode},
                    onSelectionChanged: _saving
                        ? null
                        : (values) => _patch(mode: values.first),
                  ),
                ),
                if (sharing.lastError != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      sharing.lastError!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
        GallerySectionHeader(
          title: 'Invite',
          trailing: TextButton(
            onPressed: _resetInvite,
            child: const Text('Replace'),
          ),
        ),
        if (_invite != null)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GallerySpacing.gutter,
            ),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Code',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.hintColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _invite!.code,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              letterSpacing: 4,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy code',
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: _invite!.code),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Code copied')),
                              );
                            }
                          },
                          icon: const Icon(Icons.copy_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Link',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.hintColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _invite!.link,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy link',
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: _invite!.link),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Link copied')),
                              );
                            }
                          },
                          icon: const Icon(Icons.link_outlined),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        const GallerySectionHeader(title: 'Members'),
        for (final member in _members)
          ListTile(
            leading: CircleAvatar(
              child: Text(
                member.displayName.isEmpty
                    ? '?'
                    : member.displayName.substring(0, 1).toUpperCase(),
              ),
            ),
            title: Text(member.displayName),
            subtitle: Text(member.role == 'owner' ? 'Owner' : 'Member'),
            trailing: member.id == GalleryScope.of(context).auth.userId
                ? const GalleryStatusPill(label: 'You')
                : null,
          ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GallerySpacing.gutter,
          ),
          child: OutlinedButton(
            onPressed: isOwner ? null : _leave,
            child: Text(
              isOwner ? 'Owners cannot leave their own space' : 'Leave space',
            ),
          ),
        ),
      ],
    );
  }
}

String _formatWhen(DateTime? when) {
  if (when == null) return 'soon';
  final local = when.toLocal();
  final now = DateTime.now();
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return 'today at ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
  return '${local.day}/${local.month} at ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
