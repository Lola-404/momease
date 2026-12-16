import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geo;
import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../auth/login_screen.dart';

/// Profile follows the Provider wave-header design, while retaining
/// Caregiver-style Personal Information, Security and Help & Support.
/// Profile operations are intentionally kept in this single screen file.
class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({super.key});

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen>
    with SingleTickerProviderStateMixin {
  final SupabaseClient _db = Supabase.instance.client;
  late final AnimationController _animation;
  bool _loading = true;
  bool _signingOut = false;
  String? _error;
  Map<String, dynamic>? _account;
  String _specialisation = '';
  String _hospital = '';

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _load();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  String _text(Object? value) => (value ?? '').toString().trim();
  String get _name => _text(_account?['full_name']).isEmpty
      ? 'Doctor' : _text(_account?['full_name']);
  String get _email => _text(_account?['email']);
  String get _avatarUrl => _text(_account?['avatar_url']);
  String get _initials {
    final parts = _name.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return 'R';
    if (parts.length == 1) return parts.first.substring(0, math.min(2, parts.first.length)).toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _load() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() { _loading = false; _error = 'Please sign in again.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    debugPrint('[DOCTOR][LOAD] Start');
    try {
      final account = await _db.from('user_accounts')
          .select('user_id,full_name,email,phone_number,address,avatar_url,role,status')
          .eq('user_id', user.id).maybeSingle();
      if (account == null || account['role'] != 'doctor') {
        throw StateError('Account or role unavailable');
      }
      final doctor = await _db.from('doctor_profiles')
          .select('specialisation,hospital_branch_id')
          .eq('user_id', user.id).maybeSingle();
      if (doctor == null) throw StateError('Doctor profile unavailable');
      final branch = await _db.from('hospital_branches')
          .select('hospital_name')
          .eq('id', doctor['hospital_branch_id']).maybeSingle();
      if (branch == null) throw StateError('Hospital branch unavailable');
      if (!mounted) return;
      setState(() {
        _account = Map<String, dynamic>.from(account);
        _specialisation = _text(doctor['specialisation']);
        _hospital = _text(branch['hospital_name']);
        _loading = false;
      });
      debugPrint('[DOCTOR][LOAD] Success');
    } catch (error) {
      debugPrint('[DOCTOR][LOAD] Failed: ${error.runtimeType}');
      if (mounted) setState(() { _loading = false; _error = 'Unable to load profile. Please retry.'; });
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  Future<void> _logout() async {
    if (_signingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Log Out')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    try {
      await _db.auth.signOut();
      debugPrint('[DOCTOR][LOGOUT] Success');
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()), (route) => false,
      );
    } catch (error) {
      debugPrint('[DOCTOR][LOGOUT] Failed: ${error.runtimeType}');
      if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to log out.');
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: RefreshIndicator(
        color: AppStyles.pink,
        onRefresh: _load,
        child: LayoutBuilder(builder: (context, bounds) => ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          children: [
            _topBar(),
            if (_loading)
              const SizedBox(height: 300, child: Center(child: CircularProgressIndicator(color: AppStyles.pink)))
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 90),
                child: Column(children: [
                  const Icon(Icons.error_outline, color: AppStyles.pink, size: 48),
                  const SizedBox(height: 14), Text(_error!, textAlign: TextAlign.center),
                  TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Retry')),
                ]),
              )
            else ...[
              _hero(),
              const SizedBox(height: 24),
              _section('Profile Settings', [
                _tile(Icons.person_outline_rounded, 'Personal Information',
                  'Update your contact and account details',
                  () => _open(const _PersonalInformationPage())),
                _line(),
                _tile(Icons.shield_outlined, 'Account Security',
                  'Change your password securely',
                  () => _open(const _SecurityPage())),
              ]),
              const SizedBox(height: 18),
              _section('Support', [
                _tile(Icons.help_outline_rounded, 'Help & Support',
                  'Get assistance with your MomEase account',
                  () => _open(const _HelpSupportPage())),
              ]),
              const SizedBox(height: 20),
              Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SizedBox(width: double.infinity, height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _signingOut ? null : _logout,
                      icon: const Icon(Icons.logout_rounded),
                      label: Text(_signingOut ? 'Logging Out...' : 'Log Out'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppStyles.pink, foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ),
              )),
              const SizedBox(height: 36),
            ],
          ],
        )),
      ),
    ),
  );

  Widget _topBar() => SizedBox(
    height: 58,
    child: Row(children: [
      const SizedBox(width: 10),
      IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppStyles.navy),
      ),
      const Expanded(child: Text('My Profile', textAlign: TextAlign.center,
        style: TextStyle(color: AppStyles.navy, fontSize: 21, fontWeight: FontWeight.w800))),
      const SizedBox(width: 58),
    ]),
  );

  Widget _hero() => Column(children: [
    SizedBox(height: 220, width: double.infinity,
      child: Stack(alignment: Alignment.topCenter, children: [
        Positioned.fill(bottom: 33,
          child: ClipPath(clipper: _WaveClipper(),
            child: Container(
              decoration: const BoxDecoration(gradient: LinearGradient(
                colors: [Color(0xFFFCE8F3), Color(0xFFF1EEFF), Color(0xFFEAF8FF)],
                begin: Alignment.topLeft, end: Alignment.bottomRight)),
              child: AnimatedBuilder(animation: _animation, builder: (_, child) {
                final t = _animation.value * math.pi * 2;
                return Stack(children: [
                  _orb(110, top: 9 + math.sin(t) * 8, left: 12, colors: const [Color(0x66FF5C9F), Color(0x00FF5C9F)]),
                  _orb(110, top: 15, right: 10 + math.cos(t) * 8, colors: const [Color(0x668E6BE8), Color(0x008E6BE8)]),
                  _orb(95, bottom: 0, left: 68, colors: const [Color(0x5577D7FF), Color(0x0077D7FF)]),
                ]);
              }),
            ),
          ),
        ),
        Positioned(top: 88,
          child: SizedBox(width: 120, height: 120,
            child: Stack(children: [
              Center(child: _avatar()),
              Positioned(right: 1, bottom: 1,
                child: Material(shape: const CircleBorder(), elevation: 2, color: Colors.white,
                  child: InkWell(customBorder: const CircleBorder(),
                    onTap: () => _open(const _PersonalInformationPage()),
                    child: const SizedBox(height: 34, width: 34,
                      child: Icon(Icons.edit_rounded, color: AppStyles.navy, size: 18)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    ),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(_name, textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 25, color: AppStyles.navy, fontWeight: FontWeight.w800))),
    const SizedBox(height: 7),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Text(_email, textAlign: TextAlign.center,
        style: const TextStyle(color: AppStyles.grey, fontSize: 12.5))),
    const SizedBox(height: 9),
    if (_specialisation.isNotEmpty)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text(
          _specialisation,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppStyles.navy,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    if (_hospital.isNotEmpty) ...[
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.local_hospital_outlined,
                color: AppStyles.pink, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                _hospital,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppStyles.grey,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
    const SizedBox(height: 14),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
      decoration: BoxDecoration(color: Colors.white,
        border: Border.all(color: const Color(0xFFE8D9EA)), borderRadius: BorderRadius.circular(30)),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.badge_outlined, size: 18, color: AppStyles.pink),
        SizedBox(width: 8),
        Text('Doctor Account', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppStyles.navy)),
      ]),
    ),
  ]);

  Widget _avatar() => Container(
    width: 108, height: 108,
    padding: const EdgeInsets.all(4),
    decoration: const BoxDecoration(shape: BoxShape.circle,
      gradient: LinearGradient(colors: [AppStyles.pink, AppStyles.purple, Color(0xFF77D7FF), Color(0xFFFFC85F)])),
    child: Container(decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
      child: ClipOval(child: _avatarUrl.isEmpty
        ? _avatarFallback()
        : Image.network(_avatarUrl, fit: BoxFit.cover,
          errorBuilder: (_, error, stack) => _avatarFallback())),
    ),
  );

  Widget _avatarFallback() => ColoredBox(color: const Color(0xFFF9F4FF),
    child: Center(child: Text(_initials, style: const TextStyle(
      color: AppStyles.navy, fontSize: 28, fontWeight: FontWeight.w800))));

  Widget _orb(double size, {double? top, double? left, double? right,
      double? bottom, required List<Color> colors}) => Positioned(
    top: top, left: left, right: right, bottom: bottom,
    child: IgnorePointer(child: Container(width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: colors)))),
  );

  Widget _section(String title, List<Widget> children) => Center(
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          decoration: BoxDecoration(color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFF0E8F8)),
            boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 16, offset: Offset(0, 6))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppStyles.navy)),
            const SizedBox(height: 12), ...children,
          ]),
        ),
      ),
    ),
  );

  Widget _line() => const Divider(height: 1, color: Color(0xFFF0E8F8));
  Widget _tile(IconData icon, String title, String subtitle, VoidCallback callback) =>
    InkWell(onTap: callback, borderRadius: BorderRadius.circular(16),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(children: [
          Container(width: 48, height: 48,
            decoration: BoxDecoration(color: const Color(0xFFFFF2F8), borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, size: 23, color: AppStyles.navy)),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: AppStyles.navy, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: AppStyles.grey, fontSize: 11.5, height: 1.4)),
          ])),
          const Icon(Icons.chevron_right_rounded, color: AppStyles.grey),
        ]),
      ),
    );
}


