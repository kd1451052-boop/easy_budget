import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'transaction_provider.dart';
import 'settings_provider.dart';
import 'history.dart';
import 'currency_input_formatter.dart';
import 'store_api_service.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'auto_translator.dart';
import 'services/app_check_http_client.dart';

part 'saving_product_search.dart';
part 'saving_plan_advisor.dart';

// Represents a single e-commerce or manual item offer with its visual product photo,
// store/source label, target price, badge, and whether the price is an AI estimate or live store price.
class AiProductOffer {
  final String title;
  final String siteName;
  final double price;
  final String imageUrl;
  final String siteUrl;
  final String badge;
  final bool isEstimate;

  AiProductOffer({
    required this.title,
    required this.siteName,
    required this.price,
    required this.imageUrl,
    required this.siteUrl,
    required this.badge,
    this.isEstimate = true,
  });
}

// Holds the AI-calculated saving plan comparing the "Usual" plan (little/no cutting)
// against the "Cut Unnecessary Expenses" plan based on the user's transaction history.
class AiSavingAnalysis {
  final int usualDays;
  final double usualDailySaving;
  final String usualSummary;
  final int cutDays;
  final double cutDailySaving;
  final String cutSummary;
  final List<String> cutTips;

  AiSavingAnalysis({
    required this.usualDays,
    required this.usualDailySaving,
    required this.usualSummary,
    required this.cutDays,
    required this.cutDailySaving,
    required this.cutSummary,
    required this.cutTips,
  });
}

class SavingPage extends StatefulWidget {
  const SavingPage({super.key});

  @override
  State<SavingPage> createState() => _SavingPageState();
}

class _SavingPageState extends State<SavingPage> {
  // Controllers for the AI product search bar, exact product URL lookup, initial saving amount,
  // and the Manual Custom Item inputs (including manual daily saving amount and custom product picture).
  final _searchController = TextEditingController();
  final _productUrlController = TextEditingController();
  final _initialSavingController = TextEditingController();
  final _manualNameController = TextEditingController();
  final _manualPriceController = TextEditingController();
  final _manualDailySavingController = TextEditingController();
  final _manualStoreController = TextEditingController();
  final _manualNoteController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  String? _manualCustomImageDataUrl;
  Uint8List? _manualCustomImageBytes;

  // Tracks whether the user is using the AI Store Search tab (false) or the Manual Custom Item tab (true).
  bool _isManualMode = false;

  // State variables for AI product search, exact URL lookup, autocomplete suggestions, active offer, and AI plan analysis.
  bool _isSearchingProducts = false;
  bool _isFetchingUrlProduct = false;
  Timer? _suggestDebounce;
  List<String> _autocompleteSuggestions = [];
  List<AiProductOffer> _searchResults = [];
  AiProductOffer? _selectedProduct;
  bool _isAnalyzingTransactions = false;
  AiSavingAnalysis? _aiAnalysis;
  String _selectedPlanMode =
      'usual'; // 'usual', 'cut_expenses', or 'manual_custom'

  // Connected Rakuten Ichiba & Yahoo! Shopping credentials for live price search.
  StoreCredentials _credentials = const StoreCredentials();

  @override
  void initState() {
    super.initState();
    _loadStoreCredentials();
  }

  Future<void> _loadStoreCredentials() async {
    final loaded = await StoreCredentials.load();
    if (!mounted) return;
    setState(() {
      _credentials = loaded;
    });
  }

