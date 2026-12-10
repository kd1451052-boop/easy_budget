import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AchievementCategory { tracking, streak }

class Achievement {
  final String id;
  final AchievementCategory category;
  final String title;
  final String description;
  final String rewardLabel;
  final String rewardFrameId;
  final String rewardBadgeId;
  final IconData iconData;
  final int targetProgress;
  final Color accentColor;
  int currentProgress;
  bool isUnlocked;
  bool isRewardClaimed;

  Achievement({
    required this.id,
    this.category = AchievementCategory.tracking,
    this.title = '',
    this.description = '',
    this.rewardLabel = '',
    this.rewardFrameId = '',
    this.rewardBadgeId = '',
    required this.iconData,
    required this.targetProgress,
    this.accentColor = const Color(0xFF6366F1),
    this.currentProgress = 0,
    this.isUnlocked = false,
    this.isRewardClaimed = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'currentProgress': currentProgress,
    'isUnlocked': isUnlocked,
    'isRewardClaimed': isRewardClaimed,
  };
}

class StreakMilestone {
  final String id;
  final int targetDays;
  final String title;
  final String subtitle;
  final String rewardLabel;
  final String rewardFrameId;
  final String rewardBadgeId;
  final int rewardStreakFreezes;
  final IconData icon;
  final Color accentColor;
  bool isRewardClaimed;

  StreakMilestone({
    required this.id,
    required this.targetDays,
    required this.title,
    required this.subtitle,
    required this.rewardLabel,
    this.rewardFrameId = '',
    this.rewardBadgeId = '',
    this.rewardStreakFreezes = 0,
    required this.icon,
    required this.accentColor,
    this.isRewardClaimed = false,
  });
}

class GamificationProvider with ChangeNotifier {
  static const Set<String> defaultUnlockedFrames = {'none', 'minimal', 'neon'};

  int _currentStreak = 0;
  int _longestStreak = 0;
  DateTime? _lastActiveDate;
  final Set<String> _activeDates = {};
  final Set<String> _unlockedFrames = {...defaultUnlockedFrames};
  final Set<String> _unlockedBadges = {};
  int _streakFreezes = 0;
  Future<void>? _loadFuture;

  // ==========================================================================
  // EASY ACHIEVEMENT REGISTRY (Tracking & Scanning Category):
  // Non-overlapping activity achievements. Streak goals live in _streakMilestones
  // and are displayed under the "Streak Goals" category on AchievementsPage.
  // ==========================================================================
  final List<Achievement> _achievements = [
    Achievement(
      id: 'first_expense',
      category: AchievementCategory.tracking,
      title: 'First Step',
      description: 'Log your first transaction',
      rewardLabel: 'Bronze Starter Frame',
      rewardFrameId: 'bronze',
      rewardBadgeId: 'badge_first_step',
      iconData: Icons.monetization_on,
      targetProgress: 1,
    ),
    Achievement(
      id: 'receipt_master_10',
      category: AchievementCategory.tracking,
      title: 'Receipt Master',
      description: 'Scan 10 receipts with AI Scanner',
      rewardLabel: 'Silver Scanner Frame',
      rewardFrameId: 'silver',
      rewardBadgeId: 'badge_receipt_master',
      iconData: Icons.receipt_long,
      targetProgress: 10,
    ),
  ];