// Subpages follow the Pregnant Woman Profile layout and design language.
class _ProfileSubpage extends StatelessWidget {
  const _ProfileSubpage({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white, foregroundColor: AppStyles.navy,
      elevation: 0, centerTitle: true, automaticallyImplyLeading: false,
      leading: IconButton(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
    ),
    body: SafeArea(child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    )),
  );
}

class _PersonalInformationPage extends StatefulWidget {
  const _PersonalInformationPage();
  @override
  State<_PersonalInformationPage> createState() => _PersonalInformationPageState();
}

class _PersonalInformationPageState extends State<_PersonalInformationPage> {
  final _db = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  String _name = '', _email = '', _avatar = '';
  String? _error;
  bool _loading = true, _saving = false, _uploading = false;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _phone.dispose(); _address.dispose(); super.dispose(); }

  Future<void> _load() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() { _error = 'Please sign in again.'; _loading = false; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final row = await _db.from('user_accounts')
          .select('full_name,email,phone_number,address,avatar_url,role')
          .eq('user_id', user.id).maybeSingle();
      if (row == null || row['role'] != 'doctor') throw StateError('Unauthorized account');
      if (!mounted) return;
      setState(() {
        _name = (row['full_name'] ?? '').toString();
        _email = user.email ?? (row['email'] ?? '').toString();
        _phone.text = (row['phone_number'] ?? '').toString();
        _address.text = (row['address'] ?? '').toString();
        _avatar = (row['avatar_url'] ?? '').toString();
        _loading = false;
      });
      debugPrint('[DOCTOR][PERSONAL] loaded');
    } catch (e) {
      debugPrint('[DOCTOR][PERSONAL] load_failed type=${e.runtimeType}');
      if (mounted) setState(() { _error = 'Unable to load personal information.'; _loading = false; });
    }
  }

  Future<void> _save() async {
    if (_saving || _uploading || !(_formKey.currentState?.validate() ?? false)) return;
    final user = _db.auth.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      final result = await _db.from('user_accounts').update({
        'phone_number': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'address': _address.text.trim().isEmpty ? null : _address.text.trim(),
      }).eq('user_id', user.id).eq('role', 'doctor').select('user_id').maybeSingle();
      if (result == null) throw StateError('Update not confirmed');
      debugPrint('[DOCTOR][PERSONAL] saved');
      if (mounted) MomEaseSnackBar.showSuccess(context, message: 'Personal information updated.');
    } catch (e) {
      debugPrint('[DOCTOR][PERSONAL] save_failed type=${e.runtimeType}');
      if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to save. Check account permissions.');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _changePhoto() async {
    if (_uploading || _saving) return;
    final user = _db.auth.currentUser;
    if (user == null) return;
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery,
          maxWidth: 1024, maxHeight: 1024, imageQuality: 82);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        if (mounted) MomEaseSnackBar.showError(context, message: 'Select a photo under 5 MB.');
        return;
      }
      if (!mounted) return;
      setState(() => _uploading = true);
      final path = '${user.id}/avatar.jpg';
      await _db.storage.from('profile-avatars').uploadBinary(path, bytes,
          fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
      final url = _db.storage.from('profile-avatars').getPublicUrl(path);
      final saved = await _db.from('user_accounts').update({'avatar_url': url})
          .eq('user_id', user.id).eq('role', 'doctor').select('avatar_url').maybeSingle();
      if (saved == null) throw StateError('Photo update not confirmed');
      debugPrint('[DOCTOR][AVATAR] saved');
      if (mounted) {
        setState(() => _avatar = '$url?t=${DateTime.now().millisecondsSinceEpoch}');
        MomEaseSnackBar.showSuccess(context, message: 'Profile photo updated.');
      }
    } catch (e) {
      debugPrint('[DOCTOR][AVATAR] save_failed type=${e.runtimeType}');
      if (mounted) MomEaseSnackBar.showError(context, message: 'Photo upload failed. Check storage permissions.');
    } finally { if (mounted) setState(() => _uploading = false); }
  }

  Widget _readOnly(String label, String value, IconData icon) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppStyles.navy))),
        const Icon(Icons.lock_outline_rounded, color: AppStyles.grey, size: 14),
        const SizedBox(width: 4),
        const Text('Read only', style: TextStyle(color: AppStyles.grey, fontSize: 10)),
      ]),
      const SizedBox(height: 9),
      Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        decoration: BoxDecoration(color: const Color(0xFFF8F6F8), borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE9E2E7))),
        child: Row(children: [Icon(icon, color: AppStyles.grey, size: 20), const SizedBox(width: 12),
          Expanded(child: Text(value.isEmpty ? 'Not available' : value, style: const TextStyle(color: AppStyles.navy)))])),
    ]);

  Widget _editable(String label, TextEditingController controller, IconData icon,
      {bool phone = false, int lines = 1}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: AppStyles.navy, fontWeight: FontWeight.w700)),
      const SizedBox(height: 9),
      TextFormField(controller: controller, maxLines: lines, maxLength: phone ? 20 : 255,
        keyboardType: phone ? TextInputType.phone : TextInputType.streetAddress,
        validator: (value) {
          final v = (value ?? '').trim();
          if (!phone) return v.length > 255 ? 'Address must be 255 characters or fewer.' : null;
          if (v.isEmpty) return null;
          final compact = v.replaceAll(RegExp(r'[\s()-]'), '');
          final local = compact.startsWith('+60') ? '0${compact.substring(3)}' : compact;
          return RegExp(r'^0(?:1[0-9]{8,9}|[3-9][0-9]{7,8})$').hasMatch(local)
              ? null : 'Enter a valid Malaysian phone number.';
        },
        decoration: InputDecoration(prefixIcon: Icon(icon, color: AppStyles.grey), filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppStyles.pink, width: 1.5)))),
    ]);

  @override
  Widget build(BuildContext context) => _ProfileSubpage(title: 'Personal Information',
    child: _loading ? const Center(child: Padding(padding: EdgeInsets.all(60),
      child: CircularProgressIndicator(color: AppStyles.pink)))
      : _error != null ? Column(children: [
          const SizedBox(height: 30), Text(_error!),
          TextButton(onPressed: _load, child: const Text('Try Again')),
        ])
      : Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Column(children: [
            Container(width: 98, height: 98, padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFF7BFD9), width: 2)),
              child: ClipOval(child: _avatar.isEmpty
                ? const ColoredBox(color: Color(0xFFFCE4F0), child: Icon(Icons.person_rounded, size: 48, color: AppStyles.pink))
                : Image.network(_avatar, fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.person_rounded, color: AppStyles.pink, size: 45)))),
            TextButton.icon(onPressed: _uploading || _saving ? null : _changePhoto,
              icon: _uploading ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.photo_camera_outlined, size: 18),
              label: Text(_uploading ? 'Uploading...' : 'Change Photo'),
              style: TextButton.styleFrom(foregroundColor: AppStyles.pink)),
            const SizedBox(height: 8),
            const Text('My Personal Information', style: TextStyle(color: AppStyles.navy,
                fontSize: 24, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text('View your account details and update\nyour contact information.',
                textAlign: TextAlign.center, style: TextStyle(color: AppStyles.grey, fontSize: 13, height: 1.5)),
          ])),
          const SizedBox(height: 26),
          Container(width: double.infinity, padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0xFFFFFCFD), borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFF0E7EC))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _readOnly('Full Name', _name, Icons.person_outline), const SizedBox(height: 20),
              _readOnly('Email', _email, Icons.email_outlined), const SizedBox(height: 20),
              _editable('Phone Number', _phone, Icons.phone_outlined, phone: true),
              const SizedBox(height: 16),
              _editable('Address', _address, Icons.location_on_outlined, lines: 3),
            ])),
          const SizedBox(height: 22),
          SizedBox(width: double.infinity, height: 52,
            child: ElevatedButton(onPressed: _saving || _uploading ? null : _save,
              style: ElevatedButton.styleFrom(backgroundColor: AppStyles.pink,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: Text(_saving ? 'Saving...' : 'Save Changes'))),
        ])));
}

