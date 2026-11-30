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
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'gamification_provider.dart';
import 'main_navigation_screen.dart';
import 'transaction_provider.dart';
import 'history.dart';
import 'settings_provider.dart';
import 'currency_input_formatter.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'category_localization.dart';

class AddExpenseScreen extends StatefulWidget {
  final DateTime? initialDate;

  const AddExpenseScreen({super.key, this.initialDate});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

/// A manually entered receipt line (item name + price).
class _ItemEntry {
  final nameController = TextEditingController();
  final priceController = TextEditingController();

  // Parses the numeric price from the formatted priceController text.
  double get price =>
      double.tryParse(priceController.text.replaceAll(',', '')) ?? 0.0;

  // Disposes both item name and item price text controllers.
  void dispose() {
    nameController.dispose();
    priceController.dispose();
  }
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  // Controllers for transaction amount, note, merchant name, and dynamic itemized lines.
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _merchantController = TextEditingController();
  final List<_ItemEntry> _items = [];

  // Tracks selected transaction type (Expense/Income), category, icon, and separate date & optional time.
  TransactionType _selectedType = TransactionType.expense;
  String _selectedCategory = 'Food';
  IconData _selectedIcon = Icons.fastfood; // Added to track custom icons
  late DateTime _selectedDate; // Selected date (year, month, day)
  TimeOfDay? _selectedTime; // Optional time of day (null when not specified)

  @override
  void initState() {
    super.initState();
    final init = widget.initialDate ?? DateTime.now();
    _selectedDate = DateTime(init.year, init.month, init.day);
    _selectedTime = null;
  }

  final List<String> _expenseCategories = [
    'Food',
    'Transport',
    'Bill',
    'Rent',
    'Shopping',
  ];

  final List<String> _incomeCategories = [
    'Salary',
    'Investment',
    'Gift',
    'Bonus',
  ];

  // Grid of 16 icons for the Custom Category Modal
  final List<IconData> _availableIcons = [
    Icons.star,
    Icons.bolt,
    Icons.coffee,
    Icons.fitness_center,
    Icons.flight,
    Icons.gamepad,
    Icons.medical_services,
    Icons.pets,
    Icons.school,
    Icons.local_bar,
    Icons.build,
    Icons.card_giftcard,
    Icons.movie,
    Icons.headset,
    Icons.directions_bike,
    Icons.attach_money,
  ];

  // Disposes all main and itemized line text controllers when the screen closes.
  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _merchantController.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  // Appends a new blank itemized receipt line to _items.
  void _addItemRow() {
    setState(() => _items.add(_ItemEntry()));
  }

  // Removes an itemized receipt line at [index], disposes its controllers, and recalculates the total.
  void _removeItemRow(int index) {
    setState(() => _items.removeAt(index).dispose());
    _syncTotalFromItems();
  }

  /// Keeps the total in sync with the item prices (user can still edit it).
  void _syncTotalFromItems() {
    final total = _items.fold<double>(0.0, (sum, i) => sum + i.price);
    _amountController.text = total > 0
        ? NumberFormat('#,##0.##', 'en_US').format(total)
        : '';
  }

  /// Builds the description in the same format the receipt scanner uses.
  String _buildDescription(String symbol) {
    final buffer = StringBuffer();
    final merchant = _merchantController.text.trim();
    if (_selectedType == TransactionType.expense) {
      if (merchant.isNotEmpty) buffer.writeln(merchant);
      for (final item in _items) {
        final name = item.nameController.text.trim();
        if (name.isEmpty && item.price <= 0) continue;
        final price = NumberFormat('#,##0.##', 'en_US').format(item.price);
        buffer.writeln(
          '- ${name.isEmpty ? AppLocalizations.of(context)!.unknownItem : name}: $symbol$price',
        );
      }
    }
    final note = _noteController.text.trim();
    if (note.isNotEmpty) buffer.writeln(note);
    final result = buffer.toString().trim();
    return result.isEmpty ? AppLocalizations.of(context)!.noNote : result;
  }

