import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../sharing/auto_share.dart';
import 'map_tab.dart';
import 'profile_screen.dart';
import 'publish_sheet.dart';
import 'settings_tab.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAutoShare());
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

  Future<void> _runAutoShare() async {
    if (_autoRunning || !mounted) return;
    _autoRunning = true;
    try {
      final photo = await AutoShare(GalleryScope.of(context).api.client)
          .shareIfDue(widget.space);
      if (photo != null && mounted) setState(() => _epoch++);
    } catch (_) {
      // Offline resumes stay quiet; the settings sheet surfaces lastError.
    } finally {
      _autoRunning = false;
    }
  }

  Future<void> _openPublish() async {
    final published = await PublishSheet.open(context, widget.space);
    if (published == true && mounted) setState(() => _epoch++);
  }

  Future<void> _openSettings() async {
    await SharingSettingsSheet.open(context, widget.space);
    if (mounted) setState(() => _epoch++);
  }

  void _openProfile() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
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
                  onOpenSettings: _openSettings,
                  onOpenProfile: _openProfile,
                  onPublish: _openPublish,
                ),
                MapTab(
                  key: ValueKey('map-$_epoch'),
                  space: widget.space,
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
                label: '时间线',
                icon: Icons.view_agenda_outlined,
                dark: _index == 0,
                onPressed: () => setState(() => _index = 0),
              ),
              right: GalleryDockCapsule(
                label: _index == 1 ? '发今日照片' : '发今日照片',
                icon: Icons.add_a_photo_outlined,
                dark: true,
                onPressed: _openPublish,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
