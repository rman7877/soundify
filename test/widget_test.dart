import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundify/main.dart';
import 'package:soundify/state.dart';

class _NewInstall extends Session {
  @override
  SessionState build() => (phase: SessionPhase.onboarding, biometric: false);

  @override
  Future<void> finishOnboarding() async {
    state = (phase: SessionPhase.signedOut, biometric: false);
  }
}

void main() {
  testWidgets('onboarding leads to the Persian login form', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(_NewInstall.new)],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('به Soundify خوش آمدید'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('بعدی'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('شروع'));
    await tester.pumpAndSettle();
    expect(find.text('ورود به Soundify'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('ورود'))),
      TextDirection.rtl,
    );
    await tester.tap(find.text('ورود'));
    await tester.pumpAndSettle();
    expect(find.text('ایمیل معتبر وارد کنید.'), findsOneWidget);
  });
}
