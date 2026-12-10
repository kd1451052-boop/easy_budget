//Copyright 2026 THANT ZIN

// Licensed under the Apache License, Version 2.0 (the "License");
//you may not use this file except in compliance with the License.
//You may obtain a copy of the License at

//http://www.apache.org/licenses/LICENSE-2.0

//Unless required by applicable law or agreed to in writing, software
//distributed under the License is distributed on an "AS IS" BASIS,
//WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//See the License for the specific language governing permissions and
//limitations under the License.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'transaction_provider.dart';
import 'history.dart'; // Assuming your model is here
import 'settings_provider.dart';
import 'gamification_provider.dart';
import 'report_provider.dart';
import 'report_detail_page.dart';
import 'streak_page.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'auto_translator.dart';
import 'widgets/callout_pie_chart.dart';

enum FilterPeriod { year, month, week, today }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Color _primaryIndigo = const Color(
    0xFF5442F5,
  ); // Matches the Figma prototype
  FilterPeriod _selectedPeriod = FilterPeriod.year;
  int _periodOffset = 0;

  // Checks and updates the user's daily streak in GamificationProvider once HomePage mounts.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<GamificationProvider>(
        context,
        listen: false,
      ).checkAppOpened();
    });
  }

  // Returns the localized display label for the currently selected FilterPeriod (Year, Month, Week, or Today).
  String _getPeriodLabel() {
    final now = DateTime.now();
    final l10n = AppLocalizations.of(context)!;
    final months = [
      l10n.monthJan,
      l10n.monthFeb,
      l10n.monthMar,
      l10n.monthApr,
      l10n.monthMay,
      l10n.monthJun,
      l10n.monthJul,
      l10n.monthAug,
      l10n.monthSep,
      l10n.monthOct,
      l10n.monthNov,
      l10n.monthDec,
    ];
    switch (_selectedPeriod) {
      case FilterPeriod.year:
        if (_periodOffset == 0) return l10n.thisYear;
        return '${now.year + _periodOffset}';
      case FilterPeriod.month:
        if (_periodOffset == 0) return l10n.thisMonth;
        final targetMonth = DateTime(now.year, now.month + _periodOffset);
        if (targetMonth.year != now.year) {
          return '${months[targetMonth.month - 1]} ${targetMonth.year}';
        }
        return months[targetMonth.month - 1];
      case FilterPeriod.week:
        if (_periodOffset == 0) return l10n.thisWeek;
        DateTime startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        startOfWeek = DateTime(
          startOfWeek.year,
          startOfWeek.month,
          startOfWeek.day + (_periodOffset * 7),
        );
        final endOfWeek = startOfWeek.add(const Duration(days: 6));
        if (startOfWeek.month == endOfWeek.month) {
          return '${months[startOfWeek.month - 1]} ${startOfWeek.day} - ${endOfWeek.day}';
        }
        return '${months[startOfWeek.month - 1]} ${startOfWeek.day} - ${months[endOfWeek.month - 1]} ${endOfWeek.day}';
      case FilterPeriod.today:
        if (_periodOffset == 0) return l10n.today;
        final targetDate = DateTime(
          now.year,
          now.month,
          now.day + _periodOffset,
        );
        if (targetDate.year != now.year) {
          return '${months[targetDate.month - 1]} ${targetDate.day}, ${targetDate.year}';
        }
        return '${months[targetDate.month - 1]} ${targetDate.day}';
    }
  }

  // Filters all transactions to only those occurring within the active _selectedPeriod and _periodOffset.
  List<AppTransaction> _getFilteredTransactions(List<AppTransaction> all) {
    final now = DateTime.now();
    return all.where((t) {
      if (_selectedPeriod == FilterPeriod.year) {
        return t.dateTime.year == now.year + _periodOffset;
      } else if (_selectedPeriod == FilterPeriod.month) {
        final targetMonth = DateTime(now.year, now.month + _periodOffset);
        return t.dateTime.year == targetMonth.year &&
            t.dateTime.month == targetMonth.month;
      } else if (_selectedPeriod == FilterPeriod.week) {
        DateTime startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        startOfWeek = DateTime(
          startOfWeek.year,
          startOfWeek.month,
          startOfWeek.day + (_periodOffset * 7),
        );
        DateTime endOfWeek = startOfWeek.add(const Duration(days: 7));
        return !t.dateTime.isBefore(startOfWeek) &&
            t.dateTime.isBefore(endOfWeek);
      } else {
        final targetDate = DateTime(
          now.year,
          now.month,
          now.day + _periodOffset,
        );
        return t.dateTime.year == targetDate.year &&
            t.dateTime.month == targetDate.month &&
            t.dateTime.day == targetDate.day;
      }
    }).toList();
  }

  // Aggregates expense transactions by category into ExpenseSliceData items with distinct colors and icons.
  List<ExpenseSliceData> _getExpenseSlices(List<AppTransaction> transactions) {
    final expenses = transactions
        .where((t) => t.type == TransactionType.expense)
        .toList();
    final Map<String, double> categoryAmounts = {};
    final Map<String, IconData> categoryIcons = {};

    for (final t in expenses) {
      if (!t.amount.isFinite || t.amount <= 0) continue;
      categoryAmounts[t.category] =
          (categoryAmounts[t.category] ?? 0.0) + t.amount;
      categoryIcons[t.category] = t.icon;
    }

    final total = categoryAmounts.values.fold<double>(0.0, (s, v) => s + v);
    if (total <= 0) return const [];

    // Distinct, high-contrast palette inspired by the reference callout pie chart
    const List<Color> palette = [
      Color(0xFF4272A7), // Steel Blue
      Color(0xFFAA4643), // Crimson Terracotta
      Color(0xFF89A54E), // Olive Green
      Color(0xFF71588F), // Muted Purple
      Color(0xFF4198AF), // Teal Cyan
      Color(0xFFDB843D), // Warm Orange
      Color(0xFF5442F5), // Indigo
      Color(0xFF10B981), // Emerald
      Color(0xFF93A9CF), // Periwinkle
      Color(0xFFD19392), // Rose
      Color(0xFFB9CD96), // Sage
      Color(0xFFA99BBD), // Lavender
    ];

    int index = 0;
    return categoryAmounts.entries
        .where((entry) => entry.value.isFinite && entry.value > 0)
        .map((entry) {
          final safeValue = entry.value.clamp(0.0, 1e12);
          final pct = (safeValue / total) * 100.0;
          final color = palette[index % palette.length];
          final icon = categoryIcons[entry.key] ?? Icons.category;
          index++;
          return ExpenseSliceData(
            category: entry.key,
            value: safeValue,
            percentage: pct,
            icon: icon,
            color: color,
          );
        })
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final currencySymbol = settings.currencySymbol;
    return Scaffold(
      backgroundColor: Theme.of(
        context,
      ).scaffoldBackgroundColor, // Softer background
      body: Consumer<TransactionProvider>(
        builder: (context, provider, child) {
          final filteredTransactions = _getFilteredTransactions(
            provider.transactions,
          );
          double filteredIncome = 0;
          double filteredExpense = 0;
          for (var t in filteredTransactions) {
            if (t.type == TransactionType.income) filteredIncome += t.amount;
            if (t.type == TransactionType.expense) filteredExpense += t.amount;
          }
          double filteredBalance = filteredIncome - filteredExpense;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeroHeader(
                filteredBalance,
                filteredIncome,
                filteredExpense,
              ),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Auto-generated Month-End / Year-End Usage Report Notification Banner
                      _buildReportNotificationBanner(settings),

                      // Active Saving Goals Section (placed between Income & Expense and Expense Analytics)
                      _buildActiveSavingGoalsSection(provider, currencySymbol),

                      // Analytics Section
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                        child: Text(
                          AppLocalizations.of(context)!.expenseAnalytics,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Container(
                          height: 280,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: filteredExpense > 0
                              ? CalloutPieChart(
                                  slices: _getExpenseSlices(
                                    filteredTransactions,
                                  ),
                                  currencySymbol: currencySymbol,
                                )
                              : Center(
                                  child: Text(
                                    AppLocalizations.of(context)!.noExpensesYet,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                ),
                        ),
                      ),

                      // Warnings Section
                      _buildWarnings(provider, currencySymbol),
                      const SizedBox(height: 100), // Room for bottom nav & FAB
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- UI WIDGET EXTRACTS ---

  // Builds the top indigo header card containing the tappable Streak pill,
  // period filter dropdown, net balance display, and Income/Expense summary cards.
  Widget _buildHeroHeader(double balance, double income, double expense) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 32),
      decoration: BoxDecoration(
        color: _primaryIndigo,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Column(
        children: [
          // Streak Banner (tappable -> opens Duolingo-style StreakPage)
          Consumer<GamificationProvider>(
            builder: (context, gamification, child) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const StreakPage()),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            color: Colors.orangeAccent,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            AppLocalizations.of(
                              context,
                            )!.dayStreakBanner(gamification.currentStreak),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() < 50) return;
              setState(() {
                if (velocity > 0) {
                  // Swiped right -> previous period (pulling left side into view)
                  _periodOffset -= 1;
                } else {
                  // Swiped left -> next period (pulling right side into view)
                  _periodOffset += 1;
                }
              });
            },
            child: PopupMenuButton<FilterPeriod>(
              initialValue: _selectedPeriod,
              onSelected: (FilterPeriod result) {
                setState(() {
                  _selectedPeriod = result;
                  _periodOffset = 0;
                });
              },
              offset: const Offset(0, 30),
              color: Theme.of(context).cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<FilterPeriod>>[
                    PopupMenuItem<FilterPeriod>(
                      value: FilterPeriod.year,
                      child: Text(AppLocalizations.of(context)!.thisYear),
                    ),
                    PopupMenuItem<FilterPeriod>(
                      value: FilterPeriod.month,
                      child: Text(AppLocalizations.of(context)!.thisMonth),
                    ),
                    PopupMenuItem<FilterPeriod>(
                      value: FilterPeriod.week,
                      child: Text(AppLocalizations.of(context)!.thisWeek),
                    ),
                    PopupMenuItem<FilterPeriod>(
                      value: FilterPeriod.today,
                      child: Text(AppLocalizations.of(context)!.today),
                    ),
                  ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chevron_left,
                      color: Colors.white54,
                      size: 16,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      _getPeriodLabel(),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      color: Colors.white70,
                      size: 16,
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right,
                      color: Colors.white54,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Builder(
            builder: (context) {
              final settings = Provider.of<SettingsProvider>(context);
              final sign = balance < 0 ? '-' : '';
              return Text(
                '$sign${settings.currencySymbol}${settings.formatAmount(balance.abs())}',
                style: TextStyle(
                  color: balance >= 0 ? Colors.greenAccent : Colors.redAccent,
                  fontSize: 40,
                  fontWeight: FontWeight.bold,
                ),
              );
            },
          ),
          const SizedBox(height: 32),

          // Glassmorphism Cards
          Row(
            children: [
              Expanded(
                child: _buildGlassCard(
                  AppLocalizations.of(context)!.income,
                  income,
                  Icons.arrow_upward,
                  const Color(0xFF10B981),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildGlassCard(
                  AppLocalizations.of(context)!.expense,
                  expense,
                  Icons.arrow_downward,
                  const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Builds a semi-transparent summary card inside the hero header for displaying total Income or Expense.
  Widget _buildGlassCard(
    String label,
    double amount,
    IconData icon,
    Color iconColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final settings = Provider.of<SettingsProvider>(context);
              return Text(
                '${settings.currencySymbol}${settings.formatAmount(amount)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // Evaluates active budgets (>= 90% spent) and savings goals (behind schedule)
  // to generate warning alert tiles on the dashboard.
  Widget _buildWarnings(TransactionProvider provider, String currency) {
    final now = DateTime.now();
    List<Widget> warnings = [];

    // Check Budgets
    for (var budget in provider.budgets) {
      if (budget.isFixed &&
          budget.targetDate != null &&
          budget.targetDate!.isBefore(now)) {
        continue; // Expired
      }

      final spent = provider.getSpentAmountForBudget(budget);
      if (budget.amount > 0 && spent >= budget.amount * 0.9) {
        warnings.add(
          _buildWarningTile(
            icon: Icons.warning_amber_rounded,
            color: Colors.red,
            title: AppLocalizations.of(context)!.budgetAlert(budget.name),
            subtitle: AppLocalizations.of(context)!.budgetSpentWarning(
              currency,
              NumberFormat("#,##0", "en_US").format(spent),
              NumberFormat("#,##0", "en_US").format(budget.amount),
            ),
          ),
        );
      }
    }

    // Check Savings
    for (var goal in provider.savingsGoals) {
      if (goal.isCompleted) continue;
      if (goal.isFixed &&
          goal.targetDate != null &&
          goal.targetDate!.isBefore(now)) {
        continue; // Expired
      }

      final saved = provider.getSavedAmountForGoal(goal);
      if (goal.amount > 0 && saved >= goal.amount) {
        continue; // Already reached
      }
      if (goal.amount > 0) {
        bool showWarning = false;

        if (goal.isFixed && goal.targetDate != null) {
          final totalDuration = goal.targetDate!
              .difference(goal.createdAt)
              .inDays;
          final elapsedDuration = now.difference(goal.createdAt).inDays;
          if (totalDuration > 0 &&
              (elapsedDuration / totalDuration) >= 0.5 &&
              (saved / goal.amount) < 0.5) {
            showWarning = true;
          }
        } else if (!goal.isFixed && goal.period != null) {
          if (goal.period == BudgetPeriod.monthly &&
              now.day >= 24 &&
              saved < goal.amount) {
            showWarning = true;
          }
          if (goal.period == BudgetPeriod.weekly &&
              now.weekday >= 6 &&
              saved < goal.amount) {
            showWarning = true;
          }
          if (goal.period == BudgetPeriod.yearly &&
              now.month >= 11 &&
              saved < goal.amount) {
            showWarning = true;
          }
        }

        if (showWarning) {
          warnings.add(
            _buildWarningTile(
              icon: Icons.track_changes,
              color: Colors.orange,
              title: AppLocalizations.of(
                context,
              )!.savingsFallingBehind(goal.name),
              subtitle: AppLocalizations.of(context)!.savingsWarning(
                currency,
                NumberFormat("#,##0", "en_US").format(saved),
                NumberFormat("#,##0", "en_US").format(goal.amount),
              ),
            ),
          );
        }
      }
    }

    if (warnings.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)!.alertsInsights,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          ...warnings,
        ],
      ),
    );
  }

  // Builds a styled alert banner tile for a budget or savings warning.
  Widget _buildWarningTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AutoLocalizedText(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold, color: color),
                ),
                const SizedBox(height: 4),
                AutoLocalizedText(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Renders the active Saving Goals section on HomePage right between the Income & Expense
  // hero cards and the Expense Analytics pie chart, showing the item picture on the left,
  // dynamic days left, and how much is saved so far (adjusting with the main balance).
  // Reached/completed goals are automatically removed from here and posted to B&S History.
  Widget _buildActiveSavingGoalsSection(
    TransactionProvider provider,
    String currency,
  ) {
    final now = DateTime.now();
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

    if (activeSavings.isEmpty) {
      return const SizedBox.shrink();
    }

    final settings = Provider.of<SettingsProvider>(context, listen: false);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)!.savingGoals,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          ...activeSavings.map((goal) {
            final rawSaved = provider.getSavedAmountForGoal(goal);
            final saved = rawSaved.isFinite ? rawSaved : 0.0;
            final target = (goal.amount.isFinite && goal.amount > 0)
                ? goal.amount
                : 0.0;
            final rawPercent = (target > 0) ? (saved / target) : 0.0;
            final percent = rawPercent.isFinite
                ? rawPercent.clamp(0.0, 1.0)
                : 0.0;
            final daysLeft = provider.getDynamicDaysLeftForGoal(goal);
            final extraDays = provider.getExtraDaysAddedFromBalance(goal);
            final isNegativeSaved = saved < 0;
            final savedSign = isNegativeSaved ? '-' : '';
            final formattedSaved =
                '$savedSign$currency${settings.formatAmount(saved.abs())}';
            final formattedTarget = '$currency${settings.formatAmount(target)}';

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Picture of the item on the left
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _buildGoalThumbnail(
                      goal.productImageUrl,
                      size: 64,
                      fallback: _buildHomeFallbackGoalImage(),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Days left and how much saved so far on the right
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: AutoLocalizedText(
                                goal.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF10B981,
                                ).withValues(alpha: 0.12),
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
                          ],
                        ),
                        if (goal.productSite != null &&
                            goal.productSite!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          AutoLocalizedText(
                            goal.productSite!,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                        if (extraDays > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            AppLocalizations.of(
                              context,
                            )!.extraDaysNegativeBalance(extraDays),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.redAccent,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                AppLocalizations.of(
                                  context,
                                )!.savedSoFar(formattedSaved),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isNegativeSaved
                                      ? Colors.redAccent
                                      : const Color(0xFF10B981),
                                ),
                              ),
                              Text(
                                formattedTarget,
                                style: const TextStyle(
                                  fontSize: 12,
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
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // Safely renders a saving goal thumbnail using SafeProductImage so non-200 HTTP responses
  // never throw NetworkImageLoadException.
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

  // Fallback thumbnail icon for saving goals without a product image URL on HomePage.
  Widget _buildHomeFallbackGoalImage() {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.savings_rounded,
        color: Color(0xFF10B981),
        size: 30,
      ),
    );
  }

  // Displays a notification banner on the Main/Home page whenever the app automatically
  // generates a new Month-End or Year-End Usage Report.
  Widget _buildReportNotificationBanner(SettingsProvider settings) {
    return Consumer<ReportProvider>(
      builder: (context, reportProvider, _) {
        final unread = reportProvider.unreadAutoReports;
        if (unread.isEmpty) return const SizedBox.shrink();

        final symbol = settings.currencySymbol;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
          child: Column(
            children: unread.map((report) {
              final isYearly = report.periodType == ReportPeriodType.yearly;
              final accentColor = isYearly
                  ? const Color(0xFF9333EA)
                  : _primaryIndigo;
              final reportTitle = formatUsageReportTitle(context, report);
              final headline = isYearly
                  ? tr(
                      context,
                      'New Year-End Usage Report Ready!',
                      '年末利用レポートが作成されました！',
                      'နှစ်ကုန် အသုံးစရိတ် အစီရင်ခံစာ အသစ် ထွက်ရှိပါပြီ!',
                    )
                  : tr(
                      context,
                      'New Month-End Usage Report Ready!',
                      '月末利用レポートが作成されました！',
                      'လကုန် အသုံးစရိတ် အစီရင်ခံစာ အသစ် ထွက်ရှိပါပြီ!',
                    );

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accentColor.withValues(alpha: 0.14),
                      accentColor.withValues(alpha: 0.05),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.4),
                    width: 1.3,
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
                            color: accentColor,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            isYearly
                                ? Icons.auto_awesome_rounded
                                : Icons.notifications_active_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accentColor,
                                      borderRadius: BorderRadius.circular(10),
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
                                  Text(
                                    reportTitle,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: accentColor,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                headline,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tr(
                                  context,
                                  'Income: $symbol${settings.formatAmount(report.totalIncome)}  •  Expense: $symbol${settings.formatAmount(report.totalExpense)}',
                                  '収入: $symbol${settings.formatAmount(report.totalIncome)}  •  支出: $symbol${settings.formatAmount(report.totalExpense)}',
                                  'ဝင်ငွေ: $symbol${settings.formatAmount(report.totalIncome)}  •  အသုံးစရိတ်: $symbol${settings.formatAmount(report.totalExpense)}',
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: tr(context, 'Dismiss', '閉じる', 'ပိတ်မည်'),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: 0.55),
                          ),
                          onPressed: () => reportProvider.markAsRead(report.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accentColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () {
                          reportProvider.markAsRead(report.id);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ReportDetailPage(reportId: report.id),
                            ),
                          );
                        },
                        icon: const Icon(Icons.assessment_rounded, size: 18),
                        label: Text(
                          tr(
                            context,
                            'View Usage Report',
                            '利用レポートを見る',
                            'အသုံးစရိတ် အစီရင်ခံစာ ကြည့်မည်',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}
