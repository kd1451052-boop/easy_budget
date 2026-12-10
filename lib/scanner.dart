import 'dart:convert';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_ai/firebase_ai.dart';

import 'settings_provider.dart';
import 'transaction_provider.dart';
import 'gamification_provider.dart';
import 'history.dart';
import 'category_localization.dart';
import 'auto_translator.dart';
import 'services/app_check_http_client.dart';

class Scanner extends StatefulWidget {
  final ImageSource? initialSource;
  const Scanner({super.key, this.initialSource});

  static void showScannerOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFF6366F1)),
              title: Text(AppLocalizations.of(context)!.scanWithCamera),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const Scanner(initialSource: ImageSource.camera),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library,
                color: Color(0xFF6366F1),
              ),
              title: Text(AppLocalizations.of(context)!.chooseFromGallery),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const Scanner(initialSource: ImageSource.gallery),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  State<Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<Scanner> {
  bool _isScanning = false;
  final ImagePicker _picker = ImagePicker();
  bool _initialPickDone = false;
  Future<String?>? _warmTokenFuture;
  String? _scanErrorMessage;
  ImageSource _lastSource = ImageSource.camera;

  @override
  void initState() {
    super.initState();
    // Pre-warm App Check token while the camera/gallery picker is open so it is
    // ready immediately after the user captures or picks a receipt.
    _warmTokenFuture = AppCheckHttpClient.getWarmToken();

    if (widget.initialSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scanReceipt(widget.initialSource!);
      });
    }
  }

  static const List<String> _builtInExpenseCategories = [
    'Food',
    'Transport',
    'Bill',
    'Rent',
    'Shopping',
  ];

  // Maps icon key names returned by Gemini or category names to tree-shakeable IconData
  // that are registered in AppTransaction._knownIcons and AddExpenseScreen.
  static const Map<String, IconData> _iconMap = {
    'fastfood': Icons.fastfood,
    'restaurant': Icons.restaurant,
    'coffee': Icons.coffee,
    'local_bar': Icons.local_bar,
    'shopping_bag': Icons.shopping_bag,
    'directions_car': Icons.directions_car,
    'flight': Icons.flight,
    'directions_bike': Icons.directions_bike,
    'home': Icons.home,
    'receipt_long': Icons.receipt_long,
    'bolt': Icons.bolt,
    'medical_services': Icons.medical_services,
    'fitness_center': Icons.fitness_center,
    'pets': Icons.pets,
    'school': Icons.school,
    'gamepad': Icons.gamepad,
    'movie': Icons.movie,
    'headset': Icons.headset,
    'card_giftcard': Icons.card_giftcard,
    'build': Icons.build,
    'star': Icons.star,
    'attach_money': Icons.attach_money,
  };

  // Resolves the proper IconData for any built-in or custom category so it never falls back to (...).
  IconData _resolveCategoryIcon(
    String category,
    String? aiIconKey,
    SettingsProvider settings,
  ) {
    switch (category) {
      case 'Food':
        return Icons.fastfood;
      case 'Transport':
        return Icons.directions_car;
      case 'Bill':
        return Icons.receipt_long;
      case 'Rent':
        return Icons.home;
      case 'Shopping':
        return Icons.shopping_bag;
    }

    if (settings.customExpenseCategories.containsKey(category)) {
      final code = settings.customExpenseCategories[category]!;
      for (final icon in _iconMap.values) {
        if (icon.codePoint == code) return icon;
      }
    }

    if (aiIconKey != null && _iconMap.containsKey(aiIconKey)) {
      return _iconMap[aiIconKey]!;
    }

    final lower = category.toLowerCase();
    if (lower.contains('food') ||
        lower.contains('grocery') ||
        lower.contains('snack') ||
        lower.contains('meal') ||
        lower.contains('drink')) {
      return Icons.fastfood;
    }
    if (lower.contains('coffee') || lower.contains('cafe')) {
      return Icons.coffee;
    }
    if (lower.contains('cloth') ||
        lower.contains('apparel') ||
        lower.contains('fashion') ||
        lower.contains('wear') ||
        lower.contains('shoe')) {
      return Icons.shopping_bag;
    }
    if (lower.contains('med') ||
        lower.contains('health') ||
        lower.contains('pharm') ||
        lower.contains('drug')) {
      return Icons.medical_services;
    }
    if (lower.contains('transport') ||
        lower.contains('taxi') ||
        lower.contains('train') ||
        lower.contains('bus') ||
        lower.contains('fuel') ||
        lower.contains('gas')) {
      return Icons.directions_car;
    }
    if (lower.contains('bill') ||
        lower.contains('utilit') ||
        lower.contains('electric') ||
        lower.contains('water')) {
      return Icons.receipt_long;
    }
    if (lower.contains('pet')) return Icons.pets;
    if (lower.contains('game') || lower.contains('entertain')) {
      return Icons.gamepad;
    }
    if (lower.contains('movie') || lower.contains('cinema')) {
      return Icons.movie;
    }
    if (lower.contains('book') ||
        lower.contains('school') ||
        lower.contains('edu')) {
      return Icons.school;
    }
    if (lower.contains('gym') ||
        lower.contains('fitness') ||
        lower.contains('sport')) {
      return Icons.fitness_center;
    }
    return Icons.star;
  }

  // Ensures that if Gemini selected a category not in the built-in list, it is registered
  // in SettingsProvider.customExpenseCategories so it also appears in AddExpenseScreen.
  void _ensureCategoryRegistered(
    String category,
    IconData icon,
    SettingsProvider settings,
  ) {
    if (_builtInExpenseCategories.contains(category)) return;
    if (!settings.customExpenseCategories.containsKey(category)) {
      settings.addCustomExpenseCategory(category, icon.codePoint);
    }
  }

  static final List<String> _iconKeys = List.unmodifiable(_iconMap.keys);

  // Strict OpenAPI response schema so Gemini decodes valid JSON faster and
  // deterministically without wasting output tokens on markdown formatting.
  static final Schema _receiptResponseSchema = Schema.object(
    properties: {
      'merchant': Schema.string(),
      'date': Schema.string(description: 'yyyy-MM-dd'),
      'total': Schema.number(),
      'currency': Schema.string(
        description: '3-letter ISO currency code such as JPY, USD, MMK, EUR',
      ),
      'majorityCategory': Schema.string(),
      'majorityIcon': Schema.enumString(enumValues: _iconKeys),
      'note': Schema.string(nullable: true),
      'items': Schema.array(
        items: Schema.object(
          properties: {
            'name': Schema.string(),
            'price': Schema.number(),
            'category': Schema.string(),
            'icon': Schema.enumString(enumValues: _iconKeys),
          },
          propertyOrdering: ['name', 'price', 'category', 'icon'],
        ),
      ),
    },
    optionalProperties: ['note'],
    propertyOrdering: [
      'merchant',
      'date',
      'total',
      'currency',
      'majorityCategory',
      'majorityIcon',
      'note',
      'items',
    ],
  );

  Future<void> _scanReceipt(ImageSource source) async {
    _lastSource = source;
    final XFile? image = await _picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 45,
    );
    if (image == null) {
      if (widget.initialSource != null && !_initialPickDone) {
        _initialPickDone = true;
        if (mounted) Navigator.pop(context);
      }
      return;
    }
    _initialPickDone = true;
    if (!mounted) return;

    setState(() {
      _isScanning = true;
      _scanErrorMessage = null;
    });

    try {
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      final availableCategories = <String>[
        ..._builtInExpenseCategories,
        ...settings.customExpenseCategories.keys,
      ];

      // Resolve pre-warmed App Check token and read image bytes concurrently.
      final tokenFuture = _warmTokenFuture ?? AppCheckHttpClient.getWarmToken();
      _warmTokenFuture = null;
      final bytesFuture = image.readAsBytes();
      final bytes = await bytesFuture;
      final dbgToken = await tokenFuture;

      final googleAI = FirebaseAI.googleAI(useLimitedUseAppCheckTokens: false);

      final targetLanguage = settings.selectedLanguage == 'Japanese'
          ? 'Japanese'
          : (settings.selectedLanguage == 'Myanmar' ||
                    settings.selectedLanguage == 'Burmese'
                ? 'Burmese (Myanmar Unicode)'
                : 'English');

      final prompt = TextPart(
        'Extract receipt data as JSON. If multiple receipts appear, merge merchants with " & ", sum totals, and include all items.\n'
        'Categories: prefer [${availableCategories.join(", ")}]; food/groceries/drinks/restaurants MUST be "Food"; '
        'otherwise create a short 1-word TitleCase category (e.g. Clothes, Medical, Electronics, Pets, Coffee, Entertainment).\n'
        'Language: translate merchant, every item name, and note into natural $targetLanguage.',
      );
      final imagePart = InlineDataPart('image/jpeg', bytes);

      // Prioritize Gemini 3.5 Flash-Lite with ThinkingLevel.minimal to eliminate
      // multi-second hidden reasoning latency while preserving multimodal OCR &
      // translation quality, with gemini-flash-latest fallbacks.
      final candidateModels = <(String, ThinkingConfig?)>[
        (
          'gemini-3.5-flash-lite',
          ThinkingConfig.withThinkingLevel(ThinkingLevel.minimal),
        ),
        (
          'gemini-flash-latest',
          ThinkingConfig.withThinkingLevel(ThinkingLevel.minimal),
        ),
        ('gemini-flash-latest', null),
      ];
      final sharedHttpClient = AppCheckHttpClient(
        overrideAppCheckToken: dbgToken,
        debugLabel: 'Scanner',
      );

      GenerateContentResponse? response;
      Object? lastError;
      bool retriedAfterDnsError = false;
      for (int i = 0; i < candidateModels.length; i++) {
        final (modelName, thinkingConfig) = candidateModels[i];
        try {
          final model = googleAI.generativeModel(
            model: modelName,
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
              responseSchema: _receiptResponseSchema,
              temperature: 0.1,
              thinkingConfig: thinkingConfig,
            ),
            httpClient: sharedHttpClient,
          );
          final candidateResp = await model
              .generateContent([
                Content.multi([prompt, imagePart]),
              ])
              .then<GenerateContentResponse?>((r) => r)
              .timeout(const Duration(seconds: 25), onTimeout: () => null);
          if (candidateResp != null) {
            response = candidateResp;
            break;
          }
          lastError = 'Request timed out';
        } catch (err) {
          lastError = err;
          final errStr = err.toString();
          debugPrint(
            'Model $modelName failed, trying fallback if available: $err',
          );
          // Retry once after a brief pause when Android is still restoring
          // network/DNS immediately after returning from the Camera/Gallery UI.
          if (!retriedAfterDnsError &&
              (errStr.contains('SocketException') ||
                  errStr.contains('Failed host lookup'))) {
            retriedAfterDnsError = true;
            await Future<void>.delayed(const Duration(milliseconds: 750));
            i--;
          }
        }
      }
      if (response == null) {
        if (!mounted) return;
        final errText = _formatFriendlyScanError(context, lastError);
        setState(() => _scanErrorMessage = errText);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errText)));
        return;
      }

      if (!mounted) return;

      final text = response.text ?? '{}';
      // Clean up potential markdown formatting from Gemini response
      final jsonString = text
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();

      final decoded = jsonDecode(jsonString);

      // Handle both a single JSON object `{...}` and a JSON list of receipts `[{...}, {...}]`
      // (which Gemini returns when an image contains multiple receipts or sections).
      Map<String, dynamic> data;
      if (decoded is List) {
        final receiptMaps = decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (receiptMaps.isEmpty) {
          data = <String, dynamic>{};
        } else if (receiptMaps.length == 1) {
          data = receiptMaps.first;
        } else {
          // Merge multiple receipts detected in the scan into one combined result
          final merchants = <String>[];
          double combinedTotal = 0.0;
          final combinedItems = <Map<String, dynamic>>[];
          String? firstDate;
          String? firstCurrency;
          String? firstMajorityCategory;
          String? firstMajorityIcon;

          for (final r in receiptMaps) {
            final m = r['merchant']?.toString().trim();
            if (m != null && m.isNotEmpty && !merchants.contains(m)) {
              merchants.add(m);
            }
            combinedTotal +=
                double.tryParse(r['total']?.toString() ?? '0') ?? 0.0;
            firstDate ??= r['date']?.toString();
            firstCurrency ??= r['currency']?.toString();
            firstMajorityCategory ??= r['majorityCategory']?.toString();
            firstMajorityIcon ??= r['majorityIcon']?.toString();

            final rItems =
                (r['items'] as List?)
                    ?.whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList() ??
                const <Map<String, dynamic>>[];
            combinedItems.addAll(rItems);
          }

          data = <String, dynamic>{
            'merchant': merchants.isNotEmpty
                ? merchants.join(' & ')
                : 'Multiple Receipts',
            'date': firstDate,
            'total': combinedTotal,
            'currency': firstCurrency,
            'majorityCategory': firstMajorityCategory,
            'majorityIcon': firstMajorityIcon,
            'items': combinedItems,
          };
        }
      } else if (decoded is Map) {
        data = Map<String, dynamic>.from(decoded);
      } else {
        data = <String, dynamic>{};
      }

      final String? scannedCurrency = data['currency']?.toString();
      if (scannedCurrency != null &&
          scannedCurrency != settings.selectedCurrency) {
        // If the parsed currency is valid and different, update it
        if ([
          'USD',
          'EUR',
          'GBP',
          'JPY',
          'AUD',
          'CAD',
          'MMK',
        ].contains(scannedCurrency)) {
          settings.updateCurrency(scannedCurrency);
        }
      }

      settings.incrementGuestScanCount();

      final rawItems =
          (data['items'] as List?)
              ?.whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList() ??
          <Map<String, dynamic>>[];
      final fallbackCategory =
          (data['majorityCategory']?.toString().trim().isNotEmpty ?? false)
          ? data['majorityCategory'].toString().trim()
          : 'Food';
      final fallbackIconKey = data['majorityIcon']?.toString().trim();

      // Normalize each item's category and icon
      final normalizedItems = rawItems.map((item) {
        final rawCat = item['category']?.toString().trim() ?? '';
        final cat = rawCat.isNotEmpty ? rawCat : fallbackCategory;
        final iconKey = item['icon']?.toString().trim() ?? fallbackIconKey;
        return <String, dynamic>{
          'name': item['name']?.toString() ?? 'Item',
          'price': double.tryParse(item['price']?.toString() ?? '0') ?? 0.0,
          'category': cat,
          'icon': iconKey,
        };
      }).toList();

      _showResultBottomSheet(
        merchant: data['merchant']?.toString() ?? 'Unknown Merchant',
        total: double.tryParse(data['total']?.toString() ?? '0') ?? 0.0,
        dateString:
            data['date']?.toString() ??
            DateTime.now().toIso8601String().split('T')[0],
        items: normalizedItems,
        majorityCategory: fallbackCategory,
        majorityIconKey: fallbackIconKey,
        aiNote: data['note']?.toString(),
      );
    } catch (e, st) {
      debugPrint('Receipt scan failed: $e\n$st');
      if (!mounted) return;
      final errText = _formatFriendlyScanError(context, e);
      setState(() => _scanErrorMessage = errText);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errText)));
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  String _formatFriendlyScanError(BuildContext context, Object? error) {
    final raw = error?.toString() ?? '';
    if (raw.contains('SocketException') ||
        raw.contains('Failed host lookup') ||
        raw.contains('Network is unreachable')) {
      return tr(
        context,
        'No internet connection. Please check your Wi-Fi or mobile data and try again.',
        'インターネットに接続できません。Wi-Fiまたはモバイルデータを確認して再試行してください。',
        'အင်တာနက် ချိတ်ဆက်၍ မရပါ။ Wi-Fi သို့မဟုတ် မိုဘိုင်းဒေတာ စစ်ဆေးပြီး ထပ်မံကြိုးစားပါ။',
      );
    }
    if (raw.contains('timed out') || raw.contains('TimeoutException')) {
      return tr(
        context,
        'Scanning took too long due to a slow connection. Please try again.',
        '通信が遅いためタイムアウトしました。もう一度お試しください。',
        'အင်တာနက်နှေးနေသဖြင့် အချိန်ကြာမြင့်သွားပါသည်။ ထပ်မံကြိုးစားပါ။',
      );
    }
    return AppLocalizations.of(context)!.errorScanningReceipt(raw);
  }

  // Groups items by category to determine whether the receipt can be split into
  // multiple category transactions or saved under the majority category with a note.
  Map<String, List<Map<String, dynamic>>> _groupItemsByCategory(
    List<Map<String, dynamic>> items,
    String fallbackCategory,
  ) {
    final Map<String, List<Map<String, dynamic>>> groups = {};
    for (final item in items) {
      final cat = (item['category']?.toString().trim().isNotEmpty ?? false)
          ? item['category'].toString().trim()
          : fallbackCategory;
      groups.putIfAbsent(cat, () => []).add(item);
    }
    return groups;
  }

  void _showResultBottomSheet({
    required String merchant,
    required double total,
    required String dateString,
    required List<Map<String, dynamic>> items,
    required String majorityCategory,
    String? majorityIconKey,
    String? aiNote,
  }) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final groups = _groupItemsByCategory(items, majorityCategory);
    final hasMultipleCategories = groups.length > 1;
    final canSplitByPrice =
        hasMultipleCategories &&
        groups.values.every(
          (g) => g.fold<double>(0.0, (s, i) => s + (i['price'] as double)) > 0,
        );

    final categorySummary = groups.keys.isNotEmpty
        ? groups.keys.map((k) => getLocalizedCategory(context, k)).join(', ')
        : getLocalizedCategory(context, majorityCategory);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context)!.scanResult,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildResultRow(AppLocalizations.of(context)!.merchant, merchant),
            _buildResultRow(
              AppLocalizations.of(context)!.totalAmount,
              '${settings.currencySymbol}${settings.formatAmount(total)}',
            ),
            _buildResultRow(AppLocalizations.of(context)!.date, dateString),
            _buildResultRow(
              AppLocalizations.of(context)!.category,
              categorySummary,
            ),
            if (hasMultipleCategories) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.call_split_rounded,
                      size: 18,
                      color: Color(0xFF6366F1),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        canSplitByPrice
                            ? tr(
                                context,
                                'Mixed items detected: Will save ${groups.length} separate transactions ($categorySummary).',
                                '複数カテゴリーを検出: ${groups.length}件の取引（$categorySummary）に分けて保存します。',
                                'အမျိုးအစားစုံ ပစ္စည်းများ တွေ့ရှိသည်: စာရင်း ${groups.length} ခု ($categorySummary) ခွဲ၍ သိမ်းဆည်းပါမည်။',
                              )
                            : tr(
                                context,
                                'Mixed items detected: Will save under majority category with a note.',
                                '複数カテゴリーを検出: メインカテゴリーとメモで保存します。',
                                'အမျိုးအစားစုံ ပစ္စည်းများ တွေ့ရှိသည်: အဓိကအမျိုးအစားနှင့် မှတ်စုဖြင့် သိမ်းဆည်းပါမည်။',
                              ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.items,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final price = (item['price'] as num?)?.toDouble() ?? 0.0;
                  final itemCat = getLocalizedCategory(
                    context,
                    item['category']?.toString() ?? majorityCategory,
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${item['name'] ?? AppLocalizations.of(context)!.unknownItem} ($itemCat)',
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        ),
                        Text(
                          '${settings.currencySymbol}${settings.formatAmount(price)}',
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                await _saveTransaction(
                  merchant: merchant,
                  total: total,
                  dateString: dateString,
                  items: items,
                  majorityCategory: majorityCategory,
                  majorityIconKey: majorityIconKey,
                  aiNote: aiNote,
                );
                if (!context.mounted) return;
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                AppLocalizations.of(context)!.confirmAndSave,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Center(
                child: Text(
                  AppLocalizations.of(context)!.retake,
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Persists the scanned receipt(s) into TransactionProvider and Firestore,
  // splitting mixed-category items proportionally up to the receipt total.
  Future<void> _saveTransaction({
    required String merchant,
    required double total,
    required String dateString,
    required List<Map<String, dynamic>> items,
    required String majorityCategory,
    String? majorityIconKey,
    String? aiNote,
  }) async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final gamification = Provider.of<GamificationProvider>(
      context,
      listen: false,
    );
    final symbol = settings.currencySymbol;

    final now = DateTime.now();
    final DateTime parsedDate = DateTime.tryParse(dateString) ?? now;

    // If the receipt has an older date (e.g. a sample receipt from 2020-10-18) or future date,
    // use today's date so the transaction appears immediately on HomePage and today's HistoryScreen,
    // and record the original printed receipt date in the description note.
    final bool isCurrentMonth =
        parsedDate.year == now.year && parsedDate.month == now.month;
    final DateTime transactionDate = isCurrentMonth ? parsedDate : now;
    final String? originalDateNote = isCurrentMonth
        ? null
        : 'Receipt Date: $dateString';

    final groups = _groupItemsByCategory(items, majorityCategory);
    final hasMultipleCategories = groups.length > 1;
    final canSplitByPrice =
        hasMultipleCategories &&
        groups.values.every(
          (g) => g.fold<double>(0.0, (s, i) => s + (i['price'] as double)) > 0,
        );

    if (canSplitByPrice) {
      // Calculate total of extracted item prices so we can scale proportionally
      // if the receipt total includes taxes or additional receipts not itemized.
      final double itemsSum = items.fold<double>(
        0.0,
        (sum, i) => sum + ((i['price'] as num?)?.toDouble() ?? 0.0),
      );
      final double scaleFactor = (total > 0 && itemsSum > 0)
          ? (total / itemsSum)
          : 1.0;

      // Split into separate transactions for each category (e.g. Food and Shopping)
      int idx = 0;
      final allCategories = groups.keys.toList();
      double allocatedSoFar = 0.0;
      final baseTimestamp = DateTime.now().millisecondsSinceEpoch;
      final saveFutures = <Future<void>>[];

      for (final entry in groups.entries) {
        final category = entry.key;
        final catItems = entry.value;
        final rawSubtotal = catItems.fold<double>(
          0.0,
          (sum, i) => sum + ((i['price'] as num?)?.toDouble() ?? 0.0),
        );
        final bool isLast = idx == groups.length - 1;
        double adjustedAmount;
        if (total > 0 && itemsSum > 0) {
          if (isLast) {
            adjustedAmount = (total - allocatedSoFar).clamp(0.0, total);
          } else {
            adjustedAmount = settings.currencyHasDecimals
                ? double.parse((rawSubtotal * scaleFactor).toStringAsFixed(2))
                : (rawSubtotal * scaleFactor).roundToDouble();
            allocatedSoFar += adjustedAmount;
          }
        } else {
          adjustedAmount = rawSubtotal;
        }

        final firstIconKey = catItems.first['icon']?.toString();
        final iconData = _resolveCategoryIcon(category, firstIconKey, settings);

        // Register as a custom category in AddExpenseScreen if not built-in
        _ensureCategoryRegistered(category, iconData, settings);

        final otherCategories = allCategories
            .where((c) => c != category)
            .join(', ');
        final descriptionBuffer = StringBuffer()..writeln(merchant);
        if (originalDateNote != null) {
          descriptionBuffer.writeln(originalDateNote);
        }
        for (final item in catItems) {
          final name = item['name'] ?? 'Item';
          final price = (item['price'] as num?)?.toDouble() ?? 0.0;
          descriptionBuffer.writeln(
            '- $name: $symbol${settings.formatAmount(price)}',
          );
        }
        descriptionBuffer.writeln(
          'Note: Split receipt (${idx + 1}/${groups.length}) — also had $otherCategories',
        );

        final transaction = AppTransaction(
          id: '${baseTimestamp}_$idx',
          type: TransactionType.expense,
          category: category,
          description: descriptionBuffer.toString().trim(),
          amount: adjustedAmount,
          dateTime: transactionDate,
          iconCodePoint: iconData.codePoint,
          iconColorValue: Colors.red.toARGB32(),
        );
        saveFutures.add(txProvider.addTransaction(transaction));
        idx++;
      }
      await Future.wait(saveFutures);
    } else {
      // Single category OR mixed items without individual prices -> use majority category + note
      String chosenCategory = majorityCategory;
      String? chosenIconKey = majorityIconKey;

      if (groups.isNotEmpty) {
        // Pick category with the most items (or highest subtotal)
        final sortedEntries = groups.entries.toList()
          ..sort((a, b) => b.value.length.compareTo(a.value.length));
        chosenCategory = sortedEntries.first.key;
        chosenIconKey =
            sortedEntries.first.value.first['icon']?.toString() ??
            majorityIconKey;
      }

      final iconData = _resolveCategoryIcon(
        chosenCategory,
        chosenIconKey,
        settings,
      );
      _ensureCategoryRegistered(chosenCategory, iconData, settings);

      final descriptionBuffer = StringBuffer()..writeln(merchant);
      if (originalDateNote != null) {
        descriptionBuffer.writeln(originalDateNote);
      }
      for (final item in items) {
        final name = item['name'] ?? 'Item';
        final price = (item['price'] as num?)?.toDouble() ?? 0.0;
        final itemCat = item['category']?.toString() ?? chosenCategory;
        final catSuffix = hasMultipleCategories ? ' [$itemCat]' : '';
        descriptionBuffer.writeln(
          '- $name$catSuffix: $symbol${settings.formatAmount(price)}',
        );
      }

      if (hasMultipleCategories) {
        final otherCats = groups.keys
            .where((c) => c != chosenCategory)
            .join(', ');
        descriptionBuffer.writeln(
          'Note: Majority category ($chosenCategory); receipt also included $otherCats.',
        );
      } else if (aiNote != null && aiNote.trim().isNotEmpty) {
        descriptionBuffer.writeln('Note: ${aiNote.trim()}');
      }

      final double finalAmount = total > 0
          ? total
          : items.fold<double>(
              0.0,
              (sum, i) => sum + ((i['price'] as num?)?.toDouble() ?? 0.0),
            );

      final transaction = AppTransaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: TransactionType.expense,
        category: chosenCategory,
        description: descriptionBuffer.toString().trim(),
        amount: finalAmount,
        dateTime: transactionDate,
        iconCodePoint: iconData.codePoint,
        iconColorValue: Colors.red.toARGB32(),
      );

      await txProvider.addTransaction(transaction);
    }

    gamification.addReceiptScannedEvent();
  }

  // Builds a key-value summary row in the Scan Result bottom sheet with overflow protection.
  Widget _buildResultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: _isScanning
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: Colors.cyanAccent),
                  const SizedBox(height: 24),
                  Text(
                    AppLocalizations.of(context)!.scanningReceipt,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              )
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _scanErrorMessage != null
                          ? Icons.wifi_off_rounded
                          : Icons.receipt_long_rounded,
                      color: Colors.white70,
                      size: 52,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _scanErrorMessage ??
                          tr(
                            context,
                            'Ready to scan your receipt.',
                            'レシートをスキャンする準備ができました。',
                            'ဘောင်ချာ စကန်ဖတ်ရန် အသင့်ဖြစ်ပါပြီ။',
                          ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            tr(context, 'Close', '閉じる', 'ပိတ်မည်'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6366F1),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => _scanReceipt(_lastSource),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            tr(context, 'Try Again', '再試行', 'ထပ်စမ်းမည်'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
