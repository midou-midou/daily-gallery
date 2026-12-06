import 'package:daily_gallery_api_client/daily_gallery_api_client.dart';
import 'package:daily_gallery_design_system/daily_gallery_design_system.dart';
import 'package:daily_gallery_domain/daily_gallery_domain.dart';
import 'package:flutter/material.dart';

import '../scope.dart';
import 'space_screen.dart';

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
  Space? _space;
  bool get _done => _space != null;

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final space = await GalleryScope.of(context).api.client
          .join(token: widget.token);
      if (space == null) throw StateError('Missing joined space');
      if (mounted) setState(() => _space = space);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiException && error.code == 'INVITE_INVALID'
              ? '这个邀请已失效，请向空间创建者索取新邀请。'
              : '暂时无法加入空间，请稍后重试。',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('加入空间')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: GalleryColors.surfaceSubtle,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _done ? Icons.check_circle_outline : Icons.group_add_outlined,
                  size: 30,
                  color: GalleryColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _done ? '已加入空间' : '你被邀请加入一个空间',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _error ?? (_done ? '打开空间查看今天的照片。' : '加入后，每天与大家分享一张照片。'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _error != null
                      ? theme.colorScheme.error
                      : GalleryColors.inkSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : _done
                      ? () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (_) => SpaceScreen(space: _space!),
                          ),
                        )
                      : _join,
                  child: Text(_busy ? '正在加入…' : (_done ? '继续' : '加入空间')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
