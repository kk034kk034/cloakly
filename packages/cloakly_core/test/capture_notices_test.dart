import 'package:cloakly_core/l10n/app_localizations.dart';
import 'package:cloakly_core/l10n/cloakly_locale.dart';
import 'package:cloakly_core/widgets/capture_notices.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('desktop headphone reminder is visible and non-blocking', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: cloaklyZhHant,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        localeResolutionCallback: resolveCloaklyLocale,
        builder: cloaklyLocaleBuilder,
        home: Scaffold(
          body: Column(
            children: [
              CaptureNoticeBanner(
                message: lookupAppLocalizations(
                  cloaklyZhHant,
                ).desktopHeadphoneReminder,
              ),
              const Text('逐字稿仍可操作'),
            ],
          ),
        ),
      ),
    );

    expect(find.textContaining('建議戴上耳機'), findsOneWidget);
    expect(find.text('逐字稿仍可操作'), findsOneWidget);
  });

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

  testWidgets('English locale includes the mobile call limitation notice', (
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
          body: CaptureNoticeBanner(
            message: lookupAppLocalizations(cloaklyEn).mobileCallCaptureNotice,
            icon: Icons.phone_iphone_outlined,
          ),
        ),
      ),
    );

    expect(find.textContaining('LINE or phone call'), findsOneWidget);
    expect(find.textContaining('Bluetooth headset'), findsOneWidget);
    expect(find.textContaining('desktop app'), findsOneWidget);
  });
}
