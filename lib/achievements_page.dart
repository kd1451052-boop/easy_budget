import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'gamification_provider.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'settings_provider.dart';
import 'guest_registration_dialog.dart';
import 'auto_translator.dart';
import 'profile_page.dart';

class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key});

  // Builds the main Achievements screen and listens to GamificationProvider
  // so the list updates automatically whenever achievement progress or claim status changes.
  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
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
          final achievements = provider.achievements;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: achievements.length,
            itemBuilder: (context, index) {
              final ach = achievements[index];
              return _buildAchievementCard(context, provider, ach);
            },
          );
        },
      ),
    );
  }

  // Builds a single achievement card:
  // - Locked: shows progress bar.
  // - Unlocked & Unclaimed: shows "Claim Reward" button to grant the frame/badge to Profile.
  // - Unlocked & Claimed: shows "Claimed" status (rewards can be equipped from User Profile).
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
      case 'streak_7_days':
        title = loc.achTitleConsistency;
        description = loc.achDescConsistency;
        rewardDescription = loc.achRewardGoldenFlame;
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
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: readyToClaim
            ? const BorderSide(color: Color(0xFF10B981), width: 2)
            : (ach.isUnlocked
                  ? const BorderSide(color: Color(0xFF6366F1), width: 1.5)
                  : BorderSide.none),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon / Badge
            Container(
              width: 60,
              height: 60,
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
                size: 30,
                color: readyToClaim
                    ? const Color(0xFF10B981)
                    : (ach.isUnlocked
                          ? const Color(0xFF6366F1)
                          : Colors.grey.shade500),
              ),
            ),
            const SizedBox(width: 16),
            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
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
                          return ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () async {
                              if (settings.isGuestUser) {
                                showGuestRegistrationDialog(
                                  context,
                                  featureName: 'achievement rewards',
                                );
                                return;
                              }
                              // Capture navigator, messenger, and localized strings before
                              // claiming so the SnackBarAction never uses a deactivated context
                              // after the Claim button rebuilds into the Claimed state.
                              final navigator = Navigator.of(context);
                              final messenger = ScaffoldMessenger.of(context);
                              final claimedMsg = tr(
                                context,
                                'Reward claimed! $rewardDescription is now available in your Profile.',
                                '報酬を受け取りました！$rewardDescription がプロフィールで利用可能になりました。',
                                'ဆုလာဘ် ရယူပြီးပါပြီ! $rewardDescription ကို သင်၏ ပရိုဖိုင်တွင် အသုံးပြုနိုင်ပါပြီ။',
                              );
                              final profileLabel = tr(
                                context,
                                'Profile',
                                'プロフィール',
                                'ပရိုဖိုင်',
                              );

                              final claimed = await provider
                                  .claimAchievementReward(ach.id);
                              if (!claimed) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(claimedMsg),
                                  action: SnackBarAction(
                                    label: profileLabel,
                                    onPressed: () {
                                      if (!navigator.mounted) return;
                                      navigator.push(
                                        MaterialPageRoute(
                                          builder: (_) => const ProfilePage(),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.card_giftcard_rounded,
                              size: 16,
                            ),
                            label: Text(
                              tr(
                                context,
                                'Claim Reward',
                                '報酬を受け取る',
                                'ဆုလာဘ် ရယူမည်',
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        }

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF10B981,
                            ).withValues(alpha: 0.14),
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
}