  // Validates the entered amount, creates an AppTransaction, saves it to TransactionProvider,
  // updates GamificationProvider (streak & first_expense badge), and navigates home.
  void _handleSave() {
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '')) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.enterValidAmount)),
      );
      return;
    }

    final effectiveDateTime = _selectedTime != null
        ? DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
            _selectedTime!.hour,
            _selectedTime!.minute,
          )
        : DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
          );

    final tx = AppTransaction(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: _selectedType,
      category: _selectedCategory,
      description: _buildDescription(
        Provider.of<SettingsProvider>(context, listen: false).currencySymbol,
      ),
      amount: amount,
      dateTime: effectiveDateTime, // Uses the selected date and optional time
      iconCodePoint: _selectedIcon.codePoint, // Uses the active icon
      iconColorValue:
          (_selectedType == TransactionType.income ? Colors.green : Colors.red)
              .toARGB32(),
    );

    Provider.of<TransactionProvider>(context, listen: false).addTransaction(tx);
    Provider.of<GamificationProvider>(
      context,
      listen: false,
    ).addTransactionEvent();

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(effectiveDateTime);
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation1, animation2) =>
              const MainNavigationScreen(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
        (route) => false,
      );
    }
  }

  // Gets default icons for the standard string categories
  IconData _getIconForCategory(String category) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    // For custom icons, we MUST do a constant lookup to allow Flutter to tree-shake icon fonts
    const List<IconData> allKnownIcons = [
      Icons.star,
      Icons.bolt,
      Icons.coffee,
      Icons.fitness_center,
      Icons.flight,
      Icons.gamepad,
      Icons.medical_services,
      Icons.pets,
      Icons.school,
      Icons.local_bar,
      Icons.build,
      Icons.card_giftcard,
      Icons.movie,
      Icons.headset,
      Icons.directions_bike,
      Icons.attach_money,
      Icons.fastfood,
      Icons.directions_car,
      Icons.receipt_long,
      Icons.home,
      Icons.shopping_bag,
      Icons.trending_up,
      Icons.restaurant,
      Icons.more_horiz,
    ];

    if (_selectedType == TransactionType.expense &&
        settings.customExpenseCategories.containsKey(category)) {
      final code = settings.customExpenseCategories[category]!;
      return allKnownIcons.firstWhere(
        (i) => i.codePoint == code,
        orElse: () => Icons.more_horiz,
      );
    }
    if (_selectedType == TransactionType.income &&
        settings.customIncomeCategories.containsKey(category)) {
      final code = settings.customIncomeCategories[category]!;
      return allKnownIcons.firstWhere(
        (i) => i.codePoint == code,
        orElse: () => Icons.more_horiz,
      );
    }

    switch (category) {
      case 'Food':
        return Icons.fastfood;
      case 'Transport':
        return Icons.directions_car;
      case 'Bill':
        return Icons.receipt_long;
      case 'Debt':
        return Icons.money;
      case 'Rent':
        return Icons.home;
      case 'Shopping':
        return Icons.shopping_bag;
      case 'Salary':
        return Icons.attach_money;
      case 'Investment':
        return Icons.trending_up;
      case 'Gift':
        return Icons.card_giftcard;
      case 'Bonus':
        return Icons.star;
      case 'water_bill':
        return Icons.water_drop;
      case 'internet_bill':
        return Icons.wifi;
      case 'electricity_bill':
        return Icons.lightbulb;
      default:
        return Icons.more_horiz;
    }
  }

  // Deletes a user-created custom category from SettingsProvider and resets selection if active.
  void _deleteCustomCategory(String cat) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (_selectedType == TransactionType.expense) {
      settings.removeCustomExpenseCategory(cat);
    } else {
      settings.removeCustomIncomeCategory(cat);
    }
    if (_selectedCategory == cat) {
      setState(() {
        _selectedCategory = _selectedType == TransactionType.expense
            ? _expenseCategories.first
            : _incomeCategories.first;
        _selectedIcon = _getIconForCategory(_selectedCategory);
      });
    }
  }

  // FIXED: Replaced standard AlertDialog with the Figma-style Bottom Sheet Modal
  void _showAddCategoryModal() {
    String customName = '';
    IconData customIcon = Icons.star;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                top: 24,
                left: 24,
                right: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)!.customizeCategory,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)!.categoryName,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (val) => customName = val,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    AppLocalizations.of(context)!.selectIcon,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 180,
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                          ),
                      itemCount: _availableIcons.length,
                      itemBuilder: (context, index) {
                        final icon = _availableIcons[index];
                        final isSelected = customIcon == icon;
                        return InkWell(
                          onTap: () => setModalState(() => customIcon = icon),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF5442F5)
                                  : Colors.grey[200],
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              icon,
                              color: isSelected
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF5442F5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        if (customName.trim().isNotEmpty) {
                          final settings = Provider.of<SettingsProvider>(
                            context,
                            listen: false,
                          );

                          // Pre-check for limits
                          if (_selectedType == TransactionType.expense) {
                            if (!_expenseCategories.contains(customName) &&
                                !settings.customExpenseCategories.containsKey(
                                  customName,
                                )) {
                              if (settings.customExpenseCategories.length >=
                                  10) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.customExpenseLimitReached,
                                    ),
                                  ),
                                );
                                return;
                              }
                            }
                          } else {
                            if (!_incomeCategories.contains(customName) &&
                                !settings.customIncomeCategories.containsKey(
                                  customName,
                                )) {
                              if (settings.customIncomeCategories.length >=
                                  10) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.customIncomeLimitReached,
                                    ),
                                  ),
                                );
                                return;
                              }
                            }
                          }

                          setState(() {
                            if (_selectedType == TransactionType.expense) {
                              if (!_expenseCategories.contains(customName) &&
                                  !settings.customExpenseCategories.containsKey(
                                    customName,
                                  )) {
                                settings.addCustomExpenseCategory(
                                  customName,
                                  customIcon.codePoint,
                                );
                              }
                            } else {
                              if (!_incomeCategories.contains(customName) &&
                                  !settings.customIncomeCategories.containsKey(
                                    customName,
                                  )) {
                                settings.addCustomIncomeCategory(
                                  customName,
                                  customIcon.codePoint,
                                );
                              }
                            }
                            _selectedCategory = customName;
                            _selectedIcon = customIcon;
                          });
                          Navigator.pop(context);
                        }
                      },
                      child: Text(
                        AppLocalizations.of(context)!.saveCustomCategory,
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Helper to format date only (YYYY/MM/DD)
  String _formatDateOnly(DateTime date) {
    return "${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}";
  }

  // Helper to format optional time (HH:mm)
  String _formatTimeOnly(TimeOfDay time) {
    return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
  }

  InputDecoration _fieldDecoration(
    String hint,
    Color focusColor, {
    IconData? icon,
  }) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
      ),
      prefixIcon: icon == null ? null : Icon(icon, size: 20),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(Colors.grey.shade300),
      enabledBorder: border(Colors.grey.shade300),
      focusedBorder: border(focusColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    // FIXED: Dynamic colors and titles based on Expense/Income selection
    final settings = Provider.of<SettingsProvider>(context);
    final currentCategories = _selectedType == TransactionType.expense
        ? [..._expenseCategories, ...settings.customExpenseCategories.keys]
        : [..._incomeCategories, ...settings.customIncomeCategories.keys];
    final isExpense = _selectedType == TransactionType.expense;
    final headerColor = isExpense
        ? const Color(0xFF5442F5)
        : const Color(0xFF10B981);
    final headerTitle = isExpense
        ? AppLocalizations.of(context)!.addExpense
        : AppLocalizations.of(context)!.addIncome;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            // --- TOP HEADER SECTION ---
            Container(
              padding: const EdgeInsets.only(
                top: 60,
                left: 24,
                right: 24,
                bottom: 40,
              ),
              decoration: BoxDecoration(
                color: headerColor, // Dynamic color
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            Navigator.of(context).pushAndRemoveUntil(
                              PageRouteBuilder(
                                pageBuilder:
                                    (context, animation1, animation2) =>
                                        const MainNavigationScreen(),
                                transitionDuration: Duration.zero,
                                reverseTransitionDuration: Duration.zero,
                              ),
                              (route) => false,
                            );
                          }
                        },
                      ),
                      Text(
                        headerTitle, // Dynamic Title
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Expense / Income Toggle
                  Container(
                    height: 48,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _selectedType = TransactionType.expense;
                              if (!_expenseCategories.contains(
                                _selectedCategory,
                              )) {
                                _selectedCategory = _expenseCategories.first;
                                _selectedIcon = _getIconForCategory(
                                  _selectedCategory,
                                );
                              }
                            }),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isExpense
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                AppLocalizations.of(context)!.expense,
                                style: TextStyle(
                                  color: isExpense ? headerColor : Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _selectedType = TransactionType.income;
                              if (!_incomeCategories.contains(
                                _selectedCategory,
                              )) {
                                _selectedCategory = _incomeCategories.first;
                                _selectedIcon = _getIconForCategory(
                                  _selectedCategory,
                                );
                              }
                            }),
                            child: Container(
                              decoration: BoxDecoration(
                                color: !isExpense
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                AppLocalizations.of(context)!.income,
                                style: TextStyle(
                                  color: !isExpense
                                      ? headerColor
                                      : Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Amount Input
                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [CurrencyInputFormatter()],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      prefixText:
                          '${Provider.of<SettingsProvider>(context).currencySymbol} ',
                      prefixStyle: const TextStyle(
                        color: Colors.white70,
                        fontSize: 24,
                      ),
                      border: InputBorder.none,
                      hintText: "0.00",
                      hintStyle: const TextStyle(color: Colors.white38),
                    ),
                  ),
                ],
              ),
            ),

            // --- BOTTOM FORM SECTION ---
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)!.category,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      ...currentCategories.map((cat) {
                        bool isSelected = _selectedCategory == cat;
                        bool isCustom = _selectedType == TransactionType.expense
                            ? !_expenseCategories.contains(cat)
                            : !_incomeCategories.contains(cat);

                        return GestureDetector(
                          onTap: () => setState(() {
                            _selectedCategory = cat;
                            _selectedIcon = _getIconForCategory(
                              cat,
                            ); // Syncs standard icon
                          }),
                          onLongPress: isCustom
                              ? () {
                                  _deleteCustomCategory(cat);
                                }
                              : null,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? headerColor.withValues(alpha: 0.1)
                                      : Colors.white,
                                  border: Border.all(
                                    color: isSelected
                                        ? headerColor
                                        : Colors.grey.shade300,
                                  ),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _getIconForCategory(cat),
                                      size: 16,
                                      color: isSelected
                                          ? headerColor
                                          : Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                                .withValues(alpha: 0.6),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      getLocalizedCategory(context, cat),
                                      style: TextStyle(
                                        color: isSelected
                                            ? headerColor
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.6),
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isCustom)
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: GestureDetector(
                                    onTap: () => _deleteCustomCategory(cat),
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),

                      // Custom Category Button triggers Modal
                      GestureDetector(
                        onTap: () {
                          if (isExpense &&
                              settings.customExpenseCategories.length >= 10) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.customExpenseLimitReachedDeleteFirst,
                                ),
                              ),
                            );
                            return;
                          }
                          if (!isExpense &&
                              settings.customIncomeCategories.length >= 10) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.customIncomeLimitReachedDeleteFirst,
                                ),
                              ),
                            );
                            return;
                          }
                          _showAddCategoryModal();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            AppLocalizations.of(context)!.customPlus,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Separate Date Picker and Optional Time Picker
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Date Picker (Required)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context)!.date,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () async {
                                final DateTime? pickedDate =
                                    await showDatePicker(
                                      context: context,
                                      initialDate: _selectedDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2030),
                                    );
                                if (pickedDate != null) {
                                  setState(() {
                                    _selectedDate = DateTime(
                                      pickedDate.year,
                                      pickedDate.month,
                                      pickedDate.day,
                                    );
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _formatDateOnly(_selectedDate),
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.calendar_today_outlined,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withValues(alpha: 0.5),
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // 2. Time Picker (Optional)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context)!.timeOptional,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () async {
                                final TimeOfDay? pickedTime =
                                    await showTimePicker(
                                      context: context,
                                      initialTime:
                                          _selectedTime ?? TimeOfDay.now(),
                                    );
                                if (pickedTime != null) {
                                  setState(() {
                                    _selectedTime = pickedTime;
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _selectedTime != null
                                            ? _formatTimeOnly(_selectedTime!)
                                            : AppLocalizations.of(
                                                context,
                                              )!.optionalHint,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: _selectedTime != null
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.onSurface
                                              : Theme.of(context)
                                                    .colorScheme
                                                    .onSurface
                                                    .withValues(alpha: 0.45),
                                        ),
                                      ),
                                    ),
                                    if (_selectedTime != null)
                                      GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _selectedTime = null;
                                          });
                                        },
                                        child: Icon(
                                          Icons.close,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withValues(alpha: 0.5),
                                          size: 18,
                                        ),
                                      )
                                    else
                                      Icon(
                                        Icons.access_time_outlined,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.5),
                                        size: 18,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  if (isExpense) ...[
                    Text(
                      AppLocalizations.of(context)!.merchantShopName,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _merchantController,
                      textCapitalization: TextCapitalization.words,
                      decoration: _fieldDecoration(
                        AppLocalizations.of(context)!.merchantHint,
                        headerColor,
                        icon: Icons.storefront_outlined,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      AppLocalizations.of(context)!.itemsOptional,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (int i = 0; i < _items.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _items[i].nameController,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: _fieldDecoration(
                                  AppLocalizations.of(context)!.itemNameHint,
                                  headerColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _items[i].priceController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: [CurrencyInputFormatter()],
                                onChanged: (_) => _syncTotalFromItems(),
                                decoration: _fieldDecoration(
                                  AppLocalizations.of(context)!.itemPriceHint,
                                  headerColor,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                color: Colors.red,
                              ),
                              onPressed: () => _removeItemRow(i),
                            ),
                          ],
                        ),
                      ),
                    TextButton.icon(
                      onPressed: _addItemRow,
                      icon: Icon(Icons.add, color: headerColor),
                      label: Text(
                        AppLocalizations.of(context)!.addItem,
                        style: TextStyle(color: headerColor),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  Text(
                    AppLocalizations.of(context)!.note,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteController,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context)!.whatWasThisFor,
                      hintStyle: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: headerColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),

                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _handleSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: headerColor, // Dynamic Button Color
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        AppLocalizations.of(context)!.saveTransaction,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
}
