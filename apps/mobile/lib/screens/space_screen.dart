import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import '../sharing/auto_share.dart';
import 'map_tab.dart';
import 'profile_screen.dart';
import 'publish_sheet.dart';
import 'settings_tab.dart';
import 'timeline_tab.dart';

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
      // Offline resumes and permission changes stay silent here; the settings
      // tab surfaces the server's last sharing error.
    } finally {
      _autoRunning = false;
    }
  }

  Future<void> _openPublish() async {
    final published = await PublishSheet.open(context, widget.space);
    if (published == true && mounted) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: _index,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.space.name),
          actions: [
            IconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              ),
              icon: const Icon(Icons.person_outline),
              tooltip: 'Profile',
            ),
          ],
          bottom: TabBar(
            onTap: (index) => setState(() => _index = index),
            tabs: const [
              Tab(text: 'Today'),
              Tab(text: 'Map'),
              Tab(text: 'Settings'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            TimelineTab(key: ValueKey('timeline-$_epoch'), space: widget.space),
            MapTab(key: ValueKey('map-$_epoch'), space: widget.space),
            SettingsTab(space: widget.space),
          ],
        ),
        floatingActionButton: _index == 2
            ? null
            : FloatingActionButton.extended(
                onPressed: _openPublish,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Share'),
              ),
      ),
    );
  }
}
