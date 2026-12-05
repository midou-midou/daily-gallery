import 'package:flutter/material.dart';

import '../scope.dart';

/// Deep-link landing: `/join/<token>`. The token is only used to call join; it
/// is never rendered or kept after the request.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key, required this.token});

  final String token;

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  bool _busy = false;
  String? _error;
  bool _done = false;

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await GalleryScope.of(context).api.client.join(token: widget.token);
      if (mounted) setState(() => _done = true);
    } catch (error) {
      if (mounted) setState(() => _error = 'This invite is no longer valid.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Join space')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _done ? Icons.check_circle_outline : Icons.group_add_outlined,
                size: 44,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                _done ? 'You are in' : 'You were invited to a space',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _error ??
                    (_done
                        ? 'Open the space to see today\'s photo.'
                        : 'Join to share one photo a day with this group.'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _error != null
                      ? theme.colorScheme.error
                      : theme.hintColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (!_done)
                FilledButton(
                  onPressed: _busy ? null : _join,
                  child: Text(_busy ? 'Joining…' : 'Join space'),
                )
              else
                FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Continue'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
