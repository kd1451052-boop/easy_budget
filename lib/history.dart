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

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http; // ignore: depend_on_referenced_packages

enum TransactionType { income, expense }

extension TransactionTypeExtension on TransactionType {
  String toShortString() => toString().split('.').last;
  static TransactionType fromString(String str) =>
      TransactionType.values.firstWhere(
        (e) => e.toShortString() == str,
        orElse: () => TransactionType.expense,
      );
}

class AppTransaction {
  final String id;
  final TransactionType type;
  final String category;
  final String description;
  final double amount;
  final DateTime dateTime;
  final int iconCodePoint;
  final int iconColorValue;

  AppTransaction({
    required this.id,
    required this.type,
    required this.category,
    required this.description,
    required this.amount,
    required this.dateTime,
    required this.iconCodePoint,
    required this.iconColorValue,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.toShortString(),
      'category': category,
      'description': description,
      'amount': amount,
      'dateTime': dateTime.toIso8601String(),
      'iconCodePoint': iconCodePoint,
      'iconColorValue': iconColorValue,
    };
  }

  factory AppTransaction.fromMap(Map<String, dynamic> map, String id) {
    final rawAmount = map['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : (double.tryParse(rawAmount?.toString() ?? '0') ?? 0.0);
    return AppTransaction(
      id: id,
      type: TransactionTypeExtension.fromString(
        map['type']?.toString() ?? 'expense',
      ),
      category: map['category']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      amount: parsedAmount.isFinite ? parsedAmount : 0.0,
      dateTime: map['dateTime'] != null
          ? (DateTime.tryParse(map['dateTime'].toString()) ?? DateTime.now())
          : DateTime.now(),
      iconCodePoint: map['iconCodePoint'] is int
          ? map['iconCodePoint'] as int
          : Icons.more_horiz.codePoint,
      iconColorValue: map['iconColorValue'] is int
          ? map['iconColorValue'] as int
          : Colors.grey.toARGB32(),
    );
  }

  static const List<IconData> _knownIcons = [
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

  IconData get icon {
    return _knownIcons.firstWhere(
      (i) => i.codePoint == iconCodePoint,
      orElse: () => Icons.more_horiz,
    );
  }

  Color get iconColor => Color(iconColorValue);
}

enum BudgetPeriod { weekly, monthly, yearly }

extension BudgetPeriodExtension on BudgetPeriod {
  String toShortString() => toString().split('.').last;
  static BudgetPeriod fromString(String str) => BudgetPeriod.values.firstWhere(
    (e) => e.toShortString() == str,
    orElse: () => BudgetPeriod.monthly,
  );
}

class Budget {
  final String id;
  final String name;
  final String note;
  final double amount;
  final bool isFixed; // true if fixed date, false if period
  final DateTime? targetDate;
  final BudgetPeriod? period;
  final String category;
  final DateTime createdAt;

  Budget({
    required this.id,
    required this.name,
    required this.note,
    required this.amount,
    required this.isFixed,
    this.targetDate,
    this.period,
    required this.category,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'note': note,
      'amount': amount,
      'isFixed': isFixed,
      'targetDate': targetDate?.toIso8601String(),
      'period': period?.toShortString(),
      'category': category,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Budget.fromMap(Map<String, dynamic> map, String id) {
    final rawAmount = map['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : (double.tryParse(rawAmount?.toString() ?? '0') ?? 0.0);
    return Budget(
      id: id,
      name: map['name']?.toString() ?? '',
      note: map['note']?.toString() ?? '',
      amount: parsedAmount.isFinite ? parsedAmount : 0.0,
      isFixed: map['isFixed'] == true,
      targetDate: map['targetDate'] != null
          ? DateTime.tryParse(map['targetDate'].toString())
          : null,
      period: map['period'] != null
          ? BudgetPeriodExtension.fromString(map['period'].toString())
          : null,
      category: map['category']?.toString() ?? '',
      createdAt: map['createdAt'] != null
          ? (DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class SavingsGoal {
  final String id;
  final String name;
  final String note;
  final double amount; // The target savings amount
  final bool isFixed;
  final DateTime? targetDate;
  final BudgetPeriod? period;
  final String category;
  final DateTime createdAt;

  // Optional AI product saving fields
  final String? productSite; // e.g., 'Amazon', 'Yahoo! Shopping', 'Rakuten Ichiba', 'Mercari'
  final String? productImageUrl; // Product thumbnail URL
  final String? productSiteUrl; // Store product/search URL
  final String? planMode; // 'usual' or 'cut_expenses'
  final double? plannedDailySaving; // Estimated daily saving rate calculated by AI
  final double? initialSavedBalance; // Main balance snapshot when goal was created
  final String? aiPlanSummary; // AI explanation / tips for achieving the goal
  final bool isCompleted; // True once the saving goal is met and moved to B&S History
  final DateTime? completedAt; // Timestamp when the saving goal was met

  SavingsGoal({
    required this.id,
    required this.name,
    required this.note,
    required this.amount,
    required this.isFixed,
    this.targetDate,
    this.period,
    required this.category,
    required this.createdAt,
    this.productSite,
    this.productImageUrl,
    this.productSiteUrl,
    this.planMode,
    this.plannedDailySaving,
    this.initialSavedBalance,
    this.aiPlanSummary,
    this.isCompleted = false,
    this.completedAt,
  });

  bool get isAiProductGoal =>
      (productSite != null && productSite!.isNotEmpty) ||
      (planMode != null && planMode!.isNotEmpty);

  // Creates an updated copy of this SavingsGoal (e.g. when marking it completed and moving to history).
  SavingsGoal copyWith({
    bool? isCompleted,
    DateTime? completedAt,
    DateTime? targetDate,
  }) {
    return SavingsGoal(
      id: id,
      name: name,
      note: note,
      amount: amount,
      isFixed: isFixed,
      targetDate: targetDate ?? this.targetDate,
      period: period,
      category: category,
      createdAt: createdAt,
      productSite: productSite,
      productImageUrl: productImageUrl,
      productSiteUrl: productSiteUrl,
      planMode: planMode,
      plannedDailySaving: plannedDailySaving,
      initialSavedBalance: initialSavedBalance,
      aiPlanSummary: aiPlanSummary,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'note': note,
      'amount': amount,
      'isFixed': isFixed,
      'targetDate': targetDate?.toIso8601String(),
      'period': period?.toShortString(),
      'category': category,
      'createdAt': createdAt.toIso8601String(),
      'productSite': productSite,
      'productImageUrl': productImageUrl,
      'productSiteUrl': productSiteUrl,
      'planMode': planMode,
      'plannedDailySaving': plannedDailySaving,
      'initialSavedBalance': initialSavedBalance,
      'aiPlanSummary': aiPlanSummary,
      'isCompleted': isCompleted,
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  factory SavingsGoal.fromMap(Map<String, dynamic> map, String id) {
    final rawAmount = map['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : (double.tryParse(rawAmount?.toString() ?? '0') ?? 0.0);
    return SavingsGoal(
      id: id,
      name: map['name']?.toString() ?? '',
      note: map['note']?.toString() ?? '',
      amount: parsedAmount.isFinite ? parsedAmount : 0.0,
      isFixed: map['isFixed'] == true,
      targetDate: map['targetDate'] != null
          ? DateTime.tryParse(map['targetDate'].toString())
          : null,
      period: map['period'] != null
          ? BudgetPeriodExtension.fromString(map['period'].toString())
          : null,
      category: map['category']?.toString() ?? '',
      createdAt: map['createdAt'] != null
          ? (DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
      productSite: map['productSite']?.toString(),
      productImageUrl: map['productImageUrl']?.toString(),
      productSiteUrl: map['productSiteUrl']?.toString(),
      planMode: map['planMode']?.toString(),
      plannedDailySaving: map['plannedDailySaving'] != null
          ? double.tryParse(map['plannedDailySaving'].toString())
          : null,
      initialSavedBalance: map['initialSavedBalance'] != null
          ? double.tryParse(map['initialSavedBalance'].toString())
          : null,
      aiPlanSummary: map['aiPlanSummary']?.toString(),
      isCompleted: map['isCompleted'] == true,
      completedAt: map['completedAt'] != null
          ? DateTime.tryParse(map['completedAt'].toString())
          : null,
    );
  }
}

/// Safely loads and caches external product thumbnails using `package:http` and `Image.memory`
/// instead of `Image.network`, preventing `_network_image_io.dart` from throwing
/// `NetworkImageLoadException` (`DRT_ReThrow`) and pausing the IDE debugger on HTTP 403/404 responses.
class SafeProductImage extends StatefulWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final BoxFit fit;
  final Widget fallback;

  const SafeProductImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.cacheWidth = 160,
    this.fit = BoxFit.cover,
    required this.fallback,
  });

  @override
  State<SafeProductImage> createState() => _SafeProductImageState();
}

class _SafeProductImageState extends State<SafeProductImage> {
  static final Map<String, Uint8List?> _byteCache = {};
  static final Map<String, Future<Uint8List?>> _inFlight = {};

  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _loadBytes();
  }

  @override
  void didUpdateWidget(covariant SafeProductImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _bytes = null;
      _loadBytes();
    }
  }

  // Fetches image bytes via HTTP GET with a browser-compatible User-Agent header,
  // returning null without throwing on non-200 status codes.
  static Future<Uint8List?> _fetchUrlBytes(String url) async {
    if (url.startsWith('data:image')) {
      try {
        final commaIdx = url.indexOf(',');
        if (commaIdx >= 0) {
          return base64Decode(url.substring(commaIdx + 1));
        }
      } catch (_) {}
      return null;
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        url.contains('loremflickr.com') ||
        url.contains('unsplash.com') ||
        url.length > 800) {
      return null;
    }
    try {
      final resp = await http
          .get(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) EasyBudget/1.0 Mobile',
              'Accept': 'image/*,*/*;q=0.8',
            },
          )
          .then<http.Response?>((r) => r)
          .timeout(const Duration(seconds: 4), onTimeout: () => null);
      if (resp != null && resp.statusCode == 200 && resp.bodyBytes.length > 64) {
        return resp.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  void _loadBytes() {
    final url = widget.imageUrl?.trim();
    if (url == null || url.isEmpty) return;

    if (_byteCache.containsKey(url)) {
      _bytes = _byteCache[url];
      return;
    }

    final future = _inFlight.putIfAbsent(url, () => _fetchUrlBytes(url));
    future.then((result) {
      _byteCache[url] = result;
      _inFlight.remove(url);
      if (mounted && widget.imageUrl?.trim() == url && result != null) {
        setState(() {
          _bytes = result;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _bytes;
    if (data == null || data.isEmpty) {
      return widget.fallback;
    }
    return Image.memory(
      data,
      width: widget.width,
      height: widget.height,
      cacheWidth: widget.cacheWidth,
      fit: widget.fit,
      errorBuilder: (_, _, _) => widget.fallback,
    );
  }
}
