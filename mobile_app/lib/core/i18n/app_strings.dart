import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/local_prefs.dart';

/// Supported interface languages in ManimPocket.
enum AppLocale {
  ru('Русский', 'RU'),
  ky('Кыргызча', 'KY'),
  en('English', 'EN');

  const AppLocale(this.nativeLabel, this.badge);

  final String nativeLabel;
  final String badge;
}

class LocaleNotifier extends Notifier<AppLocale> {
  @override
  AppLocale build() {
    _restoreLocale();
    return AppLocale.ru;
  }

  Future<void> _restoreLocale() async {
    final saved = await LocalPrefs.loadLocale();
    if (saved == null || !ref.mounted) return;
    final match = AppLocale.values.firstWhere(
      (l) => l.name == saved,
      orElse: () => AppLocale.ru,
    );
    if (state != match) state = match;
  }

  void setLocale(AppLocale locale) {
    state = locale;
    LocalPrefs.saveLocale(locale.name);
  }

  void setByLabel(String nativeLabel) {
    final match = AppLocale.values.firstWhere(
      (l) => l.nativeLabel == nativeLabel,
      orElse: () => AppLocale.ru,
    );
    setLocale(match);
  }
}

final NotifierProvider<LocaleNotifier, AppLocale> localeProvider =
    NotifierProvider<LocaleNotifier, AppLocale>(LocaleNotifier.new);

/// Lightweight localization table for RU / KY / EN.
/// Russian defaults match Steps 1–3 verbatim for backwards test compatibility.
class AppStrings {
  const AppStrings._({
    required this.navLearn,
    required this.navPlayground,
    required this.navTemplates,
    required this.navProfile,
    required this.tabCode,
    required this.tabVoice,
    required this.tabParams,
    required this.copilotLabel,
    required this.renderCtaPrefix,
    required this.profileTitle,
    required this.languageSectionTitle,
    required this.offlineSectionTitle,
  });

  final String navLearn;
  final String navPlayground;
  final String navTemplates;
  final String navProfile;
  final String tabCode;
  final String tabVoice;
  final String tabParams;
  final String copilotLabel;
  final String renderCtaPrefix;
  final String profileTitle;
  final String languageSectionTitle;
  final String offlineSectionTitle;

  String renderCta(String aspectLabel) => '$renderCtaPrefix ($aspectLabel)';

  static const AppStrings _ru = AppStrings._(
    navLearn: 'Уроки',
    navPlayground: 'Песочница',
    navTemplates: 'Шаблоны',
    navProfile: 'Профиль',
    tabCode: 'Код',
    tabVoice: 'Озвучка',
    tabParams: 'Параметры',
    copilotLabel: 'Copilot',
    renderCtaPrefix: 'Рендер со звуком',
    profileTitle: 'Профиль и оффлайн',
    languageSectionTitle: 'Язык интерфейса (i18n)',
    offlineSectionTitle: 'Оффлайн-режим (Drift / SQLite)',
  );

  static const AppStrings _ky = AppStrings._(
    navLearn: 'Сабактар',
    navPlayground: 'Кумкоргон',
    navTemplates: 'Үлгүлөр',
    navProfile: 'Профиль',
    tabCode: 'Код',
    tabVoice: 'Үн коштоо',
    tabParams: 'Жөндөөлөр',
    copilotLabel: 'Copilot',
    renderCtaPrefix: 'Үн менен рендер',
    profileTitle: 'Профиль жана оффлайн',
    languageSectionTitle: 'Интерфейс тили (i18n)',
    offlineSectionTitle: 'Оффлайн режим (Drift / SQLite)',
  );

  static const AppStrings _en = AppStrings._(
    navLearn: 'Lessons',
    navPlayground: 'Playground',
    navTemplates: 'Templates',
    navProfile: 'Profile',
    tabCode: 'Code',
    tabVoice: 'Voiceover',
    tabParams: 'Params',
    copilotLabel: 'Copilot',
    renderCtaPrefix: 'Render w/ Audio',
    profileTitle: 'Profile & Offline',
    languageSectionTitle: 'Interface Language (i18n)',
    offlineSectionTitle: 'Offline Mode (Drift / SQLite)',
  );

  static AppStrings of(AppLocale locale) => switch (locale) {
        AppLocale.ru => _ru,
        AppLocale.ky => _ky,
        AppLocale.en => _en,
      };
}
