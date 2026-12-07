import 'dart:async';
import 'dart:convert';

import 'package:daily_gallery_domain/daily_gallery_domain.dart' as domain;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_controller.dart';
import '../scope.dart';
import '../widgets/account_ui.dart';
import 'profile_screen.dart';

const _demoAccounts = [
  (
    name: '林夏',
    email: 'linxia@dailygallery.app',
    password: 'dailygallery2026',
    label: '林夏 · 创建者',
  ),
  (
    name: '陈屿',
    email: 'chenyu@dailygallery.app',
    password: 'dailygallery2026',
    label: '陈屿 · 成员',
  ),
  (
    name: '林栖',
    email: 'existing@example.com',
    password: 'existing-pass-15',
    label: '林栖 · 无空间账号',
  ),
];

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.register = false, this.preview = false});

  final bool preview;

  final bool register;

  @override
  State<LoginScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _confirmationField = GlobalKey<FormFieldState<String>>();
  bool _submitted = false;
  bool _busy = false;
  bool _retry = false;
  bool _profileRecovery = false;
  String? _message;

  bool get _register => widget.register;

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _openRegistration() async {
    _password.clear();
    final email = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => LoginScreen(register: true, preview: widget.preview),
      ),
    );
    if (mounted && email != null) _email.text = email;
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _submitted = true;
      _message = null;
    });
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final email = _email.text.trim().toLowerCase();
    final password = _password.text;
    if (!widget.preview) {
      if (_register) {
        await _submitRegistration(email, password);
        return;
      }
      try {
        await GalleryScope.of(context).auth
            .signInWithPassword(email: email, password: password);
      } on AuthException catch (error) {
        if (mounted) {
          setState(() {
            _message = switch (error.code) {
              'invalid_credentials' => '邮箱或密码不正确',
              'email_not_confirmed' => '邮箱尚未验证，请先在邮箱中完成验证后再登录。',
              _ => '暂时无法登录，请稍后重试。',
            };
          });
        }
      } on Exception {
        if (mounted) setState(() => _message = '网络连接失败，请检查网络后重试。');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => _busy = false);
    if (_register) {
      const preview = String.fromEnvironment('REGISTRATION_PREVIEW');
      if (!_retry && preview != '') {
        setState(() {
          _retry = true;
          _profileRecovery = preview == 'profile-failed';
          _message = switch (preview) {
            'timeout' => '暂未确认注册结果，请重试提交注册。',
            'profile-failed' => '账户已创建，个人资料暂未保存。请重试补全资料。',
            _ => '网络连接失败，请检查网络后重试。',
          };
        });
        return;
      }
      await _finishRegistration(email);
      return;
    }
    _password.clear();
    setState(() => _submitted = false);
    _form.currentState!.reset();
    _email.text = email;
    for (final account in _demoAccounts) {
      if (account.email == email && account.password == password) {
        _openProfile(account.email, account.name);
        return;
      }
    }
    setState(() => _message = '邮箱或密码不正确');
  }

  Future<void> _submitRegistration(String email, String password) async {
    final recover = _profileRecovery;
    try {
      final outcome = await GalleryScope.of(context).auth
          .register(
            email: email,
            password: password,
            displayName: _name.text.trim(),
            recoverProfile: recover,
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      switch (outcome) {
        case RegistrationOutcome.readyToLogin:
          await _finishRegistration(email);
        case RegistrationOutcome.emailConfirmationRequired:
          await _finishRegistration(email, needsEmailVerification: true);
        case RegistrationOutcome.alreadyRegistered:
          setState(() {
            _message = '该邮箱已注册，请直接使用原密码登录；如需帮助请联系空间创建者。';
          });
      }
    } on TimeoutException {
      _showRegistrationRetry(recover);
    } on AuthRetryableFetchException {
      _showRegistrationRetry(recover);
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(
        () => _message = recover && error.code == 'email_not_confirmed'
            ? '请先验证邮箱，再重试补全资料。'
            : '暂时无法完成注册，请稍后重试。',
      );
    } on Exception {
      _showRegistrationRetry(recover);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showRegistrationRetry(bool recover) {
    if (!mounted) return;
    setState(() {
      _retry = true;
      _message = recover ? '暂未保存资料，请重试补全资料。' : '暂未确认注册结果，请重试提交注册。';
    });
  }

  Future<void> _finishRegistration(
    String email, {
    bool needsEmailVerification = false,
  }) async {
    _form.currentState!.reset();
    _email.clear();
    _name.clear();
    _password.clear();
    _confirmation.clear();
    setState(() {
      _submitted = false;
      _retry = false;
      _profileRecovery = false;
      _message = null;
    });
    final result = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => _RegistrationResult(
          email,
          needsEmailVerification: needsEmailVerification,
        ),
      ),
    );
    if (mounted && result != null && result.isNotEmpty) {
      Navigator.of(context).pop(result);
    }
  }

  void _openProfile(String email, String name) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileScreen(
          loadProfile: () async =>
              domain.User(id: email, displayName: name, email: email),
          onLogout: () async {
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      header: _register
          ? const AccountPageHeader(title: '创建账户', backLabel: '返回登录')
          : const _BrandHeader(badge: '邮箱密码登录'),
      children: [
        _Hero(
          title: _register ? '创建你的账户' : '欢迎回来',
          subtitle: _register
              ? '填写邮箱、用户名与密码即可完成注册，无需验证邮件，保存完成后立即可登录。'
              : '使用注册邮箱与密码登录，与亲友在私人空间分享每日一张照片。',
        ),
        if (_message case final message?) ...[
          AccountNotice(message, error: true),
          const SizedBox(height: 16),
        ],
        if (_profileRecovery) ...[
          AccountCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '待补全资料的账户',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Text('${_email.text} · ${_name.text}', style: accountCaption),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : widget.preview
                      ? () => _finishRegistration(
                          _email.text.trim().toLowerCase(),
                        )
                      : _submit,
                  child: const Text('重试补全资料'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Field(
                label: '邮箱',
                hint: 'name@example.com',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                helper: _register ? '不区分大小写，保留点号与加号别名。' : null,
                validate: (value) {
                  final email = value.trim();
                  if (email.isEmpty) return '请输入邮箱';
                  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                    return '请输入有效的邮箱地址';
                  }
                  return null;
                },
              ),
              if (_register)
                _Field(
                  label: '用户名',
                  hint: '例如：林夏 或 Nova 🧑‍🚀',
                  controller: _name,
                  helper: '2–30 个字符，支持中文、普通空格与标准 Emoji，允许重名。',
                  counter: (value) => '${value.trim().characters.length} / 30',
                  validate: (value) {
                    final length = value.trim().characters.length;
                    return length < 2 || length > 30 ? '请输入 2–30 个字符' : null;
                  },
                ),
              _Field(
                label: '密码',
                hint: _register ? '至少 10 个字符' : '请输入登录密码',
                controller: _password,
                secret: true,
                helper: _register
                    ? '至少 10 个字符且不超过 72 个 UTF-8 字节，允许空格与中文，不强制大小写混合。'
                    : null,
                counter: _register
                    ? (value) =>
                          '${value.runes.length} 字符 · ${utf8.encode(value).length}/72 字节'
                    : null,
                onChanged: (_) {
                  if (_submitted || _confirmation.text.isNotEmpty) {
                    _confirmationField.currentState?.validate();
                  }
                },
                validate: (value) {
                  if (value.isEmpty) return '请输入密码';
                  if (_register &&
                      (value.runes.length < 10 ||
                          utf8.encode(value).length > 72)) {
                    return '密码须至少 10 个字符且不超过 72 个 UTF-8 字节';
                  }
                  return null;
                },
              ),
              if (_register)
                _Field(
                  fieldKey: _confirmationField,
                  label: '确认密码',
                  hint: '再次输入完整密码',
                  controller: _confirmation,
                  secret: true,
                  helper: '须与上方密码逐字一致，不裁剪首尾空格。',
                  validate: (value) {
                    if (value.isEmpty) return '请再次输入密码';
                    return value == _password.text ? null : '两次输入的密码不一致';
                  },
                ),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _register
                      ? (_busy
                            ? '正在创建账户…'
                            : (_profileRecovery
                                  ? '重试补全资料'
                                  : (_retry ? '重试提交注册' : '创建账户')))
                      : (_busy ? '正在登录…' : '登录'),
                ),
              ),
              const SizedBox(height: 16),
              if (_register)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('已有账户？返回登录'),
                )
              else
                OutlinedButton(
                  onPressed: _busy ? null : _openRegistration,
                  child: const Text('创建新账户'),
                ),
            ],
          ),
        ),
        if (!_register && widget.preview) ...[
          const SizedBox(height: 24),
          AccountCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('原型演示账号（一键填入后点登录）', style: accountCaption),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final account in _demoAccounts)
                      ActionChip(
                        label: Text(account.label),
                        onPressed: () {
                          _email.text = account.email;
                          _password.text = account.password;
                          setState(() => _message = null);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Field extends StatefulWidget {
  const _Field({
    required this.label,
    required this.hint,
    required this.controller,
    required this.validate,
    this.helper,
    this.counter,
    this.onChanged,
    this.keyboardType,
    this.fieldKey,
    this.secret = false,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String? Function(String) validate;
  final String? helper;
  final String Function(String)? counter;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final GlobalKey<FormFieldState<String>>? fieldKey;
  final bool secret;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  bool _visible = false;
  bool _validateOnEdit = false;
  final _localKey = GlobalKey<FormFieldState<String>>();

  GlobalKey<FormFieldState<String>> get _key => widget.fieldKey ?? _localKey;

  @override
  Widget build(BuildContext context) {
    final label = '${widget.label} *';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (widget.counter case final counter?)
                  ValueListenableBuilder(
                    valueListenable: widget.controller,
                    builder: (_, value, _) =>
                        Text(counter(value.text), style: accountCaption),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Focus(
            onFocusChange: (focused) {
              if (!focused) {
                _validateOnEdit = true;
                _key.currentState?.validate();
              }
            },
            child: Semantics(
              label: widget.label,
              child: TextFormField(
                key: _key,
                controller: widget.controller,
                keyboardType: widget.keyboardType,
                obscureText: widget.secret && !_visible,
                enableSuggestions: !widget.secret,
                autocorrect: !widget.secret,
                validator: (value) => widget.validate(value ?? ''),
                onChanged: (value) {
                  if (_validateOnEdit || _key.currentState!.hasError) {
                    _key.currentState!.validate();
                  }
                  widget.onChanged?.call(value);
                },
                errorBuilder: (_, error) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.helper case final helper?) ...[
                      Text(helper, style: accountCaption),
                      const SizedBox(height: 6),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 16,
                          color: accountDanger,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            error,
                            style: accountCaption.copyWith(
                              color: accountDanger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                decoration: InputDecoration(
                  constraints: const BoxConstraints(minHeight: 52),
                  helperText: widget.helper,
                  helperStyle: accountCaption,
                  helperMaxLines: 4,
                  hintText: widget.hint,
                  hintStyle: const TextStyle(color: Color(0xff737373)),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  enabledBorder: _border(accountBorder),
                  focusedBorder: _border(accountInk),
                  errorBorder: _border(accountDanger),
                  focusedErrorBorder: _border(accountDanger),
                  suffixIcon: widget.secret
                      ? IconButton(
                          tooltip: _visible
                              ? '隐藏${widget.label}'
                              : '显示${widget.label}',
                          onPressed: () => setState(() => _visible = !_visible),
                          icon: Icon(
                            _visible
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );
}

class _RegistrationResult extends StatelessWidget {
  const _RegistrationResult(this.email, {this.needsEmailVerification = false});

  final String email;
  final bool needsEmailVerification;

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      header: const _BrandHeader(badge: '无需验证邮件'),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: accountInk,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_outline,
              color: Colors.white,
              size: 30,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _Hero(
          title: '可前往登录',
          subtitle: '账户请求已处理完成，全程无需查收验证邮件。现在可以使用 $email 和密码直接登录应用。',
          centered: true,
        ),
        const AccountNotice('若该邮箱此前已注册，原账户密码、用户名与空间资料均保持不变；新创建的账户现已立即可用。'),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(email),
          child: const Text('前往登录'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(''),
          child: const Text('使用其他邮箱注册'),
        ),
      ],
    );
  }
}

class _AuthPage extends StatelessWidget {
  const _AuthPage({required this.header, required this.children});

  final Widget header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 56),
            children: [header, const SizedBox(height: 24), ...children],
          ),
        ),
      ),
    ),
  );
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.badge});

  final String badge;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          '●  Daily Gallery',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        Chip(
          label: Text(badge, style: accountCaption),
          side: BorderSide.none,
        ),
      ],
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.subtitle,
    this.centered = false,
  });

  final String title;
  final String subtitle;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final alignment = centered ? TextAlign.center : TextAlign.start;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: alignment,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -.6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: alignment,
            style: const TextStyle(
              fontSize: 14,
              color: accountMuted,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}
