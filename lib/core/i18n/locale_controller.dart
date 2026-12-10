import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_translations.dart';

enum AppLanguage { english, urdu }

/// App-wide language controller (Flutter-only — no backend).
class LocaleController extends ChangeNotifier {
  LocaleController._();
  static final LocaleController instance = LocaleController._();

  static const _prefsKey = 'pos_app_language_v1';

  AppLanguage _language = AppLanguage.english;
  bool _ready = false;

  AppLanguage get language => _language;
  bool get isReady => _ready;
  bool get isUrdu => _language == AppLanguage.urdu;
  bool get isEnglish => _language == AppLanguage.english;

  Locale get locale =>
      isUrdu ? const Locale('ur') : const Locale('en');

  TextDirection get textDirection =>
      isUrdu ? TextDirection.rtl : TextDirection.ltr;

  String get languageCode => isUrdu ? 'ur' : 'en';

  String get languageLabel => isUrdu ? 'اردو' : 'English';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = (prefs.getString(_prefsKey) ?? 'en').toLowerCase();
      _language = raw == 'ur' || raw == 'urdu'
          ? AppLanguage.urdu
          : AppLanguage.english;
    } catch (_) {
      _language = AppLanguage.english;
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) return;
    _language = language;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        language == AppLanguage.urdu ? 'ur' : 'en',
      );
    } catch (_) {/* ignore */}
  }

  Future<void> toggle() => setLanguage(
        isUrdu ? AppLanguage.english : AppLanguage.urdu,
      );

  /// Translate English UI string → current language.
  /// Unknown strings fall back to the English source.
  String t(String english) {
    final key = english.trim();
    if (key.isEmpty) return english;
    if (isEnglish) return english;
    return AppTranslations.urdu[key] ??
        AppTranslations.urdu[key.toLowerCase()] ??
        english;
  }
}

extension LocaleTr on BuildContext {
  String t(String english) => LocaleController.instance.t(english);

  LocaleController get localeController => LocaleController.instance;
}