class _SecurityPage extends StatelessWidget {
  const _SecurityPage();
  Widget _tile(BuildContext context, IconData icon, String title, String subtitle,
      VoidCallback onTap, {bool destructive = false}) => Material(
    color: Colors.white, borderRadius: BorderRadius.circular(16),
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16),
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x3017214A))),
        child: Row(children: [
          Container(width: 44, height: 44,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(13),
              color: destructive ? const Color(0xFFFFEEEE) : const Color(0xFFF4EDFA)),
            child: Icon(icon, color: destructive ? const Color(0xFFB42335) : const Color(0xFF9D63D8))),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13,
              color: destructive ? const Color(0xFFB42335) : AppStyles.navy)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: AppStyles.grey, fontSize: 11)),
          ])),
          const Icon(Icons.chevron_right_rounded, color: AppStyles.grey),
        ])),
    ),
  );

  @override
  Widget build(BuildContext context) => _ProfileSubpage(title: 'Account Security',
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Center(child: Column(children: [
        Container(width: 70, height: 70,
          decoration: const BoxDecoration(color: Color(0xFFFFEDF5), shape: BoxShape.circle),
          child: const Icon(Icons.shield_outlined, color: AppStyles.pink, size: 34)),
        const SizedBox(height: 15),
        const Text('Privacy & Protection', style: TextStyle(fontSize: 18,
          fontWeight: FontWeight.w800, color: AppStyles.navy)),
        const SizedBox(height: 8),
        const Text('Manage your password and keep your account secure.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppStyles.grey)),
      ])),
      const SizedBox(height: 18),
      const Text('Login & Security', style: TextStyle(fontSize: 14,
        fontWeight: FontWeight.w800, color: AppStyles.navy)),
      const SizedBox(height: 12),
      _tile(context, Icons.lock_outline_rounded, 'Change Password',
        'Update your login password', () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const _ChangePasswordPage()))),
      const SizedBox(height: 18),
      const Text('Account Management', style: TextStyle(fontSize: 14,
        fontWeight: FontWeight.w800, color: AppStyles.navy)),
      const SizedBox(height: 12),
      _tile(context, Icons.delete_outline_rounded, 'Delete Account',
        'Permanently delete your MomEase account', () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const _DeleteAccountPage())), destructive: true),
    ]));
}