  // Popular full product names used for instant local prefix/substring matching alongside live Amazon autocomplete.
  static const List<String> _popularProductCatalog = [
    'Apple MacBook Pro 14-inch M3',
    'Apple MacBook Pro 16-inch M3 Max',
    'Apple MacBook Air 13-inch M3',
    'Apple MacBook Air 15-inch M3',
    'Apple iPhone 16 Pro Max',
    'Apple iPhone 16 Pro',
    'Apple iPhone 16',
    'Apple iPad Pro M4',
    'Apple iPad Air M2',
    'Apple AirPods Pro 2',
    'Apple AirPods Max',
    'Apple Watch Ultra 2',
    'Apple Watch Series 10',
    'Sony PlayStation 5 (PS5)',
    'Sony PlayStation 5 Pro',
    'Sony WH-1000XM5 Wireless Headphones',
    'Sony WF-1000XM5 Earbuds',
    'Sony Alpha a7 IV Mirrorless Camera',
    'Nintendo Switch OLED Model',
    'Nintendo Switch Lite',
    'Samsung Galaxy S24 Ultra',
    'Samsung Galaxy Z Fold 6',
    'Samsung Galaxy Tab S9',
    'Dyson Airwrap Multi-Styler',
    'Dyson V15 Detect Cordless Vacuum',
    'Bose QuietComfort Ultra Headphones',
    'Canon EOS R6 Mark II',
    'Fujifilm X100VI Digital Camera',
    'GoPro HERO13 Black',
    'Steam Deck OLED 512GB',
    'Dell XPS 14 Laptop',
    'ASUS ROG Ally X',
    'Keychron Q1 Pro Mechanical Keyboard',
    'Logitech MX Master 3S Mouse',
  ];

  // Disposes text controllers and active debounce timers when the screen is closed.
  @override
  void dispose() {
    _suggestDebounce?.cancel();
    _searchController.dispose();
    _productUrlController.dispose();
    _initialSavingController.dispose();
    _manualNameController.dispose();
    _manualPriceController.dispose();
    _manualDailySavingController.dispose();
    _manualStoreController.dispose();
    _manualNoteController.dispose();
    super.dispose();
  }

  /// Parses the optional initial saving amount entered by the user.
  /// Defaults to 0.0 if the user left it blank so saving starts from 0.
  double _getParsedInitialSaving() {
    final raw = _initialSavingController.text.replaceAll(',', '').trim();
    if (raw.isEmpty) return 0.0;
    final parsed = double.tryParse(raw) ?? 0.0;
    return (parsed.isFinite && parsed > 0) ? parsed : 0.0;
  }

