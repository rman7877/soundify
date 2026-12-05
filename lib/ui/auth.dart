import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../state.dart';
import 'shared.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Logo(size: 102),
          SizedBox(height: 16),
          Text(
            'Soundify',
            style: TextStyle(fontSize: 31, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    ),
  );
}

class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key});

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  final _pager = PageController();
  int _page = 0;
  bool _busy = false;
  static const _slides = [
    (
      Icons.graphic_eq,
      'به Soundify خوش آمدید',
      'آهنگ‌های تازه پیدا کنید و به موسیقی دلخواهتان گوش دهید.',
    ),
    (
      Icons.library_music_outlined,
      'کتابخانهٔ خودتان',
      'آهنگ‌ها را لایک کنید و برای هر حال‌وهوا یک پلی‌لیست بسازید.',
    ),
    (
      Icons.headphones,
      'موسیقی همراه شماست',
      'پخش را حتی وقتی صفحهٔ گوشی خاموش است کنترل کنید.',
    ),
  ];

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _advance() async {
    if (_page != _slides.length - 1) {
      await _pager.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).finishOnboarding();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pager,
                itemCount: _slides.length,
                onPageChanged: (value) => setState(() => _page = value),
                itemBuilder: (context, index) {
                  final (icon, title, subtitle) = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (index == 0)
                          const Logo(size: 108)
                        else
                          Icon(
                            icon,
                            size: 100,
                            color: theme.colorScheme.primary,
                          ),
                        const SizedBox(height: 28),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _slides.length; i++)
                  Container(
                    width: i == _page ? 20 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: i == _page
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _advance,
                  child: Text(_page == _slides.length - 1 ? 'شروع' : 'بعدی'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum AuthMode { login, register, otp, reset }

class AuthChallenge {
  const AuthChallenge(this.email, {this.password, this.resendAfter = 60});
  final String email;
  final String? password;
  final int resendAfter;
}

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key, this.mode = AuthMode.login, this.challenge});
  final AuthMode mode;
  final AuthChallenge? challenge;

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  bool _sent = false;
  Timer? _timer;
  DateTime? _resendAt;
  int _remaining = 0;
  String? _error;

  bool get _login => widget.mode == AuthMode.login;
  bool get _register => widget.mode == AuthMode.register;
  bool get _reset => widget.mode == AuthMode.reset;

  @override
  void initState() {
    super.initState();
    final challenge = widget.challenge;
    if (challenge != null) {
      _email.text = challenge.email;
      _sent = challenge.resendAfter > 0;
      if (_sent) _countdown(challenge.resendAfter);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _username.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _countdown(int seconds) {
    _timer?.cancel();
    _remaining = seconds;
    _resendAt = DateTime.now().add(Duration(seconds: seconds));
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final left = (_resendAt!.difference(DateTime.now()).inMilliseconds / 1000)
          .ceil();
      setState(() => _remaining = left < 0 ? 0 : left);
      if (_remaining == 0) timer.cancel();
    });
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    final seconds = await ref
        .read(repositoryProvider)
        .sendCode(email, reset: _reset);
    if (!mounted) return;
    setState(() {
      _sent = true;
      _countdown(seconds);
    });
    showMessage(context, 'کد تأیید به ایمیل ارسال شد.');
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    final password = _password.text;
    final repository = ref.read(repositoryProvider);
    final session = ref.read(sessionProvider.notifier);
    FocusScope.of(context).unfocus();
    unawaited(
      _perform(() async {
        if (_login) {
          try {
            await session.signIn(await repository.login(email, password));
          } catch (error) {
            if (apiErrorCode(error) != 'account_not_verified') rethrow;
            if (mounted) {
              showMessage(context, 'ابتدا کد تأیید ایمیل را دریافت کنید.');
              context.push(
                '/login/otp',
                extra: AuthChallenge(email, password: password, resendAfter: 0),
              );
            }
          }
        } else if (_register) {
          await repository.register(email, _username.text.trim(), password);
          if (mounted) {
            context.pushReplacement(
              '/login/otp',
              extra: AuthChallenge(email, password: password),
            );
          }
        } else if (!_sent) {
          await _sendCode();
        } else if (_reset) {
          await repository.resetPassword(email, _normalizedCode(), password);
          if (mounted) {
            showMessage(context, 'رمز عبور تغییر کرد. با رمز جدید وارد شوید.');
            context.go('/login');
          }
        } else {
          final tokens = await repository.verifyEmail(email, _normalizedCode());
          if (tokens != null) {
            await session.signIn(tokens);
          } else if (widget.challenge?.password
              case final String previousPassword) {
            try {
              await session.signIn(
                await repository.login(email, previousPassword),
              );
            } catch (_) {
              if (mounted) _verified();
            }
          } else if (mounted) {
            _verified();
          }
        }
      }),
    );
  }

  void _verified() {
    showMessage(context, 'ایمیل تأیید شد. برای ورود رمز عبور را وارد کنید.');
    context.go('/login');
  }

  String _normalizedCode() => _code.text.replaceAllMapped(
    RegExp('[۰-۹٠-٩]'),
    (match) =>
        ('۰۱۲۳۴۵۶۷۸۹'.contains(match[0]!)
                ? '۰۱۲۳۴۵۶۷۸۹'.indexOf(match[0]!)
                : '٠١٢٣٤٥٦٧٨٩'.indexOf(match[0]!))
            .toString(),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionProvider);
    final title = switch (widget.mode) {
      AuthMode.login => 'ورود به Soundify',
      AuthMode.register => 'ایجاد حساب',
      AuthMode.otp => 'تأیید ایمیل با کد',
      AuthMode.reset => 'بازیابی رمز عبور',
    };
    return Scaffold(
      appBar: !_login || session.phase == SessionPhase.guest
          ? AppBar(
              leading: BackButton(
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(_login ? '/home' : '/login');
                  }
                },
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Logo()),
                    const SizedBox(height: 18),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 22),
                    TextFormField(
                      controller: _email,
                      readOnly: _sent || _busy,
                      decoration: const InputDecoration(
                        labelText: 'ایمیل',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      validator: (value) =>
                          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                              .hasMatch(value!.trim())
                          ? null
                          : 'ایمیل معتبر وارد کنید.',
                    ),
                    if (_register) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _username,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'نام کاربری',
                        ),
                        validator: (value) => value!.trim().isEmpty
                            ? 'نام کاربری را وارد کنید.'
                            : null,
                      ),
                    ],
                    if (_sent) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _code,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: 'کد ۶ رقمی ایمیل',
                          counterText: '',
                        ),
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp('[0-9۰-۹٠-٩]'),
                          ),
                        ],
                        validator: (_) => _normalizedCode().length == 6
                            ? null
                            : 'کد ۶ رقمی را وارد کنید.',
                      ),
                    ],
                    if (_login || _register || (_reset && _sent)) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: _hidePassword,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: _reset ? 'رمز عبور جدید' : 'رمز عبور',
                          suffixIcon: IconButton(
                            tooltip: _hidePassword
                                ? 'نمایش رمز'
                                : 'پنهان کردن رمز',
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _hidePassword = !_hidePassword),
                          ),
                        ),
                        validator: (value) => value!.length < 8
                            ? 'حداقل ۸ نویسه وارد کنید.'
                            : null,
                      ),
                    ],
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _login
                                  ? 'ورود'
                                  : _register
                                  ? 'ثبت‌نام'
                                  : _sent
                                  ? 'تأیید'
                                  : 'دریافت کد',
                            ),
                    ),
                    if (_sent)
                      TextButton(
                        onPressed: _busy || _remaining > 0
                            ? null
                            : () => _perform(_sendCode),
                        child: Text(
                          _remaining > 0
                              ? 'ارسال دوباره تا $_remaining ثانیه'
                              : 'ارسال دوبارهٔ کد',
                        ),
                      ),
                    if (_login) ...[
                      if (session.biometric)
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _perform(() async {
                                  final ok = await ref
                                      .read(sessionProvider.notifier)
                                      .unlock();
                                  if (!ok && context.mounted) {
                                    showMessage(
                                      context,
                                      'احراز هویت انجام نشد.',
                                    );
                                  }
                                }),
                          icon: const Icon(Icons.fingerprint),
                          label: const Text('ورود بیومتریک'),
                        ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => context.push('/login/register'),
                            child: const Text('ثبت‌نام'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => context.push('/login/otp'),
                            child: const Text('کد یک‌بار مصرف'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => context.push('/login/reset'),
                            child: const Text('فراموشی رمز'),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () {
                                ref
                                    .read(sessionProvider.notifier)
                                    .continueAsGuest();
                                context.go('/home');
                              },
                        child: const Text('مشاهدهٔ کاتالوگ به‌عنوان مهمان'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
