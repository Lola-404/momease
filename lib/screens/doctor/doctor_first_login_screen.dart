import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../utils/app_styles.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';
import '../../services/doctor_service.dart';
import '../home/doctor_home_screen.dart';

/// Mandatory password setup for a doctor whose must_change_password is true.
class DoctorFirstLoginScreen extends StatefulWidget {
  final VoidCallback? onCompleted;
  const DoctorFirstLoginScreen({super.key, this.onCompleted});

  @override
  State<DoctorFirstLoginScreen> createState() =>
      _DoctorFirstLoginScreenState();
}

class _DoctorFirstLoginScreenState extends State<DoctorFirstLoginScreen> {
  static const _bunnyAsset = 'assets/images/bunny/bunny_reset_password.png';

  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _loading = false;

  bool get _hasLength => _passwordController.text.length >= 8;
  bool get _hasLetter => RegExp(r'[A-Za-z]').hasMatch(_passwordController.text);
  bool get _hasNumber => RegExp(r'[0-9]').hasMatch(_passwordController.text);
  bool get _valid => _hasLength && _hasLetter && _hasNumber;

  int get _strengthScore {
    final p = _passwordController.text;
    if (p.isEmpty) return 0;
    var score = 0;
    if (p.length >= 8) score++;
    if (p.length >= 12) score++;
    if (RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'[A-Z]').hasMatch(p)) score++;
    if (RegExp(r'[0-9]').hasMatch(p)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    return score;
  }

  String get _strengthLabel {
    if (_passwordController.text.isEmpty) return '';
    if (_strengthScore <= 2) return 'Weak';
    if (_strengthScore <= 4) return 'Medium';
    return 'Strong';
  }

  Color get _strengthColor {
    switch (_strengthLabel) {
      case 'Strong': return AppStyles.passwordStrong;
      case 'Medium': return AppStyles.passwordMedium;
      default: return AppStyles.passwordWeak;
    }
  }

  double get _strengthProgress {
    switch (_strengthLabel) {
      case 'Strong': return 1.0;
      case 'Medium': return 0.66;
      default: return 0.33;
    }
  }

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_refresh);
    _confirmController.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _passwordController.removeListener(_refresh);
    _confirmController.removeListener(_refresh);
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_loading || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) {
        throw StateError('Missing authenticated session');
      }
      await client.auth.updateUser(
        UserAttributes(password: _passwordController.text),
      );
      // Keep the mandatory flag until Auth has accepted the new password.
      await DoctorService().finishPasswordChange();
      if (!mounted) return;
      _passwordController.clear();
      _confirmController.clear();
      await MomEaseSuccessDialog.show(
        context,
        title: 'Password Updated!',
        message: 'Your password has been changed successfully.',
      );
      if (!mounted) return;
      if (widget.onCompleted != null) {
        widget.onCompleted!();
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const DoctorHomeScreen()),
          (_) => false,
        );
      }
    } on AuthException catch (e) {
      debugPrint('[DoctorFirstLogin] Auth update failed: ${e.statusCode ?? 'unknown'}');
      if (mounted) {
        await MomEaseErrorDialog.show(
          context,
          message: 'Unable to update your password. Please check the password requirements and try again.',
        );
      }
    } catch (e) {
      debugPrint('[DoctorFirstLogin] Password setup failed: ${e.runtimeType}');
      if (mounted) {
        await MomEaseErrorDialog.show(
          context,
          message: 'Unable to complete password setup. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool obscure,
    required VoidCallback toggle,
    required String? Function(String?) validator,
    required TextInputAction action,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppStyles.inputLabel),
      const SizedBox(height: 6),
      TextFormField(
        controller: controller,
        obscureText: obscure,
        enabled: !_loading,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.none,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: action,
        onFieldSubmitted: (_) { if (action == TextInputAction.done) _save(); },
        validator: validator,
        style: AppStyles.inputText,
        decoration: AppStyles.inputDecoration(
          hintText: hint,
          prefixIcon: Icons.lock_outline_rounded,
          suffixIcon: IconButton(
            tooltip: obscure ? 'Show password' : 'Hide password',
            onPressed: _loading ? null : toggle,
            icon: Icon(
              obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              color: AppStyles.purple,
              size: AppStyles.inputIconSize,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _requirement(String text, bool met) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(children: [
      Icon(met ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 15, color: met ? AppStyles.passwordStrong : AppStyles.grey),
      const SizedBox(width: 7),
      Expanded(child: Text(text, style: AppStyles.sectionSubtitle.copyWith(
        color: met ? AppStyles.navy : AppStyles.grey,
        fontWeight: met ? FontWeight.w600 : FontWeight.w400,
      ))),
    ]),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text('Set New Password', style: AppStyles.sectionTitle),
      ),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Form(
            key: _formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: 190, child: Stack(children: [
                const Align(alignment: Alignment.centerLeft, child: Padding(
                  padding: EdgeInsets.only(right: 115),
                  child: Column(mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Create New', style: AppStyles.pageTitleNavy),
                      Text('Password', style: AppStyles.pageTitlePink),
                      SizedBox(height: 8),
                      Text('Create a strong password to keep your MomEase doctor account secure.',
                        style: AppStyles.pageSubtitle),
                    ]),
                )),
                Align(alignment: Alignment.bottomRight,
                  child: Image.asset(_bunnyAsset, width: 145, fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox(width: 145))),
              ])),
              const SizedBox(height: 24),
              _field(
                label: 'New Password', hint: 'Enter your new password',
                controller: _passwordController, obscure: _obscurePassword,
                toggle: () => setState(() => _obscurePassword = !_obscurePassword),
                action: TextInputAction.next,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter a new password.';
                  if (!_valid) return 'Password must be at least 8 characters and contain a letter and number.';
                  return null;
                },
              ),
              if (_passwordController.text.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(children: [
                  const Text('Password Strength:', style: AppStyles.sectionSubtitle),
                  const SizedBox(width: 6),
                  Text(_strengthLabel, style: AppStyles.sectionSubtitle.copyWith(
                    color: _strengthColor, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 7),
                ClipRRect(borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: _strengthProgress, minHeight: 5,
                    backgroundColor: AppStyles.softPurpleBackground,
                    valueColor: AlwaysStoppedAnimation<Color>(_strengthColor),
                  )),
              ],
              const SizedBox(height: 22),
              _field(
                label: 'Confirm New Password', hint: 'Confirm your new password',
                controller: _confirmController, obscure: _obscureConfirm,
                toggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                action: TextInputAction.done,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please confirm your password.';
                  if (value != _passwordController.text) return 'Passwords do not match.';
                  return null;
                },
              ),
              const SizedBox(height: 22),
              const Text('Password must contain:', style: AppStyles.inputLabel),
              const SizedBox(height: 9),
              _requirement('At least 8 characters', _hasLength),
              _requirement('At least one letter (A-Z or a-z)', _hasLetter),
              _requirement('At least one number (0-9)', _hasNumber),
              const SizedBox(height: 26),
              AppStyles.primaryActionButton(
                label: 'Set New Password', isLoading: _loading,
                onPressed: _loading ? null : _save,
              ),
            ]),
          ),
        ),
      ))),
    ),
  );
}
