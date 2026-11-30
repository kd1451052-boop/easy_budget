import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'settings_provider.dart';
import 'services/app_check_http_client.dart';

/// Helper to return [ja] when the active locale is Japanese, [my] when Burmese/Myanmar, or [en] otherwise.
/// If [my] is not explicitly provided while in Burmese mode, it automatically translates [en] via [AutoTranslator].
String tr(BuildContext context, String en, String ja, [String? my]) {
  final code = Localizations.localeOf(context).languageCode;
  if (code == 'ja') return ja;
  if (code == 'my') {
    if (my != null && my.isNotEmpty) return my;
    if (AutoTranslator.needsAsyncTranslation(en, 'my')) {
      AutoTranslator.translateAsync(en, 'my');
    }
    return AutoTranslator.localizeSync(context, en);
  }
  return en;
}

/// Returns the localized display name for a language key ('English', 'Japanese', or 'Myanmar').
String getLocalizedLanguageName(BuildContext context, String langKey) {
  final l10n = AppLocalizations.of(context)!;
  switch (langKey) {
    case 'Japanese':
      return l10n.languageJapanese;
    case 'Myanmar':
    case 'Burmese':
      return l10n.languageMyanmar;
    case 'Spanish':
      return l10n.languageSpanish;
    case 'French':
      return l10n.languageFrench;
    case 'German':
      return l10n.languageGerman;
    case 'Korean':
      return l10n.languageKorean;
    case 'English':
    default:
      return l10n.languageEnglish;
  }
}

/// Automatically translates and caches dynamic/saved text (such as scanned receipt
/// items, notes like "No note" / "メモなし" / "မှတ်စု မရှိပါ", store names, and product titles)
/// so that switching the app between English, Japanese, and Myanmar (Burmese) displays
/// everything in the currently selected language.
class AutoTranslator {
  static final Map<String, String> _memoryCache = {};
  static final Map<String, Future<String>> _inFlight = {};
  static final ValueNotifier<int> translationVersion = ValueNotifier<int>(0);
  static bool _isBulkTranslating = false;

  static final RegExp _japaneseRegex = RegExp(r'[\u3040-\u30FF\u4E00-\u9FFF]');
  static final RegExp _myanmarRegex = RegExp(r'[\u1000-\u109F\uAA60-\uAA7F]');
  static final RegExp _latinWordRegex = RegExp(r'[A-Za-z]{2,}');

  /// Resolves the effective target language code for translating [rawText] when the app
  /// language is [appLangCode].
  /// Rule: If the recorded data is in Japanese and the app's current language is Myanmar ('my'),
  /// do NOT translate to Myanmar — translate to English ('en') instead.
  static String resolveTargetLangCode(String rawText, String appLangCode) {
    if (appLangCode == 'my' && _japaneseRegex.hasMatch(rawText)) {
      return 'en';
    }
    return appLangCode;
  }

  static const Set<String> _noNoteVariants = {
    'no note',
    'メモなし',
    'မှတ်စု မရှိပါ',
    '메모 없음',
    '无备注',
  };