class _ChangePasswordPage extends StatefulWidget {
  const _ChangePasswordPage();
  @override
  State<_ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<_ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController(), _next = TextEditingController(), _confirm = TextEditingController();
  bool _busy = false, _showCurrent = false, _showNext = false, _showConfirm = false;
  @override
  void dispose() { _current.dispose(); _next.dispose(); _confirm.dispose(); super.dispose(); }
  Widget _field(String label, TextEditingController controller, bool visible, VoidCallback toggle,
      String? Function(String?) validator) => TextFormField(
    controller: controller, obscureText: !visible, enableSuggestions: false, autocorrect: false,
    validator: validator,
    decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.lock_outline_rounded),
      suffixIcon: IconButton(onPressed: toggle,
        icon: Icon(visible ? Icons.visibility_outlined : Icons.visibility_off_outlined)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppStyles.navy, width: 1.4))));
  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final auth = Supabase.instance.client.auth;
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      MomEaseSnackBar.showError(context, message: 'Password change requires an email/password account.');
      return;
    }
    setState(() => _busy = true);
    try {
      await auth.signInWithPassword(email: email, password: _current.text);
      await auth.updateUser(UserAttributes(password: _next.text));
      debugPrint('[DOCTOR][PASSWORD] updated');
      if (!mounted) return;
      MomEaseSnackBar.showSuccess(context, message: 'Password updated successfully.');
      Navigator.of(context).pop();
    } catch (e) {
      debugPrint('[DOCTOR][PASSWORD] failed type=${e.runtimeType}');
      if (mounted) {
        MomEaseSnackBar.showError(context,
        message: 'Unable to update password. Check your current password.');
      }
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => _ProfileSubpage(title: 'Change Password',
    child: Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Center(child: Icon(Icons.lock_reset_rounded, size: 60, color: AppStyles.pink)),
      const SizedBox(height: 15),
      const Center(child: Text('Change Password', style: TextStyle(fontSize: 20,
          fontWeight: FontWeight.w800, color: AppStyles.navy))),
      const SizedBox(height: 24),
      _field('Current Password', _current, _showCurrent, () => setState(() => _showCurrent = !_showCurrent),
          (v) => (v ?? '').isEmpty ? 'Enter current password.' : null),
      const SizedBox(height: 16),
      _field('New Password', _next, _showNext, () => setState(() => _showNext = !_showNext),
          (v) => (v ?? '').length < 8 ? 'Use at least 8 characters.' : null),
      const SizedBox(height: 16),
      _field('Confirm New Password', _confirm, _showConfirm, () => setState(() => _showConfirm = !_showConfirm),
          (v) => v != _next.text ? 'Passwords do not match.' : null),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, height: 52,
        child: ElevatedButton(onPressed: _busy ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: AppStyles.pink, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          child: Text(_busy ? 'Updating...' : 'Update Password'))),
    ])));
}

