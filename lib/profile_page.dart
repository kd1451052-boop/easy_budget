import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'settings_provider.dart';
import 'gamification_provider.dart';
import 'achievements_page.dart';
import 'profile_avatar.dart';
import 'guest_registration_dialog.dart';
import 'package:easy_budget/l10n/app_localizations.dart';
import 'auto_translator.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // Controller for user display name, temporary selected frame ID, and newly cropped image path.
  final TextEditingController _nameController = TextEditingController();
  late String _initialName;
  late String _initialFrame;
  late String _tempFrame;
  String? _newImagePath;
  bool _allowPop = false;
  final ImagePicker _picker = ImagePicker();

  static const List<String> _allFrameIds = [
    'none',
    'minimal',
    'neon',
    'bronze',
    'silver',
    'gold',
    'emerald',
    'diamond',
    'legendary',
  ];

  String _localizedFrameLabel(BuildContext context, String id) {
    switch (id) {
      case 'bronze':
        return tr(context, 'Bronze', 'ブロンズ', 'ကြေးရောင်');
      case 'silver':
        return tr(context, 'Silver', 'シルバー', 'ငွေရောင်');
      case 'gold':
        return tr(context, 'Gold', 'ゴールド', 'ရွှေရောင်');
      case 'emerald':
        return tr(context, 'Emerald', 'エメラルド', 'မြစိမ်း');
      case 'diamond':
        return tr(context, 'Diamond', 'ダイヤ', 'စိန်ရောင်');
      case 'legendary':
        return tr(context, 'Legend', 'レジェンド', 'ဒဏ္ဍာရီ');
      case 'neon':
        return tr(context, 'Neon', 'ネオン', 'နီယွန်');
      case 'minimal':
        return tr(context, 'Minimal', 'ミニマル', 'ရိုးရှင်း');
      case 'none':
      default:
        return tr(context, 'None', 'なし', 'မထားပါ');
    }
  }

  String _unlockHintForFrame(BuildContext context, String id) {
    switch (id) {
      case 'bronze':
        return tr(
          context,
          'Claim "First Step" achievement or "3-Day Spark" streak reward to unlock.',
          '「最初の一歩」実績または「3日連続」報酬を受け取ると解放されます。',
          '“First Step” အောင်မြင်မှု သို့မဟုတ် ၃ ရက်ဆက်တိုက် ဆုလာဘ် ရယူပြီး ဖွင့်ပါ။',
        );
      case 'silver':
        return tr(
          context,
          'Claim "Receipt Master" achievement reward to unlock.',
          '「レシートマスター」実績の報酬を受け取ると解放されます。',
          '“Receipt Master” အောင်မြင်မှု ဆုလာဘ် ရယူပြီး ဖွင့်ပါ။',
        );
      case 'gold':
        return tr(
          context,
          'Claim "7-Day Consistency" achievement or "1-Week Warrior" reward to unlock.',
          '「7日間の継続」実績または「1週間」報酬を受け取ると解放されます。',
          '၇ ရက် ဆက်တိုက်မှတ်တမ်း ဆုလာဘ် ရယူပြီး ဖွင့်ပါ။',
        );
      case 'emerald':
        return tr(
          context,
          'Claim "30-Day Master" streak reward to unlock.',
          '「30日マスター」連続記録報酬を受け取ると解放されます。',
          'ရက် ၃၀ ဆက်တိုက်မှတ်တမ်း ဆုလာဘ် ရယူပြီး ဖွင့်ပါ။',
        );
      case 'diamond':
        return tr(
          context,
          'Claim "60-Day Champion" streak reward to unlock.',
          '「60日チャンピオン」連続記録報酬を受け取ると解放されます。',
          'ရက် ၆၀ ဆက်တိုက်မှတ်တမ်း ဆုလာဘ် ရယူပြီး ဖွင့်ပါ။',
        );
      case 'legendary':
        return tr(
          context,
          'Claim "100-Day Legend" streak reward to unlock.',
          '「100日レジェンド」連続記録報酬を受け取ると解放されます。',
          'ရက် ၁၀၀ ဆက်တိုက်မှတ်တမ်း ဆုလာဘ် ရယူပြီး ဖွင့်ပါ။',
        );
      default:
        return tr(
          context,
          'Claim rewards from Achievements to unlock.',
          '実績から報酬を受け取ると解放されます。',
          'အောင်မြင်မှုများမှ ဆုလာဘ်ရယူပြီး ဖွင့်ပါ။',
        );
    }
  }

  // Loads the user's current name and equipped profile frame from SettingsProvider.
  @override
  void initState() {
    super.initState();
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    _initialName = settings.userName;
    _initialFrame = settings.profileFrame;
    _nameController.text = _initialName;
    _tempFrame = _initialFrame;
  }

  bool get _hasUnsavedChanges =>
      _newImagePath != null ||
      _tempFrame != _initialFrame ||
      _nameController.text.trim() != _initialName.trim();

  // Persists any edited profile name, cropped photo, and selected frame to SettingsProvider.
  void _saveChanges() {
    final settingsProv = Provider.of<SettingsProvider>(context, listen: false);
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isNotEmpty) {
      settingsProv.updateUserName(trimmedName);
      _initialName = trimmedName;
    }
    if (_newImagePath != null) {
      settingsProv.updateProfilePicture(_newImagePath!);
      _newImagePath = null;
    }
    settingsProv.updateProfileFrame(_tempFrame);
    _initialFrame = _tempFrame;
  }

  // Intercepts backing out when the user has unsaved edits and asks whether to apply them.
  Future<void> _handleBackAttempt() async {
    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          tr(
            dialogCtx,
            'Apply Changes?',
            '変更を適用しますか？',
            'ပြောင်းလဲမှုများကို သိမ်းဆည်းမည်လား?',
          ),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          tr(
            dialogCtx,
            'You have unsaved changes to your profile. Would you like to apply them before leaving?',
            'プロフィールに未保存の変更があります。戻る前に変更を適用しますか？',
            'သင်၏ ပရိုဖိုင်တွင် မသိမ်းဆည်းရသေးသော ပြောင်းလဲမှုများ ရှိနေပါသည်။ မထွက်ခွာမီ သိမ်းဆည်းလိုပါသလား?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'discard'),
            child: Text(
              tr(dialogCtx, 'Discard', '破棄', 'မသိမ်းပါ'),
              style: const TextStyle(color: Colors.red),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'cancel'),
            child: Text(AppLocalizations.of(dialogCtx)!.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5442F5),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogCtx, 'apply'),
            child: Text(
              tr(dialogCtx, 'Apply', '適用して保存', 'သိမ်းဆည်းမည်'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (action == 'apply') {
      _saveChanges();
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    } else if (action == 'discard') {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
  }

  // Disposes the name text controller when leaving the profile editor.
  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // Builds the Profile editing UI: avatar preview with gallery image picker + 1:1 cropper,
  // name text field, unlocked & locked reward avatar frame selector, claimed badges/rewards
  // inventory, and Save button.
  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final gamification = Provider.of<GamificationProvider>(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    // Show unlocked/claimed frames first, followed by locked reward frames
    final orderedFrames = <String>[
      ..._allFrameIds.where((id) => gamification.isFrameUnlocked(id)),
      ..._allFrameIds.where((id) => !gamification.isFrameUnlocked(id)),
    ];

    final unlockedRewardFramesCount = _allFrameIds
        .where(
          (id) =>
              !GamificationProvider.defaultUnlockedFrames.contains(id) &&
              gamification.isFrameUnlocked(id),
        )
        .length;

    return PopScope(
      canPop: _allowPop || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackAttempt();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: onSurface),
            onPressed: _handleBackAttempt,
          ),
          title: Text(
            AppLocalizations.of(context)!.editProfile,
            style: TextStyle(color: onSurface, fontWeight: FontWeight.bold),
          ),
        ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  ProfileAvatar(
                    imageUrl: _newImagePath ?? settings.profilePicture,
                    frame: _tempFrame,
                    radius: 60,
                  ),
                  GestureDetector(
                    onTap: () async {
                      if (settings.isGuestUser) {
                        showGuestRegistrationDialog(
                          context,
                          featureName: 'profile picture changes',
                        );
                        return;
                      }
                      final XFile? image = await _picker.pickImage(
                        source: ImageSource.gallery,
                      );
                      if (image != null) {
                        final croppedFile = await ImageCropper().cropImage(
                          sourcePath: image.path,
                          aspectRatio: const CropAspectRatio(
                            ratioX: 1,
                            ratioY: 1,
                          ),
                          uiSettings: [
                            AndroidUiSettings(
                              toolbarTitle: 'Adjust Profile Picture',
                              toolbarColor: const Color(0xFF5442F5),
                              toolbarWidgetColor: Colors.white,
                              initAspectRatio: CropAspectRatioPreset.square,
                              lockAspectRatio: true,
                            ),
                            IOSUiSettings(
                              title: 'Adjust Profile Picture',
                              aspectRatioLockEnabled: true,
                              resetButtonHidden: true,
                            ),
                          ],
                        );

                        if (croppedFile != null) {
                          setState(() {
                            _newImagePath = croppedFile.path;
                          });
                        }
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Color(0xFF5442F5),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text(
              AppLocalizations.of(context)!.nameLabel,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: onSurface,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              enabled: !settings.isGuestUser,
              onChanged: (_) => setState(() {}),
              onTap: () {
                if (settings.isGuestUser) {
                  showGuestRegistrationDialog(
                    context,
                    featureName: 'name changes',
                  );
                }
              },
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context)!.enterYourName,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.of(context)!.profileFrame,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: onSurface,
                  ),
                ),
                Text(
                  tr(
                    context,
                    '${gamification.unlockedFrames.length} / ${_allFrameIds.length} unlocked',
                    '${gamification.unlockedFrames.length} / ${_allFrameIds.length} 解放済み',
                    '${gamification.unlockedFrames.length} / ${_allFrameIds.length} ဖွင့်ပြီး',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 126,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: orderedFrames.length,
                itemBuilder: (context, index) {
                  final frameId = orderedFrames[index];
                  final isUnlocked = gamification.isFrameUnlocked(frameId);
                  final isSelected = _tempFrame == frameId;
                  return GestureDetector(
                    onTap: () {
                      if (settings.isGuestUser) {
                        showGuestRegistrationDialog(
                          context,
                          featureName: 'frame changes',
                        );
                        return;
                      }
                      if (!isUnlocked) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              _unlockHintForFrame(context, frameId),
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() {
                        _tempFrame = frameId;
                      });
                    },
                    child: Opacity(
                      opacity: isUnlocked ? 1.0 : 0.55,
                      child: Container(
                        width: 102,
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF5442F5).withValues(alpha: 0.12)
                              : Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF5442F5)
                                : Colors.grey.withValues(alpha: 0.35),
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                ProfileAvatar(
                                  imageUrl:
                                      _newImagePath ?? settings.profilePicture,
                                  frame: frameId,
                                  radius: 25,
                                ),
                                if (!isUnlocked)
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: Colors.black87,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.lock_rounded,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                  )
                                else if (!GamificationProvider
                                    .defaultUnlockedFrames
                                    .contains(frameId))
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.verified_rounded,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _localizedFrameLabel(context, frameId),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 28),
            // CLAIMED REWARDS & INVENTORY SECTION
            _buildRewardsInventorySection(
              context,
              gamification,
              unlockedRewardFramesCount,
            ),

            const SizedBox(height: 28),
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
                  _saveChanges();
                  setState(() => _allowPop = true);
                  Navigator.pop(context);
                },
                child: Text(
                  AppLocalizations.of(context)!.save,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  // Displays the user's claimed rewards inventory (Badges, Reward Frames, Streak Freezes)
  // and links directly to AchievementsPage when unclaimed rewards are ready.
  Widget _buildRewardsInventorySection(
    BuildContext context,
    GamificationProvider gamification,
    int unlockedRewardFramesCount,
  ) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final claimedAchievements = gamification.achievements
        .where((a) => a.isRewardClaimed)
        .toList();
    final claimedMilestones = gamification.streakMilestones
        .where((m) => m.isRewardClaimed)
        .toList();
    final totalUnclaimed =
        gamification.unclaimedAchievementRewardsCount +
        gamification.unclaimedMilestoneRewardsCount;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  tr(
                    context,
                    'My Rewards & Badges',
                    '獲得した報酬とバッジ',
                    'ရရှိထားသော ဆုလာဘ်နှင့် တံဆိပ်များ',
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: onSurface,
                  ),
                ),
              ),
              if (totalUnclaimed > 0)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AchievementsPage(),
                      ),
                    );
                  },
                  child: Text(
                    tr(
                      context,
                      '$totalUnclaimed to Claim',
                      '$totalUnclaimed件受取可',
                      '$totalUnclaimed ခု ရယူရန်',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF10B981),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildInventoryChip(
                icon: Icons.auto_awesome_rounded,
                color: const Color(0xFF6366F1),
                label: tr(
                  context,
                  '$unlockedRewardFramesCount Reward Frames',
                  '報酬フレーム $unlockedRewardFramesCount個',
                  'ဆုလာဘ်ဘောင် $unlockedRewardFramesCount ခု',
                ),
              ),
              _buildInventoryChip(
                icon: Icons.ac_unit_rounded,
                color: const Color(0xFF3B82F6),
                label: tr(
                  context,
                  '${gamification.streakFreezes}x Streak Freeze',
                  'フリーズ ${gamification.streakFreezes}個',
                  'ကာကွယ်မှု ${gamification.streakFreezes} ခု',
                ),
              ),
              ...claimedAchievements.map(
                (ach) => _buildInventoryChip(
                  icon: ach.iconData,
                  color: const Color(0xFF10B981),
                  label: ach.title,
                ),
              ),
              ...claimedMilestones.map(
                (m) => _buildInventoryChip(
                  icon: m.icon,
                  color: m.accentColor,
                  label: m.title,
                ),
              ),
            ],
          ),
          if (claimedAchievements.isEmpty && claimedMilestones.isEmpty) ...[
            const SizedBox(height: 10),
            Text(
              tr(
                context,
                'Complete achievements or streak goals and tap "Claim Reward" to unlock frames and badges here.',
                '実績や連続記録の目標を達成し「報酬を受け取る」をタップすると、フレームやバッジがここに追加されます。',
                'အောင်မြင်မှုများ သို့မဟုတ် ဆက်တိုက်မှတ်တမ်း ရည်မှန်းချက်များကို ပြည့်မီပြီး “ဆုလာဘ် ရယူမည်” နှိပ်၍ ဘောင်များနှင့် တံဆိပ်များ ဖွင့်ပါ။',
              ),
              style: TextStyle(
                fontSize: 12,
                color: onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInventoryChip({
    required IconData icon,
    required Color color,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
