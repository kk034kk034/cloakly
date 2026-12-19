import 'package:cloakly_core/data/repositories/settings_repository.dart';
import 'package:cloakly_core/l10n/app_localizations.dart';
import 'package:cloakly_core/l10n/cloakly_locale.dart';
import 'package:cloakly_core/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'legacy settings migrate without losing keys; new STT settings persist',
    () async {
      SharedPreferences.setMockInitialValues({
        'cloakly.openaiApiKey': 'old-test-key',
        'cloakly.language': 'zh',
      });
      final repository = SettingsRepository();
      final old = await repository.load();
      expect(old.sonioxApiKey, isEmpty);
      expect(old.openaiApiKey, 'old-test-key');
      await repository.save(
        old.copyWith(
          sonioxApiKey: 'new-test-key',
          language: 'zh-en',
          transcriptionTerms: '博士班\nTransformer',
        ),
      );
      final saved = await repository.load();
      expect(saved.openaiApiKey, 'old-test-key');
      expect(saved.sonioxApiKey, 'new-test-key');
      expect(saved.language, 'zh-en');
      expect(saved.transcriptionTerms, '博士班\nTransformer');
    },
  );

  test('saved retiring chat models migrate to gpt-6-luna', () async {
    SharedPreferences.setMockInitialValues({
      'cloakly.chatModel': 'gpt-4o-mini',
    });
    final loaded = await SettingsRepository().load();
    expect(loaded.chatModel, 'gpt-6-luna');
  });

  testWidgets(
    'streaming settings fit a narrow screen and keep secrets obscured',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: cloaklyZhHant,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            localeResolutionCallback: resolveCloaklyLocale,
            builder: cloaklyLocaleBuilder,
            home: const SettingsScreen(),
          ),
        ),
      );
      expect(find.text('Soniox API 金鑰'), findsOneWidget);
      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(fields.first.obscureText, isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