  /// Lets the user pick or take a product photo in Manual Mode and encodes it as a compact data URL.
  Future<void> _pickManualProductImage(ImageSource source) async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 360,
        maxHeight: 360,
        imageQuality: 55,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final b64 = base64Encode(bytes);
      if (!mounted) return;
      setState(() {
        _manualCustomImageBytes = bytes;
        _manualCustomImageDataUrl = 'data:image/jpeg;base64,$b64';
        if (_selectedProduct != null && _isManualMode) {
          _selectedProduct = AiProductOffer(
            title: _selectedProduct!.title,
            siteName: _selectedProduct!.siteName,
            price: _selectedProduct!.price,
            imageUrl: _manualCustomImageDataUrl!,
            siteUrl: _selectedProduct!.siteUrl,
            badge: _selectedProduct!.badge,
            isEstimate: false,
          );
        }
      });
    } catch (e) {
      debugPrint('Manual image pick failed: $e');
    }
  }

  void _showManualImagePickerSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: Color(0xFF10B981),
              ),
              title: Text(AppLocalizations.of(context)!.chooseFromGallery),
              onTap: () {
                Navigator.pop(ctx);
                _pickManualProductImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: Color(0xFF10B981),
              ),
              title: Text(AppLocalizations.of(context)!.takePhoto),
              onTap: () {
                Navigator.pop(ctx);
                _pickManualProductImage(ImageSource.camera);
              },
            ),
            if (_manualCustomImageBytes != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: Text(AppLocalizations.of(context)!.delete),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _manualCustomImageBytes = null;
                    _manualCustomImageDataUrl = null;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  // Saves the saving goal (from either AI Store Search or Manual Custom Item)
  // directly into TransactionProvider and returns to the previous screen.
  // - Initial saving defaults to 0 if the user didn't enter anything.
  // - In Manual Mode, the user can set their own daily saving amount without relying on the AI plan (AI analysis is optional suggestions).
  Future<void> _handleSaveAiGoal() async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final symbol = settings.currencySymbol;
    final double initialSaving = _getParsedInitialSaving();

    if (_isManualMode) {
      final name = _manualNameController.text.trim();
      final price =
          double.tryParse(_manualPriceController.text.replaceAll(',', '')) ??
          0.0;
      final store = _manualStoreController.text.trim().isNotEmpty
          ? _manualStoreController.text.trim()
          : 'Manual Goal';
      final customNote = _manualNoteController.text.trim();
      final manualDaily =
          double.tryParse(
            _manualDailySavingController.text.replaceAll(',', ''),
          ) ??
          0.0;

      if (name.isEmpty || price <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.enterValidNameAndGoalAmount,
            ),
          ),
        );
        return;
      }

      // If the user didn't enter a custom daily saving amount AND didn't run AI suggestions yet,
      // run AI suggestions or compute a sensible 30-day default if they prefer to save immediately.
      double effectiveDaily = manualDaily;
      String planMode = 'manual_custom';
      String summary = '';

      if (effectiveDaily <= 0) {
        if (_aiAnalysis == null) {
          await _analyzeManualGoalWithAi();
          if (!mounted) return;
        }
        if (_aiAnalysis != null) {
          final isCut = _selectedPlanMode == 'cut_expenses';
          effectiveDaily = isCut
              ? _aiAnalysis!.cutDailySaving
              : _aiAnalysis!.usualDailySaving;
          planMode = _selectedPlanMode;
          summary = isCut ? _aiAnalysis!.cutSummary : _aiAnalysis!.usualSummary;
        } else {
          final remaining = (price - initialSaving).clamp(1.0, price);
          effectiveDaily = (remaining / 30.0).clamp(1.0, price);
        }
      } else {
        summary = tr(
          context,
          'Custom manual saving plan ($symbol${settings.formatAmount(effectiveDaily)}/day).',
          'カスタム手動貯金プラン（$symbol${settings.formatAmount(effectiveDaily)}/日）。',
          'ကိုယ်ပိုင် သတ်မှတ်ထားသော စုငွေအစီအစဉ် (တစ်ရက် $symbol${settings.formatAmount(effectiveDaily)})။',
        );
      }

      final remainingNeeded = (price - initialSaving).clamp(0.0, price);
      final int days = remainingNeeded <= 0
          ? 0
          : (remainingNeeded / effectiveDaily).ceil().clamp(1, 36500);

      String resolvedImg =
          _manualCustomImageDataUrl ?? _selectedProduct?.imageUrl ?? '';
      if (resolvedImg.isEmpty) {
        final storeImages = await _fetchRealStoreProductImages(name);
        if (!mounted) return;
        resolvedImg = _pickBestStoreImage(
          site: store,
          query: name,
          specificTitle: name,
          index: 0,
          storeImages: storeImages,
        );
      }

      final noteText = [
        '$store • $symbol${settings.formatAmount(effectiveDaily)}/day (~$days days).',
        if (summary.isNotEmpty) summary,
        if (customNote.isNotEmpty) 'Note: $customNote',
      ].join(' ');

      final goal = SavingsGoal(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        note: noteText,
        amount: price,
        isFixed: true,
        targetDate: DateTime.now().add(Duration(days: days)),
        period: null,
        category: 'Saving',
        createdAt: DateTime.now(),
        productSite: store,
        productImageUrl: resolvedImg,
        productSiteUrl: _buildStoreSearchUrl(store, name),
        planMode: planMode,
        plannedDailySaving: effectiveDaily,
        initialSavedBalance: initialSaving,
        aiPlanSummary: summary,
      );

      txProvider.addSavingsGoal(goal);
      Navigator.pop(context);
      return;
    }

    // AI Store Search Mode: If user pasted a URL in the link box or search box and tapped Save Goal directly, fetch it first
    if (_selectedProduct == null &&
        _productUrlController.text.trim().isNotEmpty) {
      await _fetchExactProductFromUrl(_productUrlController.text.trim());
      if (!mounted) return;
    }

    final offer = _selectedProduct;
    final analysis = _aiAnalysis;
    if (offer == null || analysis == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.enterValidNameAndGoalAmount,
          ),
        ),
      );
      return;
    }

    final isCut = _selectedPlanMode == 'cut_expenses';
    final double daily = isCut
        ? analysis.cutDailySaving
        : analysis.usualDailySaving;
    final remainingNeeded = (offer.price - initialSaving).clamp(
      0.0,
      offer.price,
    );
    final int days = remainingNeeded <= 0
        ? 0
        : (remainingNeeded / daily).ceil().clamp(1, 36500);
    final String summary = isCut ? analysis.cutSummary : analysis.usualSummary;

    final noteText = [
      '${offer.siteName} • ${isCut ? "Cut Unnecessary Expenses Plan" : "Usual Saving Plan"} '
          '($symbol${settings.formatAmount(daily)}/day, ~$days days).',
      summary,
    ].join(' ');

    final goal = SavingsGoal(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: offer.title,
      note: noteText,
      amount: offer.price,
      isFixed: true,
      targetDate: DateTime.now().add(Duration(days: days)),
      period: null,
      category: 'Saving',
      createdAt: DateTime.now(),
      productSite: offer.siteName,
      productImageUrl: offer.imageUrl,
      productSiteUrl: offer.siteUrl,
      planMode: _selectedPlanMode,
      plannedDailySaving: daily,
      initialSavedBalance: initialSaving,
      aiPlanSummary: summary,
    );

    txProvider.addSavingsGoal(goal);
    Navigator.pop(context);
  }

  // Returns the brand color associated with each shopping marketplace badge.
  Color _getSiteBadgeColor(String site) {
    final lower = site.toLowerCase();
    if (lower.contains('amazon')) return const Color(0xFFFF9900);
    if (lower.contains('rakuten')) return const Color(0xFFBF0000);
    if (lower.contains('yahoo')) return const Color(0xFFFF0033);
    if (lower.contains('mercari')) return const Color(0xFF4DC9FF);
    return const Color(0xFF10B981);
  }

  // Builds the AI-powered Saving Page with two unified modes:
  // 1. "AI Store Search" (search Amazon, Rakuten Ichiba, Yahoo! Shopping, Mercari with auto-fill)
  // 2. "Manual Custom Item" (remade manual entry that generates a visual card and uses the same AI Saving Plan Advisor).
  @override
  Widget build(BuildContext context) {
    const headerColor = Color(0xFF10B981); // Emerald Green for savings
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.newSavingGoal),
        backgroundColor: headerColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // MODE SWITCHER: AI Store Search vs Manual Custom Item (both powered by AI Saving Planner)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _isManualMode = false;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: !_isManualMode
                              ? headerColor
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.travel_explore_rounded,
                              size: 18,
                              color: !_isManualMode
                                  ? Colors.white
                                  : Colors.grey.shade700,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tr(
                                context,
                                'AI Store Search',
                                'AIストア検索',
                                'AI စတိုးဆိုင် ရှာဖွေမှု',
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: !_isManualMode
                                    ? Colors.white
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _isManualMode = true;
                          _autocompleteSuggestions = [];
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: _isManualMode
                              ? headerColor
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.edit_note_rounded,
                              size: 18,
                              color: _isManualMode
                                  ? Colors.white
                                  : Colors.grey.shade700,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tr(
                                context,
                                'Manual Custom Item',
                                '手動でアイテム登録',
                                'စိတ်ကြိုက်ပစ္စည်း ကိုယ်တိုင်ထည့်ရန်',
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: _isManualMode
                                    ? Colors.white
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // INITIAL SAVING AMOUNT (Shared by AI Store Search and Manual Mode; defaults to 0)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: headerColor.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _initialSavingController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [CurrencyInputFormatter()],
                    decoration: InputDecoration(
                      labelText: tr(
                        context,
                        'Initial Saving Amount (Optional • Default: 0)',
                        '初期貯金額（任意 • デフォルト: 0）',
                        'ကနဦး စုဆောင်းထားပြီးငွေ (ထည့်လိုက ထည့်ရန် • မထည့်ပါက 0)',
                      ),
                      hintText: '0',
                      prefixText: '${settings.currencySymbol} ',
                      prefixIcon: const Icon(
                        Icons.savings_outlined,
                        color: headerColor,
                      ),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      context,
                      'Set an initial amount to add to "Saved so far". Leave empty to start saving from 0.',
                      '「現在の貯金額」に加算する初期金額を設定できます。空欄の場合は0からスタートします。',
                      '"လက်ရှိ စုဆောင်းမိငွေ" တွင် ပေါင်းထည့်မည့် ကနဦးငွေပမာဏဖြစ်သည်။ မထည့်ပါက 0 မှ စတင်တွက်ချက်ပါမည်။',
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // TAB 1: AI STORE SEARCH BAR & MARKETPLACE CARDS
            if (!_isManualMode) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      headerColor.withValues(alpha: 0.12),
                      const Color(0xFF3B82F6).withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: headerColor.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          color: headerColor,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(
                              context,
                              'AI Product Finder & Saving Planner',
                              'AI商品検索＆貯金プランナー',
                              'AI ပစ္စည်းရှာဖွေရေးနှင့် စုငွေအစီအစဉ်ရေးဆွဲသူ',
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        context,
                        'Search any item from Amazon, Rakuten Ichiba, Yahoo! Shopping, or Mercari to build a personalized AI saving plan.',
                        'Amazon、楽天市場、Yahoo!ショッピング、メルカリから商品を検索し、AIが最適な貯金プランを作成します。',
                        'Amazon၊ Rakuten Ichiba၊ Yahoo! Shopping သို့မဟုတ် Mercari မှ မည်သည့်ပစ္စည်းကိုမဆို ရှာဖွေပြီး သင့်အတွက် သီးသန့် AI စုငွေအစီအစဉ်ကို ရေးဆွဲပါ။',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: _showConnectStoresSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).cardColor.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _credentials.hasAny
                                ? headerColor.withValues(alpha: 0.6)
                                : Colors.orange.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _credentials.hasAny
                                  ? Icons.verified_rounded
                                  : Icons.link_rounded,
                              size: 16,
                              color: _credentials.hasAny
                                  ? headerColor
                                  : Colors.orange.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _credentials.hasAny
                                    ? tr(
                                        context,
                                        'Connected: ${[if (_credentials.hasRakuten) "Rakuten", if (_credentials.hasYahoo) "Yahoo!"].join(" & ")} (Live price search active)',
                                        '連携済み: ${[if (_credentials.hasRakuten) "楽天市場", if (_credentials.hasYahoo) "Yahoo!"].join(" & ")}（リアルタイム価格検索）',
                                        'ချိတ်ဆက်ပြီး: ${[if (_credentials.hasRakuten) "Rakuten", if (_credentials.hasYahoo) "Yahoo!"].join(" & ")} (တိုက်ရိုက်ဈေးနှုန်း ရှာဖွေမှု)',
                                      )
                                    : tr(
                                        context,
                                        'Results are AI estimates • Tap to connect Rakuten / Yahoo! account',
                                        'AI推定価格を表示中 • タップして楽天 / Yahoo!アカウントを連携',
                                        'AI ခန့်မှန်းဈေးနှုန်းများ • Rakuten / Yahoo! ချိတ်ဆက်ရန် နှိပ်ပါ',
                                      ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _credentials.hasAny
                                      ? headerColor
                                      : Colors.orange.shade800,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: Colors.grey,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onChanged: _onSearchQueryChanged,
                            onSubmitted: (_) => _searchProductsWithAi(),
                            decoration: InputDecoration(
                              hintText: tr(
                                context,
                                'Search item (e.g. Apple MacBook, PS5)...',
                                '商品を検索（例: Apple MacBook, PS5）...',
                                'ပစ္စည်းရှာရန် (ဥပမာ - Apple MacBook, PS5)...',
                              ),
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        _onSearchQueryChanged('');
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: Theme.of(context).cardColor,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: _isSearchingProducts
                              ? null
                              : _searchProductsWithAi,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: headerColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isSearchingProducts
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(tr(context, 'Search', '検索', 'ရှာမည်')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // EXACT PRODUCT URL LINK INPUT (Amazon, Rakuten, Yahoo!, etc. - Exact Price, No AI Estimate)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _productUrlController,
                            textInputAction: TextInputAction.go,
                            onSubmitted: (_) => _fetchExactProductFromUrl(),
                            decoration: InputDecoration(
                              hintText: tr(
                                context,
                                'Or paste exact product link (Amazon, Rakuten...) for exact price',
                                'または商品リンク（Amazon・楽天など）を貼り付けて正確な価格を取得',
                                'သို့မဟုတ် ပစ္စည်းလင့်ခ် (Amazon, Rakuten...) ထည့်၍ ဈေးနှုန်းအတိအကျ ရှာရန်',
                              ),
                              prefixIcon: const Icon(
                                Icons.add_link_rounded,
                                color: headerColor,
                              ),
                              suffixIcon: _productUrlController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        setState(() {
                                          _productUrlController.clear();
                                        });
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: Theme.of(context).cardColor,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: _isFetchingUrlProduct
                              ? null
                              : () => _fetchExactProductFromUrl(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3B82F6),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isFetchingUrlProduct
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  tr(
                                    context,
                                    'Exact Price',
                                    '正確価格',
                                    'ဈေးအတိအကျ',
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                        ),
                      ],
                    ),

                    // AUTO-FILL SUGGESTION DROPDOWN LIST
                    if (_autocompleteSuggestions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: headerColor.withValues(alpha: 0.25),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: _autocompleteSuggestions.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.15),
                          ),
                          itemBuilder: (context, index) {
                            final suggestion = _autocompleteSuggestions[index];
                            return ListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              leading: const Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: headerColor,
                              ),
                              title: Text(
                                suggestion,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              trailing: Icon(
                                Icons.north_west_rounded,
                                size: 16,
                                color: Colors.grey.shade400,
                              ),
                              onTap: () {
                                _searchController.text = suggestion;
                                _searchController.selection =
                                    TextSelection.fromPosition(
                                      TextPosition(offset: suggestion.length),
                                    );
                                setState(() => _autocompleteSuggestions = []);
                                _searchProductsWithAi();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // PRODUCT SEARCH RESULTS (Visual Picture + Site + Price)
              if (_searchResults.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  tr(
                    context,
                    'Select Product & Store to Save For:',
                    '貯金する商品とストアを選択:',
                    'စုဆောင်းလိုသော ပစ္စည်းနှင့် ဆိုင်ကို ရွေးချယ်ပါ:',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 242,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final offer = _searchResults[index];
                      final isSelected = _selectedProduct == offer;
                      final siteColor = _getSiteBadgeColor(offer.siteName);

                      return GestureDetector(
                        onTap: () => _onSelectProductOffer(offer),
                        child: Container(
                          width: 175,
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isSelected
                                  ? headerColor
                                  : Colors.grey.withValues(alpha: 0.25),
                              width: isSelected ? 2.5 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(16),
                                    ),
                                    child: SafeProductImage(
                                      imageUrl: offer.imageUrl,
                                      height: 105,
                                      width: double.infinity,
                                      cacheWidth: 240,
                                      fit: BoxFit.cover,
                                      fallback: Container(
                                        height: 105,
                                        color: Colors.grey.shade200,
                                        alignment: Alignment.center,
                                        child: const Icon(
                                          Icons.shopping_bag_outlined,
                                          size: 36,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: siteColor,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        offer.siteName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 6,
                                    left: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: offer.isEstimate
                                            ? Colors.amber.shade800.withValues(
                                                alpha: 0.92,
                                              )
                                            : headerColor.withValues(
                                                alpha: 0.92,
                                              ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        offer.isEstimate
                                            ? tr(
                                                context,
                                                'AI estimate',
                                                'AI推定',
                                                'AI ခန့်မှန်းချက်',
                                              )
                                            : tr(
                                                context,
                                                'Live price',
                                                '実価格',
                                                'တိုက်ရိုက်ဈေး',
                                              ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (isSelected)
                                    const Positioned(
                                      top: 8,
                                      right: 8,
                                      child: CircleAvatar(
                                        radius: 12,
                                        backgroundColor: headerColor,
                                        child: Icon(
                                          Icons.check,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AutoLocalizedText(
                                      offer.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    AutoLocalizedText(
                                      offer.badge,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            '${settings.currencySymbol}${settings.formatAmount(offer.price)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: headerColor,
                                            ),
                                          ),
                                        ),
                                        if (offer.isEstimate) ...[
                                          const SizedBox(width: 4),
                                          Text(
                                            '(est.)',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.amber.shade800,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ] else ...[
              // TAB 2: REMADE MANUAL CUSTOM SAVING GOAL (Powered by the AI Saving System)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: headerColor.withValues(alpha: 0.3)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.add_shopping_cart_rounded,
                          color: headerColor,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(
                              context,
                              'Manual Custom Item + AI Saving Plan',
                              '手動アイテム登録＋AI貯金プラン',
                              'စိတ်ကြိုက်ပစ္စည်း + AI စုငွေအစီအစဉ်',
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        context,
                        'Add a custom product picture, set your own daily saving amount, or optionally use the AI Saving Plan Advisor for suggestions.',
                        '商品画像の追加や1日あたりの貯金額を自由に設定できます（AI貯金プランは参考提案として利用可能）。',
                        'ပစ္စည်းဓာတ်ပုံ ထည့်သွင်းခြင်းနှင့် နေ့စဉ်စုဆောင်းမည့် ပမာဏကို စိတ်ကြိုက်သတ်မှတ်နိုင်သည် (AI စုငွေအစီအစဉ်ကို အကြံပြုချက်အဖြစ် ကြည့်ရှုနိုင်သည်)။',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Product Picture Picker for Manual Mode
                    InkWell(
                      onTap: _showManualImagePickerSheet,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: headerColor.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: headerColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: _manualCustomImageBytes != null
                                  ? Image.memory(
                                      _manualCustomImageBytes!,
                                      width: 56,
                                      height: 56,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      width: 56,
                                      height: 56,
                                      color: headerColor.withValues(
                                        alpha: 0.14,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.add_a_photo_outlined,
                                        color: headerColor,
                                        size: 24,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _manualCustomImageBytes != null
                                        ? tr(
                                            context,
                                            'Custom Product Picture Added',
                                            '商品画像を設定済み',
                                            'ပစ္စည်းဓာတ်ပုံ ထည့်သွင်းပြီးပါပြီ',
                                          )
                                        : tr(
                                            context,
                                            'Add Product Picture (Optional)',
                                            '商品画像を追加（任意）',
                                            'ပစ္စည်းဓာတ်ပုံ ထည့်ရန် (ထည့်လိုက ထည့်ရန်)',
                                          ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    tr(
                                      context,
                                      'Tap to choose from gallery or take a photo',
                                      'タップしてギャラリーまたはカメラから選択',
                                      'ဖုန်းထဲမှ ပုံရွေးရန် သို့မဟုတ် ဓာတ်ပုံရိုက်ရန် နှိပ်ပါ',
                                    ),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: headerColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Item Name
                    TextField(
                      controller: _manualNameController,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context)!.goalName,
                        hintText: tr(
                          context,
                          'e.g. Custom Gaming PC, Trip to Kyoto, Guitar',
                          '例: ゲーミングPC、京都旅行、ギター',
                          'ဥပမာ - Gaming PC, ခရီးစဉ်, ဂစ်တာ',
                        ),
                        prefixIcon: const Icon(Icons.shopping_bag_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Target Price
                    TextField(
                      controller: _manualPriceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [CurrencyInputFormatter()],
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context)!.targetAmount,
                        prefixText: '${settings.currencySymbol} ',
                        prefixIcon: const Icon(Icons.payments_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Custom Daily Saving Amount (Manual Mode)
                    TextField(
                      controller: _manualDailySavingController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [CurrencyInputFormatter()],
                      decoration: InputDecoration(
                        labelText: tr(
                          context,
                          'Daily Saving Amount (Choose your own daily pace)',
                          '1日あたりの貯金額（自分で設定可能）',
                          'နေ့စဉ် စုဆောင်းမည့်ပမာဏ (စိတ်ကြိုက် သတ်မှတ်ရန်)',
                        ),
                        hintText: tr(
                          context,
                          'e.g. 500 (or use AI suggestions below)',
                          '例: 500（または下のAI提案を使用）',
                          'ဥပမာ - 500 (သို့မဟုတ် အောက်ပါ AI အကြံပြုချက်ကို သုံးပါ)',
                        ),
                        prefixText: '${settings.currencySymbol} ',
                        prefixIcon: const Icon(Icons.today_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Store / Brand / Source (Optional)
                    TextField(
                      controller: _manualStoreController,
                      decoration: InputDecoration(
                        labelText: tr(
                          context,
                          'Store or Source (Optional)',
                          '店舗・ブランド（任意）',
                          'ဆိုင် သို့မဟုတ် အရင်းအမြစ် (ထည့်လိုက ထည့်ရန်)',
                        ),
                        hintText: tr(
                          context,
                          'e.g. Apple Store, Amazon, Local Shop',
                          '例: Apple Store、Amazon、近所のお店',
                          'ဥပမာ - Apple Store, Amazon, ပြည်တွင်းဆိုင်',
                        ),
                        prefixIcon: const Icon(Icons.storefront_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Optional Note
                    TextField(
                      controller: _manualNoteController,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context)!.note,
                        prefixIcon: const Icon(Icons.notes_rounded),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Button to trigger optional AI Transaction Analysis Suggestions
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _isAnalyzingTransactions
                            ? null
                            : _analyzeManualGoalWithAi,
                        icon: const Icon(Icons.auto_awesome, size: 18),
                        label: Text(
                          tr(
                            context,
                            'Get AI Saving Plan Suggestions (Optional)',
                            'AI貯金プランの提案を見る（任意）',
                            'AI စုငွေအစီအစဉ် အကြံပြုချက် ရယူရန် (ချန်လှပ်နိုင်သည်)',
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: headerColor,
                          side: const BorderSide(
                            color: headerColor,
                            width: 1.5,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // AI TRANSACTION ANALYSIS LOADING OR SELECTED PLAN BANNER
            if (_isAnalyzingTransactions) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: headerColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: headerColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          'AI is analyzing your transaction history to calculate the best saving plan...',
                          'AIが取引履歴を分析し、最適な貯金プランを計算しています...',
                          'အကောင်းဆုံး စုငွေအစီအစဉ် တွက်ချက်ရန် AI မှ သင်၏ ငွေစာရင်းမှတ်တမ်းကို သုံးသပ်နေပါသည်...',
                        ),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_aiAnalysis != null && _selectedProduct != null) ...[
              const SizedBox(height: 20),
              _buildSelectedPlanSummaryBanner(settings, headerColor),
            ],

            const SizedBox(height: 32),

            // SAVE GOAL BUTTON
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _isAnalyzingTransactions ? null : _handleSaveAiGoal,
                icon: const Icon(
                  Icons.check_circle_outline,
                  color: Colors.white,
                ),
                label: Text(
                  AppLocalizations.of(context)!.saveGoal,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: headerColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Displays the active AI saving plan summary card (product photo, store, days left, daily saving rate,
  // and AI tips) with a button to switch between "Save Usually" and "Cut Unnecessary Expenses".
  Widget _buildSelectedPlanSummaryBanner(
    SettingsProvider settings,
    Color headerColor,
  ) {
    final analysis = _aiAnalysis!;
    final offer = _selectedProduct!;
    final isCut = _selectedPlanMode == 'cut_expenses';
    final days = isCut ? analysis.cutDays : analysis.usualDays;
    final daily = isCut ? analysis.cutDailySaving : analysis.usualDailySaving;
    final summary = isCut ? analysis.cutSummary : analysis.usualSummary;
    final symbol = settings.currencySymbol;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: headerColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: headerColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SafeProductImage(
                  imageUrl: offer.imageUrl,
                  width: 56,
                  height: 56,
                  cacheWidth: 160,
                  fit: BoxFit.cover,
                  fallback: Container(
                    width: 56,
                    height: 56,
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.shopping_bag, size: 24),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AutoLocalizedText(
                      offer.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isCut
                          ? tr(
                              context,
                              'Plan: Cut Unnecessary Expenses',
                              'プラン: 不要な支出をカット',
                              'အစီအစဉ်: မလိုအပ်သော အသုံးစရိတ်များ လျှော့ချမည်',
                            )
                          : tr(
                              context,
                              'Plan: Save Usually',
                              'プラン: 通常通り貯金',
                              'အစီအစဉ်: ပုံမှန်အတိုင်း စုဆောင်းမည်',
                            ),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: headerColor,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr(
                        context,
                        '$days days • $symbol${settings.formatAmount(daily)}/day • Goal: $symbol${settings.formatAmount(offer.price)}${offer.isEstimate ? " (AI estimate)" : " (Live price)"}',
                        '$days日 • $symbol${settings.formatAmount(daily)}/日 • 目標: $symbol${settings.formatAmount(offer.price)}${offer.isEstimate ? " (AI推定)" : " (リアルタイム価格)"}',
                        '$days ရက် • တစ်ရက် $symbol${settings.formatAmount(daily)} • ရည်မှန်းချက်: $symbol${settings.formatAmount(offer.price)}${offer.isEstimate ? " (AI ခန့်မှန်းချက်)" : " (တိုက်ရိုက်ဈေးနှုန်း)"}',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _showPlanChoiceModal(offer, analysis),
                child: Text(tr(context, 'Change', '変更', 'ပြောင်းမည်')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AutoLocalizedText(
            summary,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
