import 'dart:async';
import 'package:flutter/material.dart';
import 'settings_provider.dart';
import 'auto_translator.dart';
import 'update_ffi_stub.dart'
    if (dart.library.io) 'update_ffi_io.dart';

/// Tracks the current Shorebird OTA patch number and its "What's New" release notes.
/// Whenever you push a new Shorebird patch, increment [kCurrentPatchNumber]
/// and replace [kWhatsNewItemsEn] / [kWhatsNewItemsJa] / [kWhatsNewItemsMy] ONLY with
/// the latest patch's new features and changes (remove older patch items so the dialog stays concise).
class UpdateNotifier {
  static const int kCurrentPatchNumber = 5;
  static const String kUpdateVersionLabel = 'v1.0.1 • Update #5';

  static const List<String> kWhatsNewItemsEn = [
    'Added "Today" balance filter and renamed periods to This Year, This Month, This Week, and Today.',
    'Swipe left or right on the period button at the top of the Home page to check previous or upcoming years, months, weeks, or days.',
    'Improved Saving Goals layout spacing and cleaned up the Settings profile header.',
  ];

  static const List<String> kWhatsNewItemsJa = [
    'ホーム画面の期間フィルターに「今日」を追加し、「今年」「今月」「今週」「今日」に名称を変更しました。',
    '期間ボタンを左右にスワイプすることで、前後の年・月・週・日の残高やグラフを簡単に確認できるようになりました。',
    '貯金目標カードのレイアウト間隔を改善し、設定画面のプロフィールヘッダーをすっきり整理しました。',
  ];

  static const List<String> kWhatsNewItemsMy = [
    'ပင်မစာမျက်နှာတွင် "ယနေ့" (Today) လက်ကျန်ငွေ စစ်ဆေးနိုင်သည့် လုပ်ဆောင်ချက်အသစ် ထည့်သွင်းပြီး "ယခုနှစ်"၊ "ယခုလ"၊ "ယခုအပတ်"၊ "ယနေ့" ဟု ပြောင်းလဲထားပါသည်။',
    'ပင်မစာမျက်နှာ အပေါ်ဆုံးရှိ ကာလရွေးချယ်သည့် ခလုတ်ကို ဘယ်/ညာ ပွတ်ဆွဲ (Swipe) ၍ ယခင် သို့မဟုတ် လာမည့် နှစ်၊ လ၊ အပတ် နှင့် ရက်များ၏ စာရင်းကို အလွယ်တကူ ကြည့်ရှုနိုင်ပါပြီ။',
    'စုငွေရည်မှန်းချက် ကတ်ဒီဇိုင်းနှင့် ဆက်တင်စာမျက်နှာရှိ ပရိုဖိုင်ခေါင်းစဉ်ကို ပိုမိုသပ်ရပ်အောင် ပြင်ဆင်ထားပါသည်။',
  ];

  static const String _prefKeyLastSeenPatch = 'last_seen_patch_number';
  static bool _isDialogShowing = false;
  static bool _hasNotifiedPendingDownload = false;

  /// Checks if a new Shorebird update was just downloaded and applied,
  /// and also watches for background Shorebird downloads during the session.
  static Future<void> checkAndShowWhatsNew(BuildContext context) async {
    _watchForBackgroundDownload(context);

    if (_isDialogShowing || !context.mounted) return;

    final prefs = SettingsProvider.prefs;
    final lastSeenPatch = prefs.getInt(_prefKeyLastSeenPatch) ?? 0;

    if (lastSeenPatch >= kCurrentPatchNumber) {
      return;
    }

    _isDialogShowing = true;
    await prefs.setInt(_prefKeyLastSeenPatch, kCurrentPatchNumber);

    if (!context.mounted) {
      _isDialogShowing = false;
      return;
    }

    final code = Localizations.localeOf(context).languageCode;
    final items = code == 'ja'
        ? kWhatsNewItemsJa
        : (code == 'my' ? kWhatsNewItemsMy : kWhatsNewItemsEn);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: Color(0xFF4F46E5),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(
                        ctx,
                        'New Update Downloaded!',
                        '新しいアップデートを適用しました！',
                        'အပ်ဒိတ်အသစ် ထည့်သွင်းပြီးပါပြီ!',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      kUpdateVersionLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  ctx,
                  'Your app has been automatically updated to the latest version. Here is what\'s new:',
                  'アプリが最新バージョンに自動更新されました。更新内容は以下の通りです:',
                  'သင့်အက်ပ်ကို နောက်ဆုံးဗားရှင်းသို့ အလိုအလျောက် အပ်ဒိတ်လုပ်ပြီးပါပြီ။ အသစ်ပါဝင်လာသော အချက်များမှာ -',
                ),
                style: const TextStyle(fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 14),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 3),
                        child: Icon(
                          Icons.star,
                          color: Colors.green,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item,
                          style: const TextStyle(fontSize: 13.5, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  tr(ctx, 'Got It!', 'OK', 'သိပါပြီ!'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
      },
    );

    _isDialogShowing = false;
  }

  /// Periodically checks if Shorebird just finished downloading a new patch
  /// in the background while the user is using the app, and notifies them.
  static void _watchForBackgroundDownload(BuildContext context) {
    if (_hasNotifiedPendingDownload) return;
    for (final seconds in const [5, 12, 25]) {
      Future<void>.delayed(Duration(seconds: seconds), () {
        if (_hasNotifiedPendingDownload || !context.mounted) return;
        if (isNewShorebirdPatchDownloaded()) {
          _hasNotifiedPendingDownload = true;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF4F46E5),
              duration: const Duration(seconds: 6),
              content: Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        'New update downloaded! Restart the app to apply the latest changes.',
                        '新しいアップデートがダウンロードされました！アプリを再起動すると反映されます。',
                        'အပ်ဒိတ်အသစ် ဒေါင်းလုဒ်ဆွဲပြီးပါပြီ! ပြောင်းလဲမှုများ အသက်ဝင်စေရန် အက်ပ်ကို ပြန်ဖွင့်ပေးပါ။',
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      });
    }
  }
}
