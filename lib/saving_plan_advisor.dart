part of 'saving_page.dart';

/// AI Saving Plan Advisor, transaction analysis, and plan selection modal methods
/// for [_SavingPageState].
extension _SavingPlanAdvisorExt on _SavingPageState {
  // Selects a product from the AI search results and triggers the AI transaction analysis
  // to ask the user whether to save "Usually" or "Cut Unnecessary Expenses".
  Future<void> _onSelectProductOffer(AiProductOffer offer) async {
    // ignore: invalid_use_of_protected_member
    setState(() {
      _selectedProduct = offer;
      _aiAnalysis = null;
    });

    await _analyzeTransactionsAndAskPlan(offer);
  }

  // Remade Manual Saving Goal builder:
  // Takes the user's manual item name, target price, optional custom photo, and optional store/source.
  // In Manual Mode, AI analysis is purely for suggestions — the user can also set their own custom daily saving amount.
  Future<void> _analyzeManualGoalWithAi() async {
    final name = _manualNameController.text.trim();
    final price =
        double.tryParse(_manualPriceController.text.replaceAll(',', '')) ?? 0.0;
    final store = _manualStoreController.text.trim().isNotEmpty
        ? _manualStoreController.text.trim()
        : 'Manual Goal';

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

    FocusScope.of(context).unfocus();
    // ignore: invalid_use_of_protected_member
    setState(() {
      _isAnalyzingTransactions = true;
      _aiAnalysis = null;
    });

    // Use user-picked product picture if provided; otherwise fetch a product photo for the item name
    String resolvedImg = _manualCustomImageDataUrl ?? '';
    if (resolvedImg.isEmpty) {
      final storeImages = await _fetchRealStoreProductImages(name);
      resolvedImg = _pickBestStoreImage(
        site: store,
        query: name,
        specificTitle: name,
        index: 0,
        storeImages: storeImages,
      );
    }

    final manualOffer = AiProductOffer(
      title: name,
      siteName: store,
      price: price,
      imageUrl: resolvedImg,
      siteUrl: _buildStoreSearchUrl(store, name),
      badge: _manualNoteController.text.trim().isNotEmpty
          ? _manualNoteController.text.trim()
          : 'Custom Saving Goal',
      isEstimate: false,
    );

    if (!mounted) return;
    // ignore: invalid_use_of_protected_member
    setState(() {
      _selectedProduct = manualOffer;
    });

    await _analyzeTransactionsAndAskPlan(manualOffer);
  }

