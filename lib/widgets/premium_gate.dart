import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/premium_service.dart';
import 'confirmation_dialog.dart';
import '../screens/pregnant_woman/premium_package_details.dart';

class PremiumGate {
  static Future<bool> allowed() async {
    try { return await PremiumService.instance.isPremiumActive(); }
    catch (e) { debugPrint('[PremiumGate] verification_failed ${e.runtimeType}'); return false; }
  }
  static Future<bool> require(BuildContext context) async {
    if (await allowed()) return context.mounted;
    if (!context.mounted) return false;
    final upgrade = await MomEaseConfirmationDialog.show(
      context,
      title: 'Full Access Required',
      message: 'Unlock this feature with Full Access.',
      cancelText: 'Cancel',
      confirmText: 'View Package',
    );
    if (upgrade && context.mounted) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PremiumPackageDetailsScreen()));
    }
    return false;
  }
  static Future<bool> forPregnantOnly(BuildContext context) async {
    try {
      final db = Supabase.instance.client;
      final uid = db.auth.currentUser?.id;
      if (uid == null) return false;
      final row = await db.from('user_accounts').select('role,status').eq('user_id', uid).single();
      if (!context.mounted || db.auth.currentUser?.id != uid || row['status'] != 'active') return false;
      if (row['role'] == 'pregnant_woman') return require(context);
      return ['caregiver','doctor','clinic_admin','confinement_provider'].contains(row['role']);
    } catch (e) { debugPrint('[PremiumGate] role_check_failed ${e.runtimeType}'); return false; }
  }
}
