import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'transaction_provider.dart';
import 'settings_provider.dart';
import 'history.dart';
import 'customize_budget_page.dart';
import 'saving_page.dart';
import 'b_and_s_history_page.dart';
import 'report_provider.dart';
import 'report_detail_page.dart';
import 'category_localization.dart';
import 'auto_translator.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  // Displays a confirmation dialog before deleting a budget or saving goal.
  void _showDeleteConfirmation(
    BuildContext context,
    String title,
    VoidCallback onConfirm,
  ) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          tr(
            context,
            'Delete $title?',
            '$titleを削除しますか？',
            '$title ကို ဖျက်မည်လား?',
          ),
        ),
        content: Text(
          tr(
            context,
            'Are you sure you want to delete this $title? This action cannot be undone.',
            'この$titleを削除してもよろしいですか？この操作は元に戻せません。',
            'ဤ $title ကို ဖျက်ရန် သေချာပါသလား? ဤလုပ်ဆောင်ချက်ကို ပြန်လည်ပြင်ဆင်၍ မရပါ။',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(ctx);
              onConfirm();
            },
            child: Text(
              l10n.delete,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // Builds the Budget & Saving screen, filtering out expired items and rendering
  // active budgets, active savings goals, and the navigation button to history.
  @override
  Widget build(BuildContext context) {
    final headerColor = const Color(0xFF5442F5);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppLocalizations.of(context)!.budgetPageTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Consumer<TransactionProvider>(
        builder: (context, provider, child) {
          final now = DateTime.now();
          // Keep only recurring budgets or fixed-date budgets whose targetDate has not passed.
          final activeBudgets = provider.budgets.where((b) {
            if (b.isFixed && b.targetDate != null) {
              return !b.targetDate!.isBefore(now);
            }
            return true;
          }).toList();
          // Keep only non-completed savings goals that have not yet met their target amount.
          final activeSavings = provider.savingsGoals.where((s) {
            if (s.isCompleted) return false;
            if (s.amount > 0 && provider.getSavedAmountForGoal(s) >= s.amount) {
              return false;
            }
            if (s.isFixed && s.targetDate != null) {
              return !s.targetDate!.isBefore(now) || s.isAiProductGoal;
            }
            return true;
          }).toList();
          final settings = Provider.of<SettingsProvider>(context);
          final currency = settings.currencySymbol;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // BUDGET SECTION
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.activeBudgets,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CustomizeBudgetPage(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: Text(AppLocalizations.of(context)!.addBudget),
                      style: TextButton.styleFrom(foregroundColor: headerColor),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (activeBudgets.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        AppLocalizations.of(context)!.noActiveBudgets,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...activeBudgets.map(
                    (b) => _buildBudgetCard(context, b, provider, currency),
                  ),

                const SizedBox(height: 32),

                // SAVING SECTION
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.savingGoals,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SavingPage()),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: Text(AppLocalizations.of(context)!.newSaving),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF10B981),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (activeSavings.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        AppLocalizations.of(context)!.noActiveSavings,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...activeSavings.map(
                    (s) => _buildSavingCard(context, s, provider, currency),
                  ),

                const SizedBox(height: 32),

                // USAGE REPORTS SECTION
                _buildReportsSection(context, provider, settings, headerColor),

                const SizedBox(height: 32),

                // HISTORY BUTTON
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const BAndSHistoryPage(),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      AppLocalizations.of(context)!.budgetAndSavingHistory,
                    ),
                  ),
                ),
                const SizedBox(height: 100), // padding for bottom nav
              ],
            ),
          );
        },
      ),
    );
  }

  // Builds an active budget card, calculating the spent amount from TransactionProvider,
  // coloring the progress bar red if spending reaches >= 90%, and providing a delete button.
  Widget _buildBudgetCard(
    BuildContext context,
    Budget budget,
    TransactionProvider provider,
    String currency,
  ) {
    final spent = provider.getSpentAmountForBudget(budget);
    final limit = budget.amount;
    final percent = (limit > 0) ? (spent / limit).clamp(0.0, 1.0) : 0.0;
    final isWarning = percent >= 0.9;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: AutoLocalizedText(
                  budget.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => _showDeleteConfirmation(
                  context,
                  AppLocalizations.of(context)!.budgetPageTitle,
                  () {
                    provider.deleteBudget(budget);
                  },
                ),
              ),
            ],
          ),
          Text(
            getLocalizedCategory(context, budget.category),
            style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  AppLocalizations.of(context)!.spentText(
                    currency,
                    NumberFormat("#,##0", "en_US").format(spent),
                  ),
                  style: TextStyle(color: isWarning ? Colors.red : null),
                ),
                Text(
                  AppLocalizations.of(context)!.limitText(
                    currency,
                    NumberFormat("#,##0", "en_US").format(limit),
                  ),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: percent,
            backgroundColor: Colors.grey.shade200,
            color: isWarning ? Colors.red : const Color(0xFF5442F5),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }

  // Builds an active savings goal card, showing the product picture on the left,
  // dynamic days left (which increases if the main balance drops or goes negative),
  // how much is saved so far, and an emerald progress bar.
  Widget _buildSavingCard(
    BuildContext context,
    SavingsGoal goal,
    TransactionProvider provider,
    String currency,
  ) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final rawSaved = provider.getSavedAmountForGoal(goal);
    final saved = rawSaved.isFinite ? rawSaved : 0.0;
    final target =
        (goal.amount.isFinite && goal.amount > 0) ? goal.amount : 0.0;
    final rawPercent = (target > 0) ? (saved / target) : 0.0;
    final percent = rawPercent.isFinite ? rawPercent.clamp(0.0, 1.0) : 0.0;
    final daysLeft = provider.getDynamicDaysLeftForGoal(goal);
    final extraDays = provider.getExtraDaysAddedFromBalance(goal);
    final isNegativeSaved = saved < 0;
    final savedSign = isNegativeSaved ? '-' : '';
    final formattedSaved =
        '$savedSign$currency${settings.formatAmount(saved.abs())}';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Product Picture on the Left
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: _buildGoalThumbnail(
              goal.productImageUrl,
              size: 68,
              fallback: _buildFallbackGoalImage(),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AutoLocalizedText(
                            goal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            goal.productSite != null &&
                                    goal.productSite!.isNotEmpty
                                ? '${AutoTranslator.localizeSync(context, goal.productSite!)} • ${getLocalizedCategory(context, goal.category)}'
                                : getLocalizedCategory(context, goal.category),
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.red,
                        size: 20,
                      ),
                      onPressed: () => _showDeleteConfirmation(
                        context,
                        AppLocalizations.of(context)!.savingGoals,
                        () {
                          provider.deleteSavingsGoal(goal);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Days Left Badge + Extra Days Warning when main balance is negative
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        daysLeft == 0
                            ? AppLocalizations.of(context)!.goalReached
                            : AppLocalizations.of(
                                context,
                              )!.daysLeftCount(daysLeft),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ),
                    if (extraDays > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          AppLocalizations.of(
                            context,
                          )!.extraDaysNegativeBalance(extraDays),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.savedSoFar(formattedSaved),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isNegativeSaved ? Colors.redAccent : null,
                        ),
                      ),
                      Text(
                        AppLocalizations.of(
                          context,
                        )!.goalText(currency, settings.formatAmount(target)),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: percent,
                  backgroundColor: Colors.grey.shade200,
                  color: const Color(0xFF10B981),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Safely renders a saving goal thumbnail using SafeProductImage.
  Widget _buildGoalThumbnail(
    String? url, {
    required double size,
    required Widget fallback,
  }) {
    return SafeProductImage(
      imageUrl: url,
      width: size,
      height: size,
      cacheWidth: 140,
      fallback: fallback,
    );
  }

  // Builds a fallback icon thumbnail when a saving goal does not have a network product image.
  Widget _buildFallbackGoalImage() {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.savings_rounded,
        color: Color(0xFF10B981),
        size: 32,
      ),
    );
  }

  // Builds the Usage Reports section in the Budget tab, showing auto-generated Month-End
  // and Year-End reports as well as allowing the user to request a usage report on demand.
  Widget _buildReportsSection(
    BuildContext context,
    TransactionProvider txProvider,
    SettingsProvider settings,
    Color headerColor,
  ) {
    return Consumer<ReportProvider>(
      builder: (context, reportProvider, _) {
        final reports = reportProvider.reports;
        final unreadCount = reportProvider.unreadAutoReports.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        tr(
                          context,
                          'Usage Reports',
                          '利用レポート',
                          'အသုံးစရိတ် အစီရင်ခံစာများ',
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            tr(
                              context,
                              '$unreadCount NEW',
                              '$unreadCount 件の新着',
                              'အသစ် $unreadCount ခု',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: reportProvider.isGenerating
                      ? null
                      : () => _showRequestReportSheet(
                          context,
                          txProvider,
                          reportProvider,
                          settings,
                        ),
                  icon: const Icon(Icons.assessment_outlined, size: 20),
                  label: Text(
                    tr(
                      context,
                      'Request Report',
                      'レポート作成',
                      'အစီရင်ခံစာ တောင်းမည်',
                    ),
                  ),
                  style: TextButton.styleFrom(foregroundColor: headerColor),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                context,
                'Month-end and year-end usage reports are automatically generated by the app.',
                '月末・年末の利用レポートはアプリによって自動的に作成されます。',
                'လကုန်နှင့် နှစ်ကုန် အသုံးစရိတ် အစီရင်ခံစာများကို အက်ပ်မှ အလိုအလျောက် ဖန်တီးပေးပါမည်။',
              ),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 12),

            if (reportProvider.isGenerating)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: headerColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: headerColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: headerColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          'Generating your usage report...',
                          '利用レポートを作成中...',
                          'အသုံးစရိတ် အစီရင်ခံစာ ဖန်တီးနေပါသည်...',
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: headerColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            if (reports.isEmpty && !reportProvider.isGenerating)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.assessment_outlined,
                      size: 36,
                      color: headerColor.withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        context,
                        'No usage reports yet',
                        'まだ利用レポートがありません',
                        'အသုံးစရိတ် အစီရင်ခံစာ မရှိသေးပါ',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr(
                        context,
                        'Request a report anytime, or wait for your automatic month-end / year-end report.',
                        'いつでもレポートをリクエストできます。月末・年末には自動で作成されます。',
                        'အချိန်မရွေး အစီရင်ခံစာ တောင်းယူနိုင်ပြီး လကုန်နှင့် နှစ်ကုန်တွင် အလိုအလျောက် ဖန်တီးပေးပါမည်။',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: headerColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _showRequestReportSheet(
                        context,
                        txProvider,
                        reportProvider,
                        settings,
                      ),
                      icon: const Icon(Icons.add_chart_rounded, size: 18),
                      label: Text(
                        tr(
                          context,
                          'Request Usage Report',
                          '利用レポートをリクエスト',
                          'အသုံးစရိတ် အစီရင်ခံစာ တောင်းမည်',
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...reports.map(
                (report) => _buildReportCard(
                  context,
                  report,
                  reportProvider,
                  settings,
                ),
              ),
          ],
        );
      },
    );
  }

  // Renders an individual UsageReport summary card with Auto/Requested badge, NEW indicator,
  // income/expense/net snapshot, tap-to-open detail page, and delete action.
  Widget _buildReportCard(
    BuildContext context,
    UsageReport report,
    ReportProvider reportProvider,
    SettingsProvider settings,
  ) {
    final symbol = settings.currencySymbol;
    final dateFmt = DateFormat('yyyy/MM/dd');
    final isUnreadAuto = report.isAutoGenerated && !report.isRead;
    final Color accentColor;
    final IconData iconData;
    switch (report.periodType) {
      case ReportPeriodType.yearly:
        accentColor = const Color(0xFF9333EA);
        iconData = Icons.auto_awesome_rounded;
        break;
      case ReportPeriodType.monthly:
        accentColor = const Color(0xFF5442F5);
        iconData = Icons.calendar_month_rounded;
        break;
      case ReportPeriodType.custom:
        accentColor = const Color(0xFF0D9488);
        iconData = Icons.date_range_rounded;
        break;
    }

    final netSign = report.netBalance < 0 ? '-' : '';

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        if (isUnreadAuto) {
          reportProvider.markAsRead(report.id);
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReportDetailPage(reportId: report.id),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isUnreadAuto
                ? accentColor.withValues(alpha: 0.55)
                : Theme.of(context).dividerColor.withValues(alpha: 0.12),
            width: isUnreadAuto ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(iconData, color: accentColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            formatUsageReportTitle(context, report),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          if (isUnreadAuto)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                tr(context, 'NEW', '新着', 'အသစ်'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              report.isAutoGenerated
                                  ? tr(context, 'Auto', '自動生成', 'အလိုအလျောက်')
                                  : tr(context, 'Requested', '手動作成', 'တောင်းဆိုထား'),
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${dateFmt.format(report.startDate)} - ${dateFmt.format(report.endDate)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  onPressed: () => _showDeleteConfirmation(
                    context,
                    tr(
                      context,
                      'Usage Report',
                      '利用レポート',
                      'အသုံးစရိတ် အစီရင်ခံစာ',
                    ),
                    () {
                      reportProvider.deleteReport(report.id);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).scaffoldBackgroundColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, 'Income', '収入', 'ဝင်ငွေ'),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$symbol${settings.formatAmount(report.totalIncome)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, 'Expense', '支出', 'အသုံးစရိတ်'),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$symbol${settings.formatAmount(report.totalExpense)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          tr(context, 'Net', '収支', 'လက်ကျန်'),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$netSign$symbol${settings.formatAmount(report.netBalance.abs())}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: report.netBalance >= 0
                                ? accentColor
                                : const Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Opens a bottom sheet letting the user request an on-demand Usage Report for
  // This Month, Last Month, This Year, Last Year, or a Custom Date Range.
  void _showRequestReportSheet(
    BuildContext context,
    TransactionProvider txProvider,
    ReportProvider reportProvider,
    SettingsProvider settings,
  ) {
    final now = DateTime.now();
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthEnd = DateTime(now.year, now.month, 0);
    final thisYearStart = DateTime(now.year, 1, 1);
    final lastYearStart = DateTime(now.year - 1, 1, 1);
    final lastYearEnd = DateTime(now.year - 1, 12, 31);

    Future<void> generateAndOpen(
      ReportPeriodType periodType,
      DateTime start,
      DateTime end,
    ) async {
      final report = await reportProvider.requestUsageReport(
        periodType: periodType,
        startDate: start,
        endDate: end,
        allTransactions: txProvider.transactions,
        budgets: txProvider.budgets,
        settings: settings,
      );
      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReportDetailPage(reportId: report.id),
        ),
      );
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final dateFmt = DateFormat('yyyy/MM/dd');
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  tr(
                    sheetCtx,
                    'Request Usage Report',
                    '利用レポートをリクエスト',
                    'အသုံးစရိတ် အစီရင်ခံစာ တောင်းမည်',
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    sheetCtx,
                    'Choose the period you want the app to analyze and generate a report for.',
                    'レポートを作成する期間を選択してください。',
                    'အစီရင်ခံစာ ဖန်တီးလိုသော အချိန်ကာလကို ရွေးချယ်ပါ။',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(
                      sheetCtx,
                    ).colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 16),
                _buildReportOptionTile(
                  sheetCtx,
                  icon: Icons.calendar_today_rounded,
                  color: const Color(0xFF5442F5),
                  title: tr(sheetCtx, 'This Month', '今月', 'ယခုလ'),
                  subtitle:
                      '${dateFmt.format(thisMonthStart)} - ${dateFmt.format(now)}',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    generateAndOpen(
                      ReportPeriodType.monthly,
                      thisMonthStart,
                      now,
                    );
                  },
                ),
                _buildReportOptionTile(
                  sheetCtx,
                  icon: Icons.calendar_month_rounded,
                  color: const Color(0xFF6366F1),
                  title: tr(
                    sheetCtx,
                    'Last Month (Month-End)',
                    '先月（月末レポート）',
                    'ပြီးခဲ့သောလ (လကုန်)',
                  ),
                  subtitle:
                      '${dateFmt.format(lastMonthStart)} - ${dateFmt.format(lastMonthEnd)}',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    generateAndOpen(
                      ReportPeriodType.monthly,
                      lastMonthStart,
                      lastMonthEnd,
                    );
                  },
                ),
                _buildReportOptionTile(
                  sheetCtx,
                  icon: Icons.auto_awesome_rounded,
                  color: const Color(0xFF9333EA),
                  title: tr(sheetCtx, 'This Year', '今年', 'ယခုနှစ်'),
                  subtitle:
                      '${dateFmt.format(thisYearStart)} - ${dateFmt.format(now)}',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    generateAndOpen(
                      ReportPeriodType.yearly,
                      thisYearStart,
                      now,
                    );
                  },
                ),
                _buildReportOptionTile(
                  sheetCtx,
                  icon: Icons.history_edu_rounded,
                  color: const Color(0xFF7C3AED),
                  title: tr(
                    sheetCtx,
                    'Last Year (Year-End)',
                    '昨年（年末レポート）',
                    'ပြီးခဲ့သောနှစ် (နှစ်ကုန်)',
                  ),
                  subtitle:
                      '${dateFmt.format(lastYearStart)} - ${dateFmt.format(lastYearEnd)}',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    generateAndOpen(
                      ReportPeriodType.yearly,
                      lastYearStart,
                      lastYearEnd,
                    );
                  },
                ),
                _buildReportOptionTile(
                  sheetCtx,
                  icon: Icons.date_range_rounded,
                  color: const Color(0xFF0D9488),
                  title: tr(
                    sheetCtx,
                    'Custom Date Range',
                    'カスタム期間',
                    'စိတ်ကြိုက် ရက်စွဲကာလ',
                  ),
                  subtitle: tr(
                    sheetCtx,
                    'Pick any start and end date',
                    '開始日と終了日を自由に選択',
                    'စတင်ရက်နှင့် ပြီးဆုံးရက်ကို စိတ်ကြိုက်ရွေးပါ',
                  ),
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                      initialDateRange: DateTimeRange(
                        start: thisMonthStart,
                        end: now,
                      ),
                    );
                    if (picked != null && context.mounted) {
                      generateAndOpen(
                        ReportPeriodType.custom,
                        picked.start,
                        picked.end,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReportOptionTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
