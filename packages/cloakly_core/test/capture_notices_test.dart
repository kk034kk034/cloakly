import 'package:cloakly_core/l10n/app_localizations.dart';
import 'package:cloakly_core/l10n/cloakly_locale.dart';
import 'package:cloakly_core/widgets/capture_notices.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'mobile missing-audio warning explains call and Bluetooth limits',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: cloaklyZhHant,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          localeResolutionCallback: resolveCloaklyLocale,
          builder: cloaklyLocaleBuilder,
          home: Scaffold(
            body: AudioMissingBanner(
              message: lookupAppLocalizations(
                cloaklyZhHant,
              ).mobileAudioMissingWarning,
            ),
          ),
        ),
      );

      expect(find.textContaining('沒有收到麥克風聲音'), findsOneWidget);
      expect(find.textContaining('藍牙耳機'), findsOneWidget);
    },
  );

  testWidgets('English missing-audio warning mentions LINE and Bluetooth', (
    tester,
  ) async {
    CloaklyLocale.bind(cloaklyEn);
    addTearDown(() => CloaklyLocale.bind(cloaklyZhHant));
    await tester.pumpWidget(
      MaterialApp(
        locale: cloaklyEn,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        localeResolutionCallback: resolveCloaklyLocale,
        builder: cloaklyLocaleBuilder,
        home: Scaffold(
          body: AudioMissingBanner(
            message: lookupAppLocalizations(
              cloaklyEn,
            ).mobileAudioMissingWarning,
          ),
        ),
      ),
    );

    expect(
      find.textContaining('No microphone audio is arriving'),
      findsOneWidget,
    );
    expect(find.textContaining('LINE or phone call'), findsOneWidget);
    expect(find.textContaining('Bluetooth headset'), findsOneWidget);
  });
}