  /// Synchronously translates known phrases ("No note" / "メモなし" / "မှတ်စု မရှိပါ", store names,
  /// receipt labels) or returns a previously cached AI translation if available.
  static String localizeSync(BuildContext context, String rawText) {
    final trimmed = rawText.trim();
    final l10n = AppLocalizations.of(context)!;
    if (trimmed.isEmpty || _noNoteVariants.contains(trimmed.toLowerCase())) {
      return l10n.noNote;
    }

    final appLangCode = Localizations.localeOf(context).languageCode;
    final targetLangCode = resolveTargetLangCode(trimmed, appLangCode);
    final isJa = targetLangCode == 'ja';
    final isMy = targetLangCode == 'my';

    // Known store names
    if (isJa) {
      if (trimmed == 'Rakuten Ichiba' || trimmed == 'ရကုတန် (Rakuten Ichiba)') {
        return '楽天市場';
      }
      if (trimmed == 'Yahoo! Shopping' ||
          trimmed == 'ယာဟူး ရှော့ပင်း (Yahoo! Shopping)') {
        return 'Yahoo!ショッピング';
      }
      if (trimmed == 'Mercari' || trimmed == 'မာကာရီ (Mercari)') {
        return 'メルカリ';
      }
    } else if (isMy) {
      if (trimmed == 'Rakuten Ichiba') {
        return 'ရကုတန် (Rakuten Ichiba)';
      }
      if (trimmed == 'Yahoo! Shopping') {
        return 'ယာဟူး ရှော့ပင်း (Yahoo! Shopping)';
      }
      if (trimmed == 'Mercari') {
        return 'မာကာရီ (Mercari)';
      }
      if (trimmed == 'Amazon') {
        return 'အမေဇုံ (Amazon)';
      }
    } else {
      if (trimmed == '楽天市場' || trimmed == 'ရကုတန် (Rakuten Ichiba)') {
        return 'Rakuten Ichiba';
      }
      if (trimmed == 'Yahoo!ショッピング' ||
          trimmed == 'ယာဟူး ရှော့ပင်း (Yahoo! Shopping)') {
        return 'Yahoo! Shopping';
      }
      if (trimmed == 'メルカリ' || trimmed == 'မာကာရီ (Mercari)') {
        return 'Mercari';
      }
      if (trimmed == 'အမေဇုံ (Amazon)') {
        return 'Amazon';
      }
    }

    final cacheKey = 'autotr_${targetLangCode}_$trimmed';
    final mem = _memoryCache[cacheKey];
    if (mem != null && mem.isNotEmpty) return mem;

    try {
      final persisted = SettingsProvider.prefs.getString(cacheKey);
      if (persisted != null && persisted.isNotEmpty) {
        _memoryCache[cacheKey] = persisted;
        return persisted;
      }
    } catch (_) {}

    // Apply lightweight prefix replacements even before AI translation finishes
    var result = trimmed;
    if (isJa) {
      result = result
          .replaceAll('Receipt Date:', 'レシート日付:')
          .replaceAll('ဘောင်ချာရက်စွဲ:', 'レシート日付:')
          .replaceAll('Note: Split receipt', 'メモ: 分割レシート')
          .replaceAll('မှတ်စု: ခွဲထားသောဘောင်ချာ', 'メモ: 分割レシート')
          .replaceAll('Note: Majority category', 'メモ: メインカテゴリー')
          .replaceAll('မှတ်စု: အဓိကအမျိုးအစား', 'メモ: メインカテゴリー')
          .replaceAll('Note:', 'メモ:')
          .replaceAll('မှတ်စု:', 'メモ:')
          .replaceAll('Unknown Merchant', '不明な店舗')
          .replaceAll('အမည်မသိဆိုင်', '不明な店舗')
          .replaceAll('Multiple Receipts', '複数のレシート')
          .replaceAll('ဘောင်ချာများ', '複数のレシート');
    } else if (isMy) {
      result = result
          .replaceAll('Receipt Date:', 'ဘောင်ချာရက်စွဲ:')
          .replaceAll('レシート日付:', 'ဘောင်ချာရက်စွဲ:')
          .replaceAll('Note: Split receipt', 'မှတ်စု: ခွဲထားသောဘောင်ချာ')
          .replaceAll('メモ: 分割レシート', 'မှတ်စု: ခွဲထားသောဘောင်ချာ')
          .replaceAll('Note: Majority category', 'မှတ်စု: အဓိကအမျိုးအစား')
          .replaceAll('メモ: メインカテゴリー', 'မှတ်စု: အဓိကအမျိုးအစား')
          .replaceAll('Note:', 'မှတ်စု:')
          .replaceAll('メモ:', 'မှတ်စု:')
          .replaceAll('Unknown Merchant', 'အမည်မသိဆိုင်')
          .replaceAll('不明な店舗', 'အမည်မသိဆိုင်')
          .replaceAll('Multiple Receipts', 'ဘောင်ချာများ')
          .replaceAll('複数のレシート', 'ဘောင်ချာများ')
          .replaceAll('Cut Unnecessary Expenses Plan', 'မလိုအပ်သော အသုံးစရိတ်လျှော့ချရေး အစီအစဉ်')
          .replaceAll('Usual Saving Plan', 'ပုံမှန် စုငွေအစီအစဉ်');
    } else {
      result = result
          .replaceAll('レシート日付:', 'Receipt Date:')
          .replaceAll('ဘောင်ချာရက်စွဲ:', 'Receipt Date:')
          .replaceAll('メモ: 分割レシート', 'Note: Split receipt')
          .replaceAll('မှတ်စု: ခွဲထားသောဘောင်ချာ', 'Note: Split receipt')
          .replaceAll('メモ: メインカテゴリー', 'Note: Majority category')
          .replaceAll('မှတ်စု: အဓိကအမျိုးအစား', 'Note: Majority category')
          .replaceAll('メモ:', 'Note:')
          .replaceAll('မှတ်စု:', 'Note:')
          .replaceAll('不明な店舗', 'Unknown Merchant')
          .replaceAll('အမည်မသိဆိုင်', 'Unknown Merchant')
          .replaceAll('複数のレシート', 'Multiple Receipts')
          .replaceAll('ဘောင်ချာများ', 'Multiple Receipts');
    }
    return result;
  }