  // ==========================================================================
  // STREAK GOALS & REWARDS REGISTRY (Streak Goals Category in AchievementsPage):
  // Every milestone grants a unique, non-overlapping reward.
  // ==========================================================================
  final List<StreakMilestone> _streakMilestones = [
    StreakMilestone(
      id: 'streak_goal_3',
      targetDays: 3,
      title: '3-Day Spark',
      subtitle: 'Build the daily budgeting habit',
      rewardLabel: 'Spark Badge + 1x Streak Freeze',
      rewardBadgeId: 'badge_spark_3',
      rewardStreakFreezes: 1,
      icon: Icons.bolt_rounded,
      accentColor: const Color(0xFFF59E0B),
    ),
    StreakMilestone(
      id: 'streak_goal_7',
      targetDays: 7,
      title: '1-Week Warrior',
      subtitle: 'Maintain a 7-day streak',
      rewardLabel: 'Golden Flame Frame',
      rewardFrameId: 'gold',
      rewardBadgeId: 'badge_warrior_7',
      icon: Icons.local_fire_department_rounded,
      accentColor: const Color(0xFFFF6B00),
    ),
    StreakMilestone(
      id: 'streak_goal_14',
      targetDays: 14,
      title: '2-Week Consistency',
      subtitle: 'Two weeks of unstoppable momentum',
      rewardLabel: 'Consistency Badge + 2x Streak Freeze',
      rewardBadgeId: 'badge_freeze_14',
      rewardStreakFreezes: 2,
      icon: Icons.ac_unit_rounded,
      accentColor: const Color(0xFF3B82F6),
    ),
    StreakMilestone(
      id: 'streak_goal_30',
      targetDays: 30,
      title: '30-Day Master',
      subtitle: 'A full month of financial mindfulness',
      rewardLabel: 'Emerald Crown Frame',
      rewardFrameId: 'emerald',
      rewardBadgeId: 'badge_emerald_30',
      icon: Icons.workspace_premium_rounded,
      accentColor: const Color(0xFF10B981),
    ),
    StreakMilestone(
      id: 'streak_goal_60',
      targetDays: 60,
      title: '60-Day Champion',
      subtitle: 'Two months of streak mastery',
      rewardLabel: 'Diamond Aura Frame',
      rewardFrameId: 'diamond',
      rewardBadgeId: 'badge_diamond_60',
      icon: Icons.diamond_rounded,
      accentColor: const Color(0xFF8B5CF6),
    ),
    StreakMilestone(
      id: 'streak_goal_100',
      targetDays: 100,
      title: '100-Day Legend',
      subtitle: 'Join the 100-Day Streak Society',
      rewardLabel: 'Legendary Frame + 2x Streak Freeze',
      rewardFrameId: 'legendary',
      rewardBadgeId: 'badge_legend_100',
      rewardStreakFreezes: 2,
      icon: Icons.emoji_events_rounded,
      accentColor: const Color(0xFFEC4899),
    ),
  ];

  int get currentStreak => _currentStreak;
  int get longestStreak => _longestStreak;
  DateTime? get lastActiveDate => _lastActiveDate;
  Set<String> get activeDates => Set.unmodifiable(_activeDates);
  Set<String> get unlockedFrames => Set.unmodifiable(_unlockedFrames);
  Set<String> get unlockedBadges => Set.unmodifiable(_unlockedBadges);
  int get streakFreezes => _streakFreezes;
  List<Achievement> get achievements => _achievements;
  List<StreakMilestone> get streakMilestones => _streakMilestones;

  bool isFrameUnlocked(String frameId) => _unlockedFrames.contains(frameId);

  int get unclaimedAchievementRewardsCount =>
      _achievements.where((a) => a.isUnlocked && !a.isRewardClaimed).length;

  int get unclaimedMilestoneRewardsCount => _streakMilestones
      .where((m) => _currentStreak >= m.targetDays && !m.isRewardClaimed)
      .length;

  int get totalUnclaimedRewardsCount =>
      unclaimedAchievementRewardsCount + unclaimedMilestoneRewardsCount;

  // Function to call when we want to trigger confetti
  Function()? onAchievementUnlocked;

  GamificationProvider() {
    _loadFuture = _loadData();
  }