class _DeleteAccountPage extends StatefulWidget {
  const _DeleteAccountPage();
  @override
  State<_DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<_DeleteAccountPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController(), _confirmation = TextEditingController();
  bool _busy = false;
  @override
  void dispose() { _password.dispose(); _confirmation.dispose(); super.dispose(); }
  Future<void> _delete() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final approved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete Account?'),
      content: const Text('This action is permanent. Your account and associated data may be deleted. Continue?'),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Delete', style: TextStyle(color: Color(0xFFB42335)))),
      ],
    ));
    if (approved != true || !mounted) return;
    final db = Supabase.instance.client;
    final email = db.auth.currentUser?.email;
    if (email == null) {
      MomEaseSnackBar.showError(context, message: 'This action requires an email/password account.');
      return;
    }
    setState(() => _busy = true);
    try {
      await db.auth.signInWithPassword(email: email, password: _password.text);
      // This must be an authorized, deployed server-side deletion function.
      final response = await db.functions.invoke('delete-my-account',
        body: <String, dynamic>{'confirmation': 'DELETE'});
      if (response.status < 200 || response.status >= 300) {
        throw StateError('Deletion function rejected request');
      }
      await db.auth.signOut();
      debugPrint('[DOCTOR][DELETE] completed');
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()), (_) => false);
    } catch (e) {
      debugPrint('[DOCTOR][DELETE] failed type=${e.runtimeType}');
      if (mounted) {
        MomEaseSnackBar.showError(context,
        message: 'Unable to delete account. Please contact support.');
      }
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => _ProfileSubpage(title: 'Delete Account',
    child: Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Center(child: Icon(Icons.warning_amber_rounded, size: 58, color: Color(0xFFB42335))),
      const SizedBox(height: 16),
      const Text('Deleting your account is permanent. Confirm your password and type DELETE.',
        style: TextStyle(color: AppStyles.navy, height: 1.5)),
      const SizedBox(height: 24),
      TextFormField(controller: _password, obscureText: true,
        decoration: const InputDecoration(labelText: 'Current Password', border: OutlineInputBorder()),
        validator: (v) => (v ?? '').isEmpty ? 'Enter your password.' : null),
      const SizedBox(height: 16),
      TextFormField(controller: _confirmation,
        decoration: const InputDecoration(labelText: 'Type DELETE to confirm', border: OutlineInputBorder()),
        validator: (v) => v == 'DELETE' ? null : 'Type DELETE exactly.'),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, height: 52,
        child: ElevatedButton(onPressed: _busy ? null : _delete,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFB42335), foregroundColor: Colors.white),
          child: Text(_busy ? 'Deleting...' : 'Delete Account'))),
    ])));
}

