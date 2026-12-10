import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'gamification_provider.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'settings_provider.dart';
import 'guest_registration_dialog.dart';
import 'auto_translator.dart';

enum AchievementTab { all, tracking, streak }

class AchievementsPage extends StatefulWidget {
  final AchievementTab? initialTab;

  const AchievementsPage({super.key, this.initialTab});

  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  late AchievementTab _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab ?? AchievementTab.all;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<GamificationProvider>(
        context,
        listen: false,
      ).checkAppOpened();
    });
  }

  // Builds the categorized Achievements & Badges screen with filter tabs
  // separating Tracking & Scanning achievements from Streak Goals & Rewards.
  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppLocalizations.of(context)!.achievementsAndBadges,
          style: TextStyle(color: onSurface, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: onSurface),
      ),
      body: Consumer<GamificationProvider>(
        builder: (context, provider, child) {
          final trackingAchievements = provider.achievements
              .where((a) => a.category == AchievementCategory.tracking)
              .toList();
          final streakMilestones = provider.streakMilestones;
          final currentStreak = provider.currentStreak;

          final showTracking =
              _selectedTab == AchievementTab.all ||
              _selectedTab == AchievementTab.tracking;
          final showStreak =
              _selectedTab == AchievementTab.all ||
              _selectedTab == AchievementTab.streak;

          return Column(
            children: [
              // Category filter pills
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    _buildCategoryFilterChip(
                      tab: AchievementTab.all,
                      icon: Icons.grid_view_rounded,
                      label: tr(context, 'All', 'すべて', 'အားလုံး'),
                      badgeCount: provider.totalUnclaimedRewardsCount,
                      color: const Color(0xFF5442F5),
                    ),
                    const SizedBox(width: 8),
                    _buildCategoryFilterChip(
                      tab: AchievementTab.tracking,
                      icon: Icons.receipt_long_rounded,
                      label: tr(
                        context,
                        'Tracking & Scanning',
                        '記録・スキャン',
                        'မှတ်တမ်းနှင့် စကန်',
                      ),
                      badgeCount: provider.unclaimedAchievementRewardsCount,
                      color: const Color(0xFF6366F1),
                    ),
                    const SizedBox(width: 8),
                    _buildCategoryFilterChip(
                      tab: AchievementTab.streak,
                      icon: Icons.local_fire_department_rounded,
                      label: tr(
                        context,
                        'Streak Goals',
                        '連続記録',
                        'ဆက်တိုက်မှတ်တမ်း',
                      ),
                      badgeCount: provider.unclaimedMilestoneRewardsCount,
                      color: const Color(0xFFFF6B00),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    if (showTracking) ...[
                      _buildSectionHeader(
                        context: context,
                        icon: Icons.receipt_long_rounded,
                        color: const Color(0xFF6366F1),
                        title: tr(
                          context,
                          'Tracking & Scanning',
                          '記録・スキャン実績',
                          'မှတ်တမ်းနှင့် စကန် အောင်မြင်မှုများ',
                        ),
                        subtitle: tr(
                          context,
                          '${trackingAchievements.where((a) => a.isUnlocked).length} / ${trackingAchievements.length} completed',
                          '${trackingAchievements.where((a) => a.isUnlocked).length} / ${trackingAchievements.length} 達成',
                          '${trackingAchievements.where((a) => a.isUnlocked).length} / ${trackingAchievements.length} ပြီးမြောက်',
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...trackingAchievements.map(
                        (ach) => _buildAchievementCard(context, provider, ach),
                      ),
                      if (showStreak) const SizedBox(height: 12),
                    ],

                    if (showStreak) ...[
                      _buildSectionHeader(
                        context: context,
                        icon: Icons.local_fire_department_rounded,
                        color: const Color(0xFFFF6B00),
                        title: tr(
                          context,
                          'Streak Goals & Rewards',
                          '連続記録の目標と報酬',
                          'ဆက်တိုက်မှတ်တမ်း ရည်မှန်းချက်နှင့် ဆုလာဘ်များ',
                        ),
                        subtitle: tr(
                          context,
                          'Current streak: $currentStreak d',
                          '現在の連続記録: $currentStreak日',
                          'လက်ရှိ ဆက်တိုက်မှတ်တမ်း: $currentStreak ရက်',
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...streakMilestones.map(
                        (milestone) => _buildStreakMilestoneCard(
                          context: context,
                          milestone: milestone,
                          currentStreak: currentStreak,
                          provider: provider,
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCategoryFilterChip({
    required AchievementTab tab,
    required IconData icon,
    required String label,
    required int badgeCount,
    required Color color,
  }) {
    final isSelected = _selectedTab == tab;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = tab),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? color : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : Colors.grey.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : color,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : onSurface,
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: onSurface,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Builds a Tracking & Scanning achievement card:
  // - Locked: shows progress bar and reward preview.
  // - Unlocked & Unclaimed: shows "Claim Reward" button to grant the reward to Profile.
  // - Unlocked & Claimed: shows "Claimed" badge.
  Widget _buildAchievementCard(
    BuildContext context,
    GamificationProvider provider,
    Achievement ach,
  ) {
    final loc = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    String title = ach.title.isNotEmpty ? ach.title : ach.id;
    String description = ach.description;
    String rewardDescription = ach.rewardLabel;

    switch (ach.id) {
      case 'first_expense':
        title = loc.achTitleFirstStep;
        description = loc.achDescFirstStep;
        rewardDescription = loc.achRewardBronzeStarter;
        break;
      case 'receipt_master_10':
        title = loc.achTitleReceiptMaster;
        description = loc.achDescReceiptMaster;
        rewardDescription = loc.achRewardSilverScanner;
        break;
    }

    final double progressPercent = ach.targetProgress > 0
        ? (ach.currentProgress / ach.targetProgress).clamp(0.0, 1.0)
        : 0.0;
    final bool readyToClaim = ach.isUnlocked && !ach.isRewardClaimed;

    return Card(
      elevation: ach.isUnlocked ? 3 : 0,
      color: ach.isUnlocked
          ? Theme.of(context).cardColor
          : (isDark ? Colors.grey.shade900 : Colors.grey.shade200),
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: readyToClaim
            ? const BorderSide(color: Color(0xFF10B981), width: 2)
            : (ach.isUnlocked
                  ? const BorderSide(color: Color(0xFF6366F1), width: 1.5)
                  : BorderSide.none),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: readyToClaim
                    ? const Color(0xFF10B981).withValues(alpha: 0.15)
                    : (ach.isUnlocked
                          ? const Color(0xFF6366F1).withValues(alpha: 0.14)
                          : (isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade300)),
              ),
              child: Icon(
                ach.isUnlocked ? ach.iconData : Icons.lock,
                size: 28,
                color: readyToClaim
                    ? const Color(0xFF10B981)
                    : (ach.isUnlocked
                          ? const Color(0xFF6366F1)
                          : Colors.grey.shade500),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: ach.isUnlocked ? onSurface : Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13,
                      color: ach.isUnlocked
                          ? onSurface.withValues(alpha: 0.7)
                          : Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!ach.isUnlocked) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${ach.currentProgress} / ${ach.targetProgress}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        Text(
                          '${(progressPercent * 100).toInt()}%',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: progressPercent,
                      backgroundColor: isDark
                          ? Colors.grey.shade800
                          : Colors.grey.shade300,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF6366F1),
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    if (rewardDescription.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.card_giftcard_rounded,
                            size: 14,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${loc.reward}: $rewardDescription',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${loc.reward}: $rewardDescription',
                        style: const TextStyle(
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Consumer<SettingsProvider>(
                      builder: (context, settings, _) {
                        if (!ach.isRewardClaimed) {
                          return _buildClaimRewardButton(
                            context: context,
                            isGuestUser: settings.isGuestUser,
                            featureName: 'achievement rewards',
                            rewardDescription: rewardDescription,
                            onClaim: () =>
                                provider.claimAchievementReward(ach.id),
                          );
                        }
                        return _buildClaimedBadge(context);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Builds a Streak Goal & Reward card under the Streak Goals category.
  Widget _buildStreakMilestoneCard({
    required BuildContext context,
    required StreakMilestone milestone,
    required int currentStreak,
    required GamificationProvider provider,
    required bool isDark,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isReached = currentStreak >= milestone.targetDays;
    final readyToClaim = isReached && !milestone.isRewardClaimed;
    final progress = (currentStreak / milestone.targetDays).clamp(0.0, 1.0);

    return Card(
      elevation: isReached ? 3 : 0,
      color: isReached
          ? Theme.of(context).cardColor
          : (isDark ? Colors.grey.shade900 : Colors.grey.shade200),
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: readyToClaim
            ? const BorderSide(color: Color(0xFF10B981), width: 2)
            : (isReached
                  ? BorderSide(
                      color: milestone.accentColor.withValues(alpha: 0.65),
                      width: 1.5,
                    )
                  : BorderSide.none),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isReached
                        ? milestone.accentColor.withValues(alpha: 0.16)
                        : (isDark
                              ? Colors.grey.shade800
                              : Colors.grey.shade300),
                  ),
                  child: Icon(
                    milestone.icon,
                    color: isReached
                        ? milestone.accentColor
                        : Colors.grey.shade500,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: AutoLocalizedText(
                              milestone.title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isReached
                                    ? onSurface
                                    : Colors.grey.shade500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isReached
                                  ? const Color(
                                      0xFF10B981,
                                    ).withValues(alpha: 0.15)
                                  : (isDark
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              isReached
                                  ? AppLocalizations.of(context)!.goalReached
                                  : tr(
                                      context,
                                      '${currentStreak.clamp(0, milestone.targetDays)} / ${milestone.targetDays} d',
                                      '${currentStreak.clamp(0, milestone.targetDays)} / ${milestone.targetDays}日',
                                      '${currentStreak.clamp(0, milestone.targetDays)} / ${milestone.targetDays} ရက်',
                                    ),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isReached
                                    ? const Color(0xFF10B981)
                                    : onSurface.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      AutoLocalizedText(
                        milestone.subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: isReached
                              ? onSurface.withValues(alpha: 0.7)
                              : Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: isDark
                    ? Colors.grey.shade800
                    : Colors.grey.shade300,
                valueColor: AlwaysStoppedAnimation<Color>(
                  milestone.accentColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.card_giftcard_rounded,
                        size: 16,
                        color: milestone.accentColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AutoLocalizedText(
                          '${AppLocalizations.of(context)!.reward}: ${milestone.rewardLabel}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: onSurface.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isReached) ...[
                  const SizedBox(width: 8),
                  Consumer<SettingsProvider>(
                    builder: (context, settings, _) {
                      if (!milestone.isRewardClaimed) {
                        return _buildClaimRewardButton(
                          context: context,
                          isGuestUser: settings.isGuestUser,
                          featureName: 'streak rewards',
                          rewardDescription: milestone.rewardLabel,
                          onClaim: () =>
                              provider.claimMilestoneReward(milestone.id),
                        );
                      }
                      return _buildClaimedBadge(context);
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClaimRewardButton({
    required BuildContext context,
    required bool isGuestUser,
    required String featureName,
    required String rewardDescription,
    required Future<bool> Function() onClaim,
  }) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF10B981),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: () async {
        if (isGuestUser) {
          showGuestRegistrationDialog(context, featureName: featureName);
          return;
        }
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);
        final claimedMsg = tr(
          context,
          'Reward claimed! $rewardDescription is now available in your Profile.',
          '報酬を受け取りました！$rewardDescription がプロフィールで利用可能になりました。',
          'ဆုလာဘ် ရယူပြီးပါပြီ! $rewardDescription ကို သင်၏ ပရိုဖိုင်တွင် အသုံးပြုနိုင်ပါပြီ။',
        );
        final profileLabel = tr(context, 'Profile', 'プロフィール', 'ပရိုဖိုင်');

        final claimed = await onClaim();
        if (!claimed) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(claimedMsg),
            action: SnackBarAction(
              label: profileLabel,
              onPressed: () {
                if (!navigator.mounted) return;
                navigator.pushNamed('/profile');
              },
            ),
          ),
        );
      },
      icon: const Icon(Icons.card_giftcard_rounded, size: 15),
      label: Text(
        tr(context, 'Claim Reward', '報酬を受け取る', 'ဆုလာဘ် ရယူမည်'),
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildClaimedBadge(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 15,
            color: Color(0xFF10B981),
          ),
          const SizedBox(width: 5),
          Text(
            tr(context, 'Claimed', '受取済み', 'ရယူပြီး'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF10B981),
            ),
          ),
        ],
      ),
    );
  }
}