  static String _formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  bool isDayActive(DateTime date) {
    final key = _formatDateKey(date);
    if (_activeDates.contains(key)) return true;

    // Fallback: if _lastActiveDate and _currentStreak cover this date, treat as active
    if (_lastActiveDate != null && _currentStreak > 0) {
      final targetDay = DateTime(date.year, date.month, date.day);
      final lastDay = DateTime(
        _lastActiveDate!.year,
        _lastActiveDate!.month,
        _lastActiveDate!.day,
      );
      final diff = lastDay.difference(targetDay).inDays;
      if (diff >= 0 && diff < _currentStreak) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();

    // Load streak data
    _currentStreak = prefs.getInt('currentStreak') ?? 0;
    _longestStreak = prefs.getInt('longestStreak') ?? _currentStreak;
    final lastActiveString = prefs.getString('lastActiveDate');
    if (lastActiveString != null) {
      _lastActiveDate = DateTime.tryParse(lastActiveString);
    }

    final savedDates = prefs.getStringList('activeDates') ?? const <String>[];
    _activeDates
      ..clear()
      ..addAll(savedDates);

    // Load achievements data
    for (var achievement in _achievements) {
      achievement.currentProgress =
          prefs.getInt('ach_prog_${achievement.id}') ?? 0;
      achievement.isUnlocked =
          prefs.getBool('ach_unlocked_${achievement.id}') ?? false;
      achievement.isRewardClaimed =
          prefs.getBool('ach_claimed_${achievement.id}') ?? false;
    }

    // Load claimed status for each streak milestone reward
    for (var milestone in _streakMilestones) {
      milestone.isRewardClaimed =
          prefs.getBool('streak_reward_claimed_${milestone.id}') ?? false;
    }

    // Migrate legacy duplicate 'streak_7_days' claim into 'streak_goal_7' if present
    if (prefs.getBool('ach_claimed_streak_7_days') == true) {
      final weekGoalIdx = _streakMilestones.indexWhere(
        (m) => m.id == 'streak_goal_7',
      );
      if (weekGoalIdx != -1) {
        _streakMilestones[weekGoalIdx].isRewardClaimed = true;
      }
    }

    // Load reward inventory (unlocked frames, badges, streak freezes)
    final savedFrames = prefs.getStringList('unlockedProfileFrames') ?? const [];
    _unlockedFrames
      ..clear()
      ..addAll(defaultUnlockedFrames)
      ..addAll(savedFrames);

    final savedBadges = prefs.getStringList('unlockedRewardBadges') ?? const [];
    _unlockedBadges
      ..clear()
      ..addAll(savedBadges);

    _streakFreezes = prefs.getInt('streakFreezes') ?? 0;

    // Preserve any already-equipped frame or already-claimed rewards for existing users
    final equippedFrame = prefs.getString('profileFrame');
    if (equippedFrame != null && equippedFrame.isNotEmpty) {
      _unlockedFrames.add(equippedFrame);
    }
    for (final ach in _achievements) {
      if (ach.isRewardClaimed) {
        if (ach.rewardFrameId.isNotEmpty) {
          _unlockedFrames.add(ach.rewardFrameId);
        }
        if (ach.rewardBadgeId.isNotEmpty) {
          _unlockedBadges.add(ach.rewardBadgeId);
        }
      }
    }
    for (final milestone in _streakMilestones) {
      if (milestone.isRewardClaimed) {
        if (milestone.rewardFrameId.isNotEmpty) {
          _unlockedFrames.add(milestone.rewardFrameId);
        }
        if (milestone.rewardBadgeId.isNotEmpty) {
          _unlockedBadges.add(milestone.rewardBadgeId);
        }
      }
    }

    notifyListeners();
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt('currentStreak', _currentStreak);
    await prefs.setInt('longestStreak', _longestStreak);
    if (_lastActiveDate != null) {
      await prefs.setString(
        'lastActiveDate',
        _lastActiveDate!.toIso8601String(),
      );
    }
    await prefs.setStringList('activeDates', _activeDates.toList());

    for (var achievement in _achievements) {
      await prefs.setInt(
        'ach_prog_${achievement.id}',
        achievement.currentProgress,
      );
      await prefs.setBool(
        'ach_unlocked_${achievement.id}',
        achievement.isUnlocked,
      );
      await prefs.setBool(
        'ach_claimed_${achievement.id}',
        achievement.isRewardClaimed,
      );
    }

    for (var milestone in _streakMilestones) {
      await prefs.setBool(
        'streak_reward_claimed_${milestone.id}',
        milestone.isRewardClaimed,
      );
    }

    await prefs.setStringList(
      'unlockedProfileFrames',
      _unlockedFrames.toList(),
    );
    await prefs.setStringList(
      'unlockedRewardBadges',
      _unlockedBadges.toList(),
    );
    await prefs.setInt('streakFreezes', _streakFreezes);
  }

  Future<void> checkAppOpened() async {
    // Wait for initial SharedPreferences load to finish so we don't race with _loadData()
    if (_loadFuture != null) {
      await _loadFuture;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = _formatDateKey(today);
    bool changed = false;

    if (!_activeDates.contains(todayKey)) {
      _activeDates.add(todayKey);
      changed = true;
    }

    if (_lastActiveDate == null) {
      _currentStreak = 1;
      if (_currentStreak > _longestStreak) {
        _longestStreak = _currentStreak;
      }
      _lastActiveDate = today;
      _checkStreakAchievements();
      await _saveData();
      notifyListeners();
      return;
    }

    final lastActiveDay = DateTime(
      _lastActiveDate!.year,
      _lastActiveDate!.month,
      _lastActiveDate!.day,
    );
    final difference = today.difference(lastActiveDay).inDays;

    if (difference == 1) {
      // Consecutive day
      _currentStreak++;
      if (_currentStreak > _longestStreak) {
        _longestStreak = _currentStreak;
      }
      _lastActiveDate = today;
      _checkStreakAchievements();
      await _saveData();
      notifyListeners();
    } else if (difference == 2 && _streakFreezes > 0) {
      // Missed exactly 1 day, but user has a Streak Freeze -> protect and continue streak
      _streakFreezes--;
      final missedDay = today.subtract(const Duration(days: 1));
      _activeDates.add(_formatDateKey(missedDay));
      _currentStreak++;
      if (_currentStreak > _longestStreak) {
        _longestStreak = _currentStreak;
      }
      _lastActiveDate = today;
      _checkStreakAchievements();
      await _saveData();
      notifyListeners();
    } else if (difference > 1 || difference < 0) {
      // Streak broken (or clock adjusted backwards)
      _currentStreak = 1;
      if (_currentStreak > _longestStreak) {
        _longestStreak = _currentStreak;
      }
      _lastActiveDate = today;
      _checkStreakAchievements();
      await _saveData();
      notifyListeners();
    } else if (difference == 0) {
      // Already opened today — recover if streak was previously 0 due to load race
      if (_currentStreak < 1) {
        _currentStreak = 1;
        changed = true;
      }
      if (_currentStreak > _longestStreak) {
        _longestStreak = _currentStreak;
        changed = true;
      }
      if (changed) {
        _checkStreakAchievements();
        await _saveData();
        notifyListeners();
      }
    }
  }

  /// Claims an unlocked achievement's reward and grants its frame & badge to the
  /// user's profile inventory so the new frame becomes selectable on ProfilePage.
  Future<bool> claimAchievementReward(String achievementId) async {
    final index = _achievements.indexWhere((a) => a.id == achievementId);
    if (index == -1) return false;
    final ach = _achievements[index];
    if (!ach.isUnlocked || ach.isRewardClaimed) return false;

    ach.isRewardClaimed = true;
    if (ach.rewardFrameId.isNotEmpty) {
      _unlockedFrames.add(ach.rewardFrameId);
    }
    if (ach.rewardBadgeId.isNotEmpty) {
      _unlockedBadges.add(ach.rewardBadgeId);
    }

    await _saveData();
    notifyListeners();
    onAchievementUnlocked?.call();
    return true;
  }

  /// Claims a reached streak milestone reward and grants actual reward items
  /// (profile frames, badges, and Streak Freezes) to the user's inventory / profile.
  Future<bool> claimMilestoneReward(String milestoneId) async {
    final index = _streakMilestones.indexWhere((m) => m.id == milestoneId);
    if (index == -1) return false;
    final milestone = _streakMilestones[index];
    if (_currentStreak < milestone.targetDays || milestone.isRewardClaimed) {
      return false;
    }

    milestone.isRewardClaimed = true;
    if (milestone.rewardFrameId.isNotEmpty) {
      _unlockedFrames.add(milestone.rewardFrameId);
    }
    if (milestone.rewardBadgeId.isNotEmpty) {
      _unlockedBadges.add(milestone.rewardBadgeId);
    }
    if (milestone.rewardStreakFreezes > 0) {
      _streakFreezes += milestone.rewardStreakFreezes;
    }

    await _saveData();
    notifyListeners();
    onAchievementUnlocked?.call();
    return true;
  }

  void _unlockAchievement(Achievement achievement) {
    if (!achievement.isUnlocked) {
      achievement.isUnlocked = true;
      achievement.currentProgress = achievement.targetProgress;
      _saveData();
      notifyListeners();
      if (onAchievementUnlocked != null) {
        onAchievementUnlocked!();
      }
    }
  }

  /// Universal 1-line helper to increment progress on any achievement by its [id].
  void incrementAchievement(String id, {int by = 1}) {
    final idx = _achievements.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    final ach = _achievements[idx];
    if (ach.isUnlocked) return;
    ach.currentProgress += by;
    if (ach.currentProgress >= ach.targetProgress) {
      _unlockAchievement(ach);
    } else {
      _saveData();
      notifyListeners();
    }
  }

  /// Universal 1-line helper to set absolute progress on any achievement by its [id].
  void setAchievementProgress(String id, int progress) {
    final idx = _achievements.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    final ach = _achievements[idx];
    if (ach.isUnlocked) return;
    ach.currentProgress = progress;
    if (ach.currentProgress >= ach.targetProgress) {
      _unlockAchievement(ach);
    } else {
      _saveData();
      notifyListeners();
    }
  }

  void _checkStreakAchievements() {
    // Automatically updates any achievement whose id starts with 'streak_'
    for (final ach in _achievements) {
      if (ach.id.startsWith('streak_')) {
        setAchievementProgress(ach.id, _currentStreak);
      }
    }
  }

  void addTransactionEvent() {
    checkAppOpened();
    incrementAchievement('first_expense');
  }

  void addReceiptScannedEvent() {
    checkAppOpened();
    incrementAchievement('receipt_master_10');
  }
}