  /// Returns true if [text] needs AI translation for [langCode]
  /// (e.g., contains Japanese/Burmese characters when app is in English,
  /// or contains English/Japanese text when app is in Burmese).
  static bool needsAsyncTranslation(String text, String langCode) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _noNoteVariants.contains(trimmed.toLowerCase())) {
      return false;
    }
    final targetLangCode = resolveTargetLangCode(trimmed, langCode);
    final cacheKey = 'autotr_${targetLangCode}_$trimmed';
    if (_memoryCache.containsKey(cacheKey)) return false;
    try {
      if (SettingsProvider.prefs.getString(cacheKey) != null) return false;
    } catch (_) {}

    if (targetLangCode == 'en') {
      return _japaneseRegex.hasMatch(trimmed) || _myanmarRegex.hasMatch(trimmed);
    } else if (targetLangCode == 'ja') {
      return (!_japaneseRegex.hasMatch(trimmed) &&
              _latinWordRegex.hasMatch(trimmed)) ||
          _myanmarRegex.hasMatch(trimmed);
    } else if (targetLangCode == 'my') {
      return !_myanmarRegex.hasMatch(trimmed) &&
          (_latinWordRegex.hasMatch(trimmed) || _japaneseRegex.hasMatch(trimmed));
    }
    return false;
  }

  /// Translates [rawText] into [langCode] ('en', 'ja', or 'my') using Gemini Flash
  /// (redirecting Japanese text to English when [langCode] is 'my')
  /// and caches the result in memory and SharedPreferences.
  static Future<String> translateAsync(String rawText, String langCode) async {
    final trimmed = rawText.trim();
    final targetLangCode = resolveTargetLangCode(trimmed, langCode);
    final cacheKey = 'autotr_${targetLangCode}_$trimmed';

    if (_memoryCache.containsKey(cacheKey)) {
      return _memoryCache[cacheKey]!;
    }
    try {
      final persisted = SettingsProvider.prefs.getString(cacheKey);
      if (persisted != null && persisted.isNotEmpty) {
        _memoryCache[cacheKey] = persisted;
        return persisted;
      }
    } catch (_) {}

    if (_inFlight.containsKey(cacheKey)) {
      return _inFlight[cacheKey]!;
    }

    final future = _performAiTranslation(trimmed, targetLangCode, cacheKey);
    _inFlight[cacheKey] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(cacheKey);
    }
  }

  static Future<String> _performAiTranslation(
    String text,
    String langCode,
    String cacheKey,
  ) async {
    final targetLanguageName = langCode == 'ja'
        ? 'Japanese'
        : (langCode == 'my' ? 'Burmese (Myanmar Unicode)' : 'English');
    try {
      String? dbgToken;
      try {
        dbgToken = await FirebaseAppCheck.instance.getToken(false);
      } catch (_) {}
      final googleAI = FirebaseAI.googleAI(
        useLimitedUseAppCheckTokens: false,
      );
      final model = googleAI.generativeModel(
        model: 'gemini-flash-latest',
        httpClient: AppCheckHttpClient(
          overrideAppCheckToken: dbgToken,
          debugLabel: 'AutoTranslator',
        ),
      );
      final prompt = TextPart(
        'Translate the following receipt/budget text into natural $targetLanguageName. '
        'Keep the exact line breaks, bullet points ("- "), numbers, and currency symbols/amounts unchanged. '
        'Return ONLY the translated text without quotes or explanations:\n$text',
      );
      final response = await model.generateContent([Content.multi([prompt])]);
      final translated = response.text?.trim();
      if (translated != null && translated.isNotEmpty) {
        _memoryCache[cacheKey] = translated;
        try {
          await SettingsProvider.prefs.setString(cacheKey, translated);
        } catch (_) {}
        translationVersion.value++;
        return translated;
      }
    } catch (e) {
      debugPrint('AutoTranslator fallback for "$text": $e');
    }
    return text;
  }

  /// Translates a list of recorded transaction / budget / saving goal strings in bulk
  /// into [appLangCode] (automatically translating Japanese data into English instead of Myanmar
  /// when [appLangCode] is 'my').
  static Future<void> translateAllRecordedTexts(
    Iterable<String> texts,
    String appLangCode,
  ) async {
    if (_isBulkTranslating) return;
    _isBulkTranslating = true;
    try {
      // Group unique texts that still need translation by their effective target language ('en', 'ja', or 'my')
      final Map<String, List<String>> byTargetLang = {};
      final Set<String> seen = {};
      for (final raw in texts) {
        final trimmed = raw.trim();
        if (trimmed.isEmpty || !seen.add(trimmed)) continue;
        if (!needsAsyncTranslation(trimmed, appLangCode)) continue;
        final targetLang = resolveTargetLangCode(trimmed, appLangCode);
        byTargetLang.putIfAbsent(targetLang, () => []).add(trimmed);
      }

      if (byTargetLang.isEmpty) return;

      for (final entry in byTargetLang.entries) {
        final targetLang = entry.key;
        final items = entry.value;
        // Process in batches of up to 15 items per Gemini JSON call for fast bulk translation
        const int batchSize = 15;
        for (int i = 0; i < items.length; i += batchSize) {
          final batch = items.sublist(
            i,
            (i + batchSize > items.length) ? items.length : i + batchSize,
          );
          await _translateBatch(batch, targetLang);
        }
      }
    } finally {
      _isBulkTranslating = false;
    }
  }

  static Future<void> _translateBatch(
    List<String> batch,
    String targetLangCode,
  ) async {
    if (batch.isEmpty) return;
    if (batch.length == 1) {
      await translateAsync(batch.first, targetLangCode);
      return;
    }

    final targetLanguageName = targetLangCode == 'ja'
        ? 'Japanese'
        : (targetLangCode == 'my' ? 'Burmese (Myanmar Unicode)' : 'English');

    try {
      String? dbgToken;
      try {
        dbgToken = await FirebaseAppCheck.instance.getToken(false);
      } catch (_) {}
      final googleAI = FirebaseAI.googleAI(
        useLimitedUseAppCheckTokens: false,
      );
      final model = googleAI.generativeModel(
        model: 'gemini-flash-latest',
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
        ),
        httpClient: AppCheckHttpClient(
          overrideAppCheckToken: dbgToken,
          debugLabel: 'AutoTranslator',
        ),
      );

      final inputMap = <String, String>{
        for (int idx = 0; idx < batch.length; idx++) '$idx': batch[idx],
      };

      final prompt = TextPart(
        'Translate each value in the following JSON object into natural $targetLanguageName. '
        'Keep the exact line breaks, bullet points ("- "), numbers, and currency symbols/amounts unchanged. '
        'Return ONLY a valid JSON object with the exact same keys ("0", "1", ...) mapped to their translated strings:\n'
        '${jsonEncode(inputMap)}',
      );

      final response = await model.generateContent([Content.multi([prompt])]);
      final rawJson = (response.text ?? '{}')
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();
      final decoded = jsonDecode(rawJson);
      if (decoded is Map) {
        bool anySaved = false;
        for (int idx = 0; idx < batch.length; idx++) {
          final original = batch[idx];
          final translated = decoded['$idx']?.toString().trim();
          if (translated != null && translated.isNotEmpty) {
            final cacheKey = 'autotr_${targetLangCode}_$original';
            _memoryCache[cacheKey] = translated;
            anySaved = true;
            try {
              await SettingsProvider.prefs.setString(cacheKey, translated);
            } catch (_) {}
          }
        }
        if (anySaved) {
          translationVersion.value++;
        }
      }
    } catch (e) {
      debugPrint('Batch translation fallback: $e');
      for (final item in batch) {
        await translateAsync(item, targetLangCode);
      }
    }
  }
}

