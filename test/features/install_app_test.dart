import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/features/home/app_installer.dart';
import 'package:qr_ops/features/home/install_app_suggestion.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeInstaller implements AppInstaller {
  _FakeInstaller(this._option);

  InstallOption _option;
  void Function()? _onChanged;
  int installs = 0;

  @override
  InstallOption get option => _option;

  @override
  set onChanged(void Function()? callback) => _onChanged = callback;

  void change(InstallOption option) {
    _option = option;
    _onChanged?.call();
  }

  @override
  Future<bool> install() async {
    installs++;
    change(InstallOption.none);
    return true;
  }
}

void main() {
  const dismissedAt = 'qr_ops_install_suggestion_dismissed_at';
  final card = find.byKey(const ValueKey('install-app-suggestion'));
  final button = find.byKey(const ValueKey('install-app-button'));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester, AppInstaller installer) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InstallAppSuggestion(key: UniqueKey(), installer: installer),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('installs directly and then leaves the screen', (tester) async {
    final installer = _FakeInstaller(InstallOption.ready);
    await open(tester, installer);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(installer.installs, 1);
    expect(card, findsNothing);
    expect(find.textContaining('Instalando'), findsOneWidget);
  });

  testWidgets('is not shown when installed', (tester) async {
    final installer = _FakeInstaller(InstallOption.none);
    await open(tester, installer);
    expect(card, findsNothing);
    installer.change(InstallOption.ready);
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
  });

  testWidgets('explains the steps when the browser cannot install', (
    tester,
  ) async {
    for (final (option, text) in [
      (InstallOption.iosShare, 'Escolha “Adicionar à Tela de Início”.'),
      (InstallOption.androidMenu, 'Abra o menu do navegador.'),
      (InstallOption.insideApp, 'Escolha abrir no navegador.'),
    ]) {
      final installer = _FakeInstaller(option);
      await open(tester, installer);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      expect(installer.installs, 0);
      await tester.tap(find.text('Entendi'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('stays away for 30 days after being dismissed', (tester) async {
    await open(tester, _FakeInstaller(InstallOption.ready));
    await tester.tap(find.byTooltip('Agora não'));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    await open(tester, _FakeInstaller(InstallOption.ready));
    expect(card, findsNothing);

    final old = DateTime.now().subtract(const Duration(days: 31));
    SharedPreferences.setMockInitialValues({
      dismissedAt: old.millisecondsSinceEpoch,
    });
    await open(tester, _FakeInstaller(InstallOption.ready));
    expect(card, findsOneWidget);
  });
}