  // Analyzes all previous transactions from TransactionProvider using Gemini AI
  // to calculate both the "Usual" saving plan and the "Cut Unnecessary Expenses" plan,
  // then shows a dialog asking the user which plan they want to use.
  Future<void> _analyzeTransactionsAndAskPlan(AiProductOffer offer) async {
    // ignore: invalid_use_of_protected_member
    setState(() {
      _isAnalyzingTransactions = true;
    });

    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final symbol = settings.currencySymbol;
    final allTx = txProvider.transactions;

    final totalIncome = txProvider.totalIncome;
    final totalExpense = txProvider.totalExpense;
    final mainBalance = txProvider.totalBalance;

    final Map<String, double> expenseByCategory = {};
    for (final t in allTx.where((t) => t.type == TransactionType.expense)) {
      expenseByCategory[t.category] =
          (expenseByCategory[t.category] ?? 0.0) + t.amount;
    }

    int spanDays = 30;
    if (allTx.length >= 2) {
      final earliest = allTx
          .map((t) => t.dateTime)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final diff = DateTime.now().difference(earliest).inDays;
      if (diff > 7) {
        spanDays = diff;
      }
    }

    final double initialSaved = _getParsedInitialSaving();
    final double minRemaining = (offer.price * 0.05).clamp(1.0, double.infinity);
    final double maxRemaining = offer.price.clamp(minRemaining, double.infinity);
    final double remainingNeeded = (offer.price - initialSaved).clamp(
      minRemaining,
      maxRemaining,
    );

    final double avgDailyIncome = totalIncome > 0
        ? totalIncome / spanDays
        : (offer.price / 45.0);
    final double avgDailyExpense = totalExpense > 0
        ? totalExpense / spanDays
        : (avgDailyIncome * 0.7);
    final double netDailyFlow = avgDailyIncome - avgDailyExpense;

    final double maxDailyCap = offer.price > 1.0 ? offer.price : 1.0;
    final double fallbackUsualDaily = netDailyFlow > 0
        ? netDailyFlow.clamp(1.0, maxDailyCap)
        : (avgDailyIncome > 0 ? avgDailyIncome * 0.15 : offer.price / 60.0)
              .clamp(1.0, maxDailyCap);
    final double minCutDaily = fallbackUsualDaily * 1.25;
    final double maxCutDaily =
        offer.price >= minCutDaily ? offer.price : minCutDaily;
    final double fallbackCutDaily = (fallbackUsualDaily +
            (avgDailyExpense > 0
                ? avgDailyExpense * 0.35
                : fallbackUsualDaily * 0.5))
        .clamp(minCutDaily, maxCutDaily);

    final int fallbackUsualDays = (remainingNeeded / fallbackUsualDaily)
        .ceil()
        .clamp(1, 3650);
    final int maxCutDays = fallbackUsualDays > 1 ? fallbackUsualDays - 1 : 1;
    final int fallbackCutDays = (remainingNeeded / fallbackCutDaily)
        .ceil()
        .clamp(1, maxCutDays);

    AiSavingAnalysis? analysis;

    try {
      String? dbgToken;
      try {
        dbgToken = await FirebaseAppCheck.instance.getToken(false);
      } catch (_) {}

      final googleAI = FirebaseAI.googleAI(
        useLimitedUseAppCheckTokens: false,
      );

      final catSummary = expenseByCategory.entries
          .map((e) => '${e.key}: $symbol${settings.formatAmount(e.value)}')
          .join(', ');

      final targetLang = settings.selectedLanguage == 'Japanese'
          ? 'Japanese'
          : (settings.selectedLanguage == 'Myanmar' ||
                    settings.selectedLanguage == 'Burmese'
                ? 'Burmese (Myanmar Unicode)'
                : 'English');

      final prompt = TextPart(
        'Analyze this user\'s transaction history to create 2 saving plans for buying '
        '"${offer.title}" (${offer.siteName}) costing $symbol${settings.formatAmount(offer.price)}.\n'
        'User Financial Data:\n'
        '- Current Main Balance: $symbol${settings.formatAmount(mainBalance)}\n'
        '- Remaining Amount Needed (adjusted for main balance): $symbol${settings.formatAmount(remainingNeeded)}\n'
        '- Total Historical Income: $symbol${settings.formatAmount(totalIncome)} over $spanDays days\n'
        '- Total Historical Expense: $symbol${settings.formatAmount(totalExpense)} over $spanDays days\n'
        '- Expense Breakdown by Category: ${catSummary.isEmpty ? "No expenses recorded yet" : catSummary}\n\n'
        'Return ONLY valid JSON with two plans (write usualSummary, cutSummary, and cutTips in natural $targetLang):\n'
        '1. "usual": Saving naturally with little to no cutting of unnecessary expenses.\n'
        '2. "cut": Aggressively cutting unnecessary/discretionary expenses (e.g. Food/snacks, Shopping, Entertainment) to save faster.\n'
        'Exact JSON format:\n'
        '{"usualDays":$fallbackUsualDays,"usualDailySaving":${fallbackUsualDaily.toStringAsFixed(2)},'
        '"usualSummary":"Short explanation of usual pace in $targetLang",'
        '"cutDays":$fallbackCutDays,"cutDailySaving":${fallbackCutDaily.toStringAsFixed(2)},'
        '"cutSummary":"Short explanation of how much faster they can buy it by cutting expenses in $targetLang",'
        '"cutTips":["Specific tip 1 in $targetLang","Specific tip 2 in $targetLang"]}',
      );

      const candidateModels = ['gemini-flash-latest'];
      GenerateContentResponse? response;
      for (final modelName in candidateModels) {
        try {
          final model = googleAI.generativeModel(
            model: modelName,
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
            ),
            httpClient: AppCheckHttpClient(
              overrideAppCheckToken: dbgToken,
              debugLabel: 'SavingAI',
            ),
          );
          response = await model.generateContent([Content.multi([prompt])]);
          break;
        } catch (e) {
          debugPrint('Saving plan AI analysis failed on $modelName: $e');
        }
      }

      if (response != null && response.text != null) {
        final cleanJson = response.text!
            .replaceAll('```json', '')
            .replaceAll('```', '')
            .trim();
        final decoded = jsonDecode(cleanJson);
        if (decoded is Map) {
          final uDaily =
              double.tryParse(decoded['usualDailySaving']?.toString() ?? '') ??
              fallbackUsualDaily;
          final cDaily =
              double.tryParse(decoded['cutDailySaving']?.toString() ?? '') ??
              fallbackCutDaily;
          final validUDaily = (uDaily.isFinite && uDaily > 0)
              ? uDaily
              : fallbackUsualDaily;
          final validCDaily = (cDaily.isFinite && cDaily > validUDaily)
              ? cDaily
              : fallbackCutDaily;
          final rawUDays = remainingNeeded / validUDaily;
          final uDays = rawUDays.isFinite
              ? rawUDays.ceil().clamp(1, 3650)
              : fallbackUsualDays;
          final rawCDays = remainingNeeded / validCDaily;
          final cDays = rawCDays.isFinite
              ? rawCDays.ceil().clamp(1, uDays)
              : fallbackCutDays;
          final tips = (decoded['cutTips'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              <String>[];

          analysis = AiSavingAnalysis(
            usualDays: uDays,
            usualDailySaving: validUDaily,
            usualSummary:
                decoded['usualSummary']?.toString() ??
                'Save steadily at $symbol${settings.formatAmount(validUDaily)}/day with little to no lifestyle changes.',
            cutDays: cDays,
            cutDailySaving: validCDaily,
            cutSummary:
                decoded['cutSummary']?.toString() ??
                'Cut unnecessary expenses to save $symbol${settings.formatAmount(validCDaily)}/day and reach your goal in $cDays days!',
            cutTips: tips,
          );
        }
      }
    } catch (e) {
      debugPrint('AI Saving Plan analysis fallback triggered: $e');
    }

    analysis ??= AiSavingAnalysis(
      usualDays: fallbackUsualDays,
      usualDailySaving: fallbackUsualDaily,
      usualSummary:
          'Save steadily at $symbol${settings.formatAmount(fallbackUsualDaily)}/day with little to no cutting of unnecessary expenses.',
      cutDays: fallbackCutDays,
      cutDailySaving: fallbackCutDaily,
      cutSummary:
          'Cut unnecessary discretionary expenses by ~35% to save $symbol${settings.formatAmount(fallbackCutDaily)}/day and buy it in $fallbackCutDays days!',
      cutTips: [
        'Reduce non-essential Shopping and dining-out expenses by 30–40%.',
        'Set aside daily savings first before discretionary spending.',
      ],
    );

    if (!mounted) return;
    // ignore: invalid_use_of_protected_member
    setState(() {
      _isAnalyzingTransactions = false;
      _aiAnalysis = analysis;
    });

    await _showPlanChoiceModal(offer, analysis);
  }

  // Displays the AI prompt asking the user:
  // "Will you make the saving plan usually or cut the unnecessary expenses?"
  // and applies the chosen plan's daily saving rate and target date.
  Future<void> _showPlanChoiceModal(
    AiProductOffer offer,
    AiSavingAnalysis analysis,
  ) async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final symbol = settings.currencySymbol;

    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(ctx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.auto_awesome,
                        color: Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr(
                          ctx,
                          'AI Saving Plan Advisor',
                          'AI貯金プランアドバイザー',
                          'AI စုငွေအစီအစဉ် အကြံပေး',
                        ),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  tr(
                    ctx,
                    'Will you make the saving plan usually or cut the unnecessary expenses?',
                    '通常通り貯金しますか、それとも不要な支出を削減して早く達成しますか？',
                    'ပုံမှန်အတိုင်း စုဆောင်းမည်လား သို့မဟုတ် မလိုအပ်သော အသုံးစရိတ်များကို လျှော့ချ၍ စုဆောင်းမည်လား?',
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(ctx).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 16),

                // Option 1: Usual Plan
                _buildPlanOptionCard(
                  ctx: ctx,
                  title: tr(
                    ctx,
                    '1. Save Usually (Little to No Cutting)',
                    '1. 通常プラン（無理なく貯金）',
                    '၁။ ပုံမှန်အတိုင်း စုဆောင်းမည် (အသုံးစရိတ် မလျှော့ဘဲ)',
                  ),
                  days: analysis.usualDays,
                  dailyAmount: tr(
                    ctx,
                    '$symbol${settings.formatAmount(analysis.usualDailySaving)} / day',
                    '$symbol${settings.formatAmount(analysis.usualDailySaving)} / 日',
                    'တစ်ရက်လျှင် $symbol${settings.formatAmount(analysis.usualDailySaving)}',
                  ),
                  description: analysis.usualSummary,
                  accentColor: const Color(0xFF3B82F6),
                  icon: Icons.schedule_rounded,
                  onTap: () => Navigator.pop(ctx, 'usual'),
                ),
                const SizedBox(height: 12),

                // Option 2: Cut Unnecessary Expenses Plan
                _buildPlanOptionCard(
                  ctx: ctx,
                  title: tr(
                    ctx,
                    '2. Cut Unnecessary Expenses (Fastest)',
                    '2. 節約プラン（不要な支出をカットして最速達成）',
                    '၂။ မလိုအပ်သော အသုံးစရိတ်များ လျှော့ချမည် (အမြန်ဆုံး)',
                  ),
                  days: analysis.cutDays,
                  dailyAmount: tr(
                    ctx,
                    '$symbol${settings.formatAmount(analysis.cutDailySaving)} / day',
                    '$symbol${settings.formatAmount(analysis.cutDailySaving)} / 日',
                    'တစ်ရက်လျှင် $symbol${settings.formatAmount(analysis.cutDailySaving)}',
                  ),
                  description: analysis.cutSummary,
                  tips: analysis.cutTips,
                  accentColor: const Color(0xFF10B981),
                  icon: Icons.content_cut_rounded,
                  onTap: () => Navigator.pop(ctx, 'cut_expenses'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null && mounted) {
      // ignore: invalid_use_of_protected_member
      setState(() {
        _selectedPlanMode = chosen;
        if (_isManualMode) {
          final double chosenDaily = chosen == 'cut_expenses'
              ? analysis.cutDailySaving
              : analysis.usualDailySaving;
          final settings = Provider.of<SettingsProvider>(context, listen: false);
          _manualDailySavingController.text = settings.formatAmount(chosenDaily);
        }
      });
    }
  }

  // Builds a selectable card inside the AI Saving Plan Advisor bottom sheet.
  Widget _buildPlanOptionCard({
    required BuildContext ctx,
    required String title,
    required int days,
    required String dailyAmount,
    required String description,
    List<String> tips = const [],
    required Color accentColor,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.4),
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accentColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: accentColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    AppLocalizations.of(ctx)!.streakDaysCount(days),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                ctx,
                'Target Pace: $dailyAmount',
                '目標ペース: $dailyAmount',
                'ရည်မှန်းချက် နှုန်းထား: $dailyAmount',
              ),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 4),
            AutoLocalizedText(
              description,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(
                  ctx,
                ).colorScheme.onSurface.withValues(alpha: 0.75),
              ),
            ),
            if (tips.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...tips.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_circle, size: 14, color: accentColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AutoLocalizedText(
                          t,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
