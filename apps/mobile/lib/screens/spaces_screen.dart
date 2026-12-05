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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<List<Space>> _load() => GalleryScope.of(context).api.client.spaces();

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _future = future);
    await future;
  }

  Future<void> _create() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New space'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Space name',
            hintText: 'Weekend cabin',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Create'),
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
      if (mounted) await _refresh();
    } catch (error) {
      if (mounted) _showError('Could not create the space', error);
    }
  }

  Future<void> _join() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Join with a code'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Invite code',
            hintText: 'ABCD2345',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Join'),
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
      if (mounted) _showError('That code did not work', error);
    }
  }

  void _showError(String message, Object error) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$message: $error')));
  }

  @override
  Widget build(BuildContext context) {
    final auth = GalleryScope.of(context).auth;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your spaces'),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
            ),
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profile',
          ),
          IconButton(
            onPressed: _join,
            icon: const Icon(Icons.qr_code_2_outlined),
            tooltip: 'Join with a code',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'signout') auth.signOut();
              if (value == 'join') _join();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'join', child: Text('Join with a code')),
              PopupMenuItem(value: 'signout', child: Text('Sign out')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('New space'),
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
                    title: 'Could not load your spaces',
                    message: '${snapshot.error}',
                    actionLabel: 'Try again',
                    onAction: _refresh,
                    icon: Icons.cloud_off_outlined,
                  ),
                ],
              );
            }
            final spaces = snapshot.data ?? const [];
            if (spaces.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 40),
                  GalleryEmptyState(
                    title: 'No spaces yet',
                    message: 'Create a space for the people you share daily photos with, or join one with an invite code.',
                    actionLabel: 'Create a space',
                    onAction: _create,
                    icon: Icons.landscape_outlined,
                  ),
                  Center(
                    child: TextButton(
                      onPressed: _join,
                      child: const Text('I have an invite code'),
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              itemCount: spaces.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final space = spaces[index];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: GalleryColors.accentSoft,
                      child: Text(
                        space.name.isEmpty
                            ? '?'
                            : space.name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: GalleryColors.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    title: Text(
                      space.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      space.ownerId == auth.userId
                          ? 'You own this space'
                          : 'Shared with you',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SpaceScreen(space: space),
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
