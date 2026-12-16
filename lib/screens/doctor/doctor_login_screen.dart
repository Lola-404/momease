import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../../services/doctor_service.dart';
import 'doctor_first_login_screen.dart';
import '../home/doctor_home_screen.dart';

/// Optional standalone Doctor Login UI; existing MomEase login can instead use
/// DoctorLoginController.login() and route based on the returned state.
class DoctorLoginController extends ChangeNotifier {
  final SupabaseClient client;
  DoctorLoginController({SupabaseClient? client}) : client = client ?? Supabase.instance.client;
  bool loading = false;
  Future<bool> login(String email, String password) async {
    if (loading) throw const DoctorServiceException('Please wait.');
    loading = true; notifyListeners();
    try {
      await client.auth.signInWithPassword(email: email.trim().toLowerCase(), password: password);
      final user = client.auth.currentUser;
      if (user == null) throw const DoctorServiceException('Login failed.');
      // Doctor status is checked by the backend before it returns password state.
      final mustChange = await DoctorService(client: client).mustChangePassword();
      debugPrint('[DoctorLoginController] Doctor login authorized.');
      return mustChange;
    } on AuthException catch (e) {
      await client.auth.signOut();
      debugPrint('[DoctorLoginController] Auth failed: ${e.statusCode}');
      throw const DoctorServiceException('Incorrect email or password, or account is unavailable.');
    } catch (e) {
      await client.auth.signOut();
      if (e is DoctorServiceException) rethrow;
      debugPrint('[DoctorLoginController] Login failed: ${e.runtimeType}');
      throw const DoctorServiceException('Unable to sign in. Please try again.');
    } finally { loading = false; notifyListeners(); }
  }
}

class DoctorLoginScreen extends StatefulWidget {
  final VoidCallback? onDoctorDashboard;
  const DoctorLoginScreen({super.key, this.onDoctorDashboard});
  @override State<DoctorLoginScreen> createState() => _DoctorLoginScreenState();
}
class _DoctorLoginScreenState extends State<DoctorLoginScreen> {
  final controller = DoctorLoginController();
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool hidden = true;
  @override void initState() { super.initState(); controller.addListener(refresh); }
  void refresh() { if (mounted) setState(() {}); }
  @override void dispose() {
    controller.removeListener(refresh); controller.dispose(); email.dispose(); password.dispose(); super.dispose();
  }
  void _goHome() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const DoctorHomeScreen()),
      (route) => false,
    );
  }

  Future<void> login() async {
    if (!form.currentState!.validate()) return;
    try {
      final needsChange = await controller.login(email.text, password.text);
      if (!mounted) return;
      if (needsChange) {
        Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          builder: (_) => const DoctorFirstLoginScreen()));
      } else {
        _goHome();
      }
    } on DoctorServiceException catch (e) {
      if (mounted) MomEaseSnackBar.showError(context, message: e.message);
    }
  }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppStyles.softPinkBackground,
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Form(
        key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.medical_services_outlined, color: AppStyles.pink, size: 58),
          const SizedBox(height: 14),
          const Text('Doctor Login', style: AppStyles.pageTitleNavy, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const Text('Welcome to MomEase', style: AppStyles.inputText, textAlign: TextAlign.center),
          const SizedBox(height: 28),
          TextFormField(controller: email, keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email], maxLength: 254,
            decoration: AppStyles.inputDecoration(hintText: 'Email Address', prefixIcon: Icons.email_outlined),
            validator: (v) => !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((v ?? '').trim())
              ? 'Enter a valid email address.' : null),
          const SizedBox(height: 8),
          TextFormField(controller: password, obscureText: hidden,
            autofillHints: const [AutofillHints.password],
            decoration: AppStyles.inputDecoration(hintText: 'Password', prefixIcon: Icons.lock_outline,
              suffixIcon: IconButton(onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(hidden ? Icons.visibility : Icons.visibility_off))),
            validator: (v) => v == null || v.isEmpty ? 'Enter your password.' : null),
          const SizedBox(height: 22),
          AppStyles.primaryActionButton(label: 'Log In', isLoading: controller.loading,
            onPressed: controller.loading ? null : login),
        ]))),
    ))),
  );
}
