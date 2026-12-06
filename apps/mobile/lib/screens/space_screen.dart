import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../sharing/auto_share.dart';
import 'map_tab.dart';
import 'profile_screen.dart';
import 'publish_sheet.dart';
import 'settings_tab.dart';
import 'space_switcher_sheet.dart';
import 'timeline_tab.dart';

/// The two-page shell from the Figma prototype: Timeline + Earth/Map.
/// Settings, space management and publishing live in floating sheets.
class SpaceScreen extends StatefulWidget {
  const SpaceScreen({super.key, required this.space});

  final Space space;

  @override
  State<SpaceScreen> createState() => _SpaceScreenState();
}

class _SpaceScreenState extends State<SpaceScreen> with WidgetsBindingObserver {
  int _index = 0;
  int _epoch = 0;
  bool _autoRunning = false;
  SharingState? _sharing;
  int _photoCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshSummary();
      _runAutoShare();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _runAutoShare();
  }

  Future<bool> _runAutoShare() async {
    if (_autoRunning || !mounted) return false;
    _autoRunning = true;
    try {
      final scope = GalleryScope.of(context);
      final userId = scope.auth.userId;
      if (userId == null) return false;
      final photo = await AutoShare(scope.api.client)
          .shareIfDue(widget.space, userId: userId);
      if (photo != null) {
        if (mounted) setState(() => _epoch++);
        await _refreshSummary();
        return true;
      }
      return false;
    } catch (_) {
      // Offline resumes stay quiet; the settings sheet surfaces lastError.
      return false;
    } finally {
      _autoRunning = false;
    }
  }

  Future<void> _refreshSummary() async {
    if (!mounted) return;
    try {
      final api = GalleryScope.of(context).api.client;
      final results = await Future.wait<Object>([
        api.sharing(widget.space.id),
        api.timeline(widget.space.id),
      ]);
      if (!mounted) return;
      setState(() {
        _sharing = results[0] as SharingState;
        _photoCount = (results[1] as TimelinePage).items.length;
      });
    } catch (_) {
      // Keep the last known summary; the timeline itself shows load errors.
    }
  }

  Future<void> _openPublish() async {
    final published = await PublishSheet.open(context, widget.space);
    if (published == true && mounted) {
      setState(() => _epoch++);
      await _refreshSummary();
    }
  }

  Future<void> _openSpaceSwitcher() async {
    final selected = await SpaceSwitcherSheet.open(
      context,
      currentSpace: widget.space,
    );
    if (!mounted || selected == null || selected.id == widget.space.id) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => SpaceScreen(space: selected)),
    );
  }

  Future<void> _openSettings() async {
    await SharingSettingsSheet.open(context, widget.space);
    if (mounted) {
      setState(() => _epoch++);
      await _refreshSummary();
    }
  }

  Future<void> _handleShareAction() async {
    final sharing = _sharing;
    if (sharing == null || sharing.paused || !sharing.canShare) {
      await _openSettings();
      return;
    }
    if (sharing.mode == 'automatic') {
      final shared = await _runAutoShare();
      if (mounted && !shared) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('本轮自动分享暂未完成，请稍后重试。')));
      }
      return;
    }
    await _openPublish();
  }

  void _openProfile() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  }

  Widget _buildShareCapsule() {
    final sharing = _sharing;
    final canShare = sharing != null && !sharing.paused && sharing.canShare;
    final automatic = sharing?.mode == 'automatic';
    final label = canShare
        ? (automatic ? '自动分享' : (_index == 0 ? '分享今日照片' : '发今日照片'))
        : (_index == 0 ? '分享设置' : '今日已分享');
    return GalleryDockCapsule(
      label: label,
      icon: automatic ? Icons.shuffle : Icons.add_a_photo_outlined,
      dark: canShare,
      onPressed: _handleShareAction,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GalleryColors.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _index,
              children: [
                TimelineTab(
                  key: ValueKey('timeline-$_epoch'),
                  space: widget.space,
                  onOpenSpaces: _openSpaceSwitcher,
                  onOpenSettings: _openSettings,
                  onOpenProfile: _openProfile,
                  onPublish: _handleShareAction,
                ),
                MapTab(
                  key: ValueKey('map-$_epoch'),
                  active: _index == 1,
                  onBack: () => setState(() => _index = 0),
                  space: widget.space,
                  onOpenSpaces: _openSpaceSwitcher,
                  onOpenSettings: _openSettings,
                  onOpenProfile: _openProfile,
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GalleryBottomDock(
              left: GalleryDockCapsule(
                label: _index == 0 ? '地球地图 ($_photoCount)' : '时间线',
                icon: _index == 0
                    ? Icons.public_outlined
                    : Icons.view_agenda_outlined,
                onPressed: () => setState(() => _index = _index == 0 ? 1 : 0),
              ),
              right: _buildShareCapsule(),
            ),
          ),
        ],
      ),
    );
  }
}