/// Drop-in replacement for [Text] that automatically localizes stored transaction
/// descriptions, receipt scan results, "No note" / "メモなし" / "မှတ်စု မရှိပါ", and product names
/// into the user's currently selected app language.
class AutoLocalizedText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  const AutoLocalizedText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  @override
  State<AutoLocalizedText> createState() => _AutoLocalizedTextState();
}

class _AutoLocalizedTextState extends State<AutoLocalizedText> {
  String? _asyncTranslated;
  String? _lastLangCode;
  String? _lastRawText;

  @override
  void initState() {
    super.initState();
    AutoTranslator.translationVersion.addListener(_onBulkTranslationUpdated);
  }

  @override
  void dispose() {
    AutoTranslator.translationVersion.removeListener(_onBulkTranslationUpdated);
    super.dispose();
  }

  void _onBulkTranslationUpdated() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkTranslation();
  }

  @override
  void didUpdateWidget(covariant AutoLocalizedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _asyncTranslated = null;
      _checkTranslation();
    }
  }

  void _checkTranslation() {
    final langCode = Localizations.localeOf(context).languageCode;
    if (_lastLangCode != langCode || _lastRawText != widget.text) {
      _lastLangCode = langCode;
      _lastRawText = widget.text;
      _asyncTranslated = null;
    }

    if (AutoTranslator.needsAsyncTranslation(widget.text, langCode)) {
      AutoTranslator.translateAsync(widget.text, langCode).then((res) {
        if (mounted &&
            _lastLangCode == langCode &&
            _lastRawText == widget.text) {
          setState(() {
            _asyncTranslated = res;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final display =
        _asyncTranslated ?? AutoTranslator.localizeSync(context, widget.text);
    return Text(
      display,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      textAlign: widget.textAlign,
    );
  }
}
