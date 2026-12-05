import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../state.dart';
import 'shared.dart';

const _indigo = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff37309f), Color(0xff5140cc)],
);
const _magenta = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff782155), Color(0xffa52c62)],
);
const _teal = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff14516b), Color(0xff146888)],
);
const _orange = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff963a16), Color(0xffb94716)],
);
const _primaryButtonStyle = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(0, 52)),
);

class _EntryPanel extends StatelessWidget {
  const _EntryPanel({required this.gradient, required this.child});

  final LinearGradient gradient;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: gradient,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
    ),
    child: child,
  );
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 132,
                  height: 132,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: _indigo,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0x33ffffff)),
                  ),
                  child: const Logo(size: 88),
                ),
                const SizedBox(height: 20),
                Text(
                  'Soundify',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
      _indigo,
    ),
    (
      Icons.library_music_outlined,
      'کتابخانهٔ خودتان',
      'آهنگ‌ها را لایک کنید و برای هر حال‌وهوا یک پلی‌لیست بسازید.',
      _magenta,
    ),
    (
      Icons.headphones,
      'موسیقی همراه شماست',
      'پخش را حتی وقتی صفحهٔ گوشی خاموش است کنترل کنید.',
      _teal,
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
    final colors = Theme.of(context).colorScheme;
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
                  final (icon, title, subtitle, gradient) = _slides[index];
                  return _WelcomeSlide(
                    gradient: gradient,
                    title: title,
                    subtitle: subtitle,
                    artwork: index == 0
                        ? const Logo(size: 86)
                        : Icon(icon, size: 62, color: Colors.white),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _slides.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: i == _page ? 24 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: i == _page ? colors.primary : colors.outline,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: _primaryButtonStyle,
                    onPressed: _busy ? null : _advance,
                    child: Text(_page == _slides.length - 1 ? 'شروع' : 'بعدی'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeSlide extends StatelessWidget {
  const _WelcomeSlide({
    required this.gradient,
    required this.title,
    required this.subtitle,
    required this.artwork,
  });

  final LinearGradient gradient;
  final String title;
  final String subtitle;
  final Widget artwork;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _EntryPanel(
      gradient: gradient,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 140,
                        height: 140,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0x24ffffff),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: const Color(0x44ffffff)),
                        ),
                        child: artwork,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: text.headlineMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: text.bodyLarge?.copyWith(
                          color: const Color(0xfff5f1ff),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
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
            await session.signIn(
              await repository.login(email, password),
              email: email,
            );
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
            context.go('/login', extra: AuthChallenge(email, resendAfter: 0));
          }
        } else {
          final tokens = await repository.verifyEmail(email, _normalizedCode());
          if (tokens != null) {
            await session.signIn(tokens, email: email);
          } else if (widget.challenge?.password
              case final String previousPassword) {
            try {
              await session.signIn(
                await repository.login(email, previousPassword),
                email: email,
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
    context.go(
      '/login',
      extra: AuthChallenge(_email.text.trim(), resendAfter: 0),
    );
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
    final session = ref.watch(sessionProvider);
    final (title, subtitle, gradient) = switch (widget.mode) {
      AuthMode.login => (
        'ورود به Soundify',
        'با ایمیل و رمز عبور وارد شوید.',
        _indigo,
      ),
      AuthMode.register => (
        'ایجاد حساب',
        'برای ساخت حساب از ایمیل خود استفاده کنید.',
        _magenta,
      ),
      AuthMode.otp => (
        'تأیید ایمیل با کد',
        'ایمیل خود را با کد یک‌بار مصرف تأیید کنید.',
        _teal,
      ),
      AuthMode.reset => (
        'بازیابی رمز عبور',
        'با کد ایمیل، رمز عبور جدیدی انتخاب کنید.',
        _orange,
      ),
    };
    final showBack = !_login || session.phase == SessionPhase.guest;
    final headerGradient = LinearGradient(colors: gradient.colors);
    return Scaffold(
      appBar: showBack
          ? AppBar(
              toolbarHeight: 64,
              leadingWidth: 68,
              backgroundColor: gradient.colors.first,
              scrolledUnderElevation: 0,
              flexibleSpace: DecoratedBox(
                decoration: BoxDecoration(gradient: headerGradient),
              ),
              leading: Padding(
                padding: const EdgeInsetsDirectional.only(start: 20),
                child: Center(
                  child: Material(
                    color: const Color(0x29ffffff),
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: SizedBox.square(
                      dimension: 48,
                      child: BackButton(
                        color: Colors.white,
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(_login ? '/home' : '/login');
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ),
              actionsPadding: const EdgeInsetsDirectional.only(end: 20),
              actions: const [Logo(size: 48)],
            )
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AuthHeader(
                gradient: headerGradient,
                title: title,
                subtitle: subtitle,
                showLogo: !showBack,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: _buildForm(context, session),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, SessionState session) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) =>
                      value!.trim().isEmpty ? 'نام کاربری را وارد کنید.' : null,
                ),
              ],
              if (_sent) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _code,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'کد ۶ رقمی ایمیل',
                    prefixIcon: Icon(Icons.pin_outlined),
                    counterText: '',
                  ),
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  maxLength: 6,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[0-9۰-۹٠-٩]')),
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
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _hidePassword ? 'نمایش رمز' : 'پنهان کردن رمز',
                      icon: Icon(
                        _hidePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _hidePassword = !_hidePassword),
                    ),
                  ),
                  validator: (value) =>
                      value!.length < 8 ? 'حداقل ۸ نویسه وارد کنید.' : null,
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _error!,
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                style: _primaryButtonStyle,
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
              if (_sent) ...[
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    disabledForegroundColor: colors.onSurfaceVariant,
                  ),
                  onPressed: _busy || _remaining > 0
                      ? null
                      : () => _perform(_sendCode),
                  child: Text(
                    _remaining > 0
                        ? 'ارسال دوباره تا ${faNumber(_remaining)} ثانیه'
                        : 'ارسال دوبارهٔ کد',
                  ),
                ),
              ],
              if (_login) ...[
                const SizedBox(height: 8),
                if (session.biometric)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _perform(() async {
                            final ok = await ref
                                .read(sessionProvider.notifier)
                                .unlock();
                            if (!ok && context.mounted) {
                              showMessage(context, 'احراز هویت انجام نشد.');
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
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () {
                          ref.read(sessionProvider.notifier).continueAsGuest();
                          context.go('/home');
                        },
                  child: const Text('مشاهدهٔ کاتالوگ به‌عنوان مهمان'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthHeader extends StatelessWidget {
  const _AuthHeader({
    required this.gradient,
    required this.title,
    required this.subtitle,
    required this.showLogo,
  });

  final LinearGradient gradient;
  final String title;
  final String subtitle;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _EntryPanel(
      gradient: gradient,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 492),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, showLogo ? 18 : 6, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showLogo) ...[
                  const Logo(size: 48),
                  const SizedBox(height: 12),
                ],
                Text(
                  title,
                  style: text.headlineMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: text.bodyMedium?.copyWith(
                    color: const Color(0xfff5f1ff),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