class _HelpSupportPage extends StatefulWidget {
  const _HelpSupportPage();
  @override
  State<_HelpSupportPage> createState() => _HelpSupportPageState();
}

class _HelpSupportPageState extends State<_HelpSupportPage> {
  static const String _supportEmail = 'momease921@gmail.com';
  final _db = Supabase.instance.client;
  final _search = TextEditingController();
  bool _loading = true;
  String? _error;
  String _query = '';
  List<Map<String, dynamic>> _branches = [];
  bool _sortingNearest = false;
  bool _nearestEnabled = false;
  String? _nearestNotice;
  final Map<int, double> _distancesKm = {};
  final Map<int, geo.Location?> _coordinateCache = {};
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _db.from('hospital_branches')
          .select('id,hospital_name,state,city,address,phone_number,email,maps_url,is_active')
          .eq('is_active', true).order('hospital_name');
      if (!mounted) return;
      setState(() { _branches = List<Map<String, dynamic>>.from(rows); _loading = false; });
      debugPrint('[DOCTOR][SUPPORT] hospital_directory_loaded');
    } catch (e) {
      debugPrint('[DOCTOR][SUPPORT] failed type=${e.runtimeType}');
      if (mounted) setState(() { _error = 'Hospital directory is unavailable.'; _loading = false; });
    }
  }
  Future<void> _sortByNearest() async {
    if (_sortingNearest) return;
    if (_nearestEnabled) {
      setState(() { _nearestEnabled = false; _nearestNotice = null; });
      return;
    }
    setState(() { _sortingNearest = true; _nearestNotice = null; });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Location Services are disabled');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Location permission unavailable');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)));
      final distances = <int, double>{};
      for (final branch in _branches) {
        final id = (branch['id'] as num).toInt();
        geo.Location? point = _coordinateCache[id];
        if (!_coordinateCache.containsKey(id)) {
          final address = (branch['address'] ?? '').toString().trim();
          if (address.isNotEmpty) {
            try {
              final places = await geo.Geocoding().locationFromAddress('$address, Malaysia')
                  .timeout(const Duration(seconds: 8));
              point = places.isEmpty ? null : places.first;
            } catch (e) {
              debugPrint('[DOCTOR][SUPPORT] geocode_failed type=${e.runtimeType}');
            }
          }
          _coordinateCache[id] = point;
        }
        if (point != null) {
          distances[id] = Geolocator.distanceBetween(position.latitude,
              position.longitude, point.latitude, point.longitude) / 1000.0;
        }
      }
      if (distances.isEmpty) throw StateError('No geocoded hospital locations');
      if (!mounted) return;
      setState(() {
        _distancesKm..clear()..addAll(distances);
        _nearestEnabled = true;
        if (distances.length < _branches.length) {
          _nearestNotice = 'Some branches could not be located and appear last.';
        }
      });
    } catch (e) {
      debugPrint('[DOCTOR][SUPPORT] nearest_failed type=${e.runtimeType}');
      if (mounted) {
        MomEaseSnackBar.showError(context,
        message: 'Unable to sort by nearest. Check location permission and try again.');
      }
    } finally { if (mounted) setState(() => _sortingNearest = false); }
  }
  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to open link.');
    }
  }
  Widget _contact(IconData icon, String title, String subtitle, VoidCallback? tap) => Expanded(
    child: InkWell(onTap: tap, borderRadius: BorderRadius.circular(16),
      child: Container(padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFFFFCFD),
          border: Border.all(color: const Color(0xFFECE3E8)),
          borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Icon(icon, color: AppStyles.pink, size: 25), const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700,
            color: AppStyles.navy, fontSize: 12)),
          const SizedBox(height: 5),
          Text(subtitle, textAlign: TextAlign.center,
            style: const TextStyle(color: AppStyles.grey, fontSize: 10)),
        ])),
    ));
  @override
  Widget build(BuildContext context) {
    final visible = _branches.where((b) => ['hospital_name', 'state', 'city', 'address']
        .any((field) => (b[field] ?? '').toString().toLowerCase().contains(_query.toLowerCase()))).toList();
    if (_nearestEnabled) {
      visible.sort((a, b) {
        final da = _distancesKm[(a['id'] as num).toInt()];
        final db = _distancesKm[(b['id'] as num).toInt()];
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
    }
    return _ProfileSubpage(title: 'Help & Support', child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('How can we help?', style: TextStyle(color: AppStyles.navy,
          fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('For MomEase account or technical support, contact our team below.',
          style: TextStyle(color: AppStyles.grey, fontSize: 11, height: 1.5)),
        const SizedBox(height: 16),
        Row(children: [
          _contact(Icons.call_outlined, 'Call Us', 'Support number not available yet', null),
          const SizedBox(width: 12),
          _contact(Icons.email_outlined, 'Email Us', _supportEmail,
            () => _open(Uri(scheme: 'mailto', path: _supportEmail))),
        ]),
        const SizedBox(height: 28),
        Row(children: [
          const Expanded(child: Text('Our Hospital Branches',
            style: TextStyle(color: AppStyles.navy, fontSize: 16, fontWeight: FontWeight.w800))),
          IconButton(onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded, color: AppStyles.pink)),
        ]),
        const Text('Columbia Asia hospital contact directory',
          style: TextStyle(color: AppStyles.grey, fontSize: 11)),
        const SizedBox(height: 13),
        TextField(controller: _search, onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(hintText: 'Search hospitals...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty ? null : IconButton(
              onPressed: () { _search.clear(); setState(() => _query = ''); },
              icon: const Icon(Icons.close_rounded)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _loading || _sortingNearest ? null : _sortByNearest,
          icon: _sortingNearest
              ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(_nearestEnabled ? Icons.check_rounded : Icons.near_me_outlined),
          label: Text(_nearestEnabled ? 'Showing Nearest First' : 'Sort by Nearest'),
        ),
        if (_nearestNotice != null) Text(_nearestNotice!,
          style: const TextStyle(color: AppStyles.grey, fontSize: 11)),
        const SizedBox(height: 14),
        if (_loading) const Center(child: CircularProgressIndicator(color: AppStyles.pink))
        else if (_error != null) Column(children: [Text(_error!),
          TextButton(onPressed: _load, child: const Text('Try Again'))])
        else if (visible.isEmpty) const Text('No matching hospital branches.')
        else ...visible.map((b) {
          final name = (b['hospital_name'] ?? '').toString();
          final city = (b['city'] ?? '').toString();
          final state = (b['state'] ?? '').toString();
          final address = (b['address'] ?? '').toString();
          final phone = (b['phone_number'] ?? '').toString();
          final email = (b['email'] ?? '').toString();
          final maps = (b['maps_url'] ?? '').toString();
          final uri = Uri.tryParse(maps);
          final validMap = uri != null && uri.scheme == 'https' &&
            ['google.com','www.google.com','maps.google.com','maps.app.goo.gl'].contains(uri.host);
          return Container(margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFFFFCFD),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFECE3E8))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(color: AppStyles.navy,
                  fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 5),
              Text([city,state].where((v) => v.isNotEmpty).join(', '),
                style: const TextStyle(color: AppStyles.grey, fontSize: 11)),
              if (address.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6),
                child: Text(address, style: const TextStyle(color: AppStyles.grey, fontSize: 11))),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                if (phone.isNotEmpty) TextButton.icon(
                  onPressed: () => _open(Uri(scheme: 'tel', path: phone)),
                  icon: const Icon(Icons.call_outlined, size: 17), label: const Text('Call')),
                if (email.isNotEmpty) TextButton.icon(
                  onPressed: () => _open(Uri(scheme: 'mailto', path: email)),
                  icon: const Icon(Icons.email_outlined, size: 17), label: const Text('Email')),
                if (validMap) TextButton.icon(onPressed: () => _open(uri),
                  icon: const Icon(Icons.directions_outlined, size: 17),
                  label: const Text('Directions')),
              ]),
            ]));
        }),
      ]));
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height * 0.77)
    ..quadraticBezierTo(size.width * 0.52, size.height * 1.07, 0, size.height * 0.75)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
