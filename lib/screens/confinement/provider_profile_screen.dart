import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../utils/app_styles.dart';
import '../terms_privacy_screen.dart';
import '../auth/login_screen.dart';

class ProviderProfileScreen extends StatefulWidget {
  const ProviderProfileScreen({super.key});

  @override
  State<ProviderProfileScreen> createState() => _ProviderProfileScreenState();
}

class _ProviderProfileScreenState extends State<ProviderProfileScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;

  final SupabaseClient _db = Supabase.instance.client;

  bool _loading = true;
  bool _saving = false;
  bool _editOpen = false;
  bool _uploadingAvatar = false;
  bool _uploadingCover = false;
  bool _signingOut = false;

  String? _error;
  Map<String, dynamic>? _account;
  Map<String, dynamic>? _centre;

  @override
  void initState() {
    super.initState();

    _animation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _loadProfile();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  String _str(dynamic value) => (value ?? '').toString();

  String get _displayName {
    final centreName = _str(_centre?['centre_name']).trim();
    if (centreName.isNotEmpty) return centreName;
    final name = _str(_account?['full_name']).trim();
    if (name.isNotEmpty) return name;
    return _str(_account?['email']);
  }

  String get _initials {
    final words = _displayName
        .replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) return 'CC';

    if (words.length == 1) {
      return words.first
          .substring(0, math.min(2, words.first.length))
          .toUpperCase();
    }

    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  String get _contactLine {
    final email = _str(_account?['email']);
    final phone = _str(_account?['phone_number']);

    if (phone.isEmpty) return email;
    return '$email  |  $phone';
  }

  Future<void> _loadProfile() async {
    final user = _db.auth.currentUser;

    if (user == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Please log in first.';
      });
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    debugPrint('[PROVIDER.PROFILE][LOAD] Started');

    try {
      final account = await _db
          .from('user_accounts')
          .select('user_id,email,full_name,phone_number,avatar_url,role,status')
          .eq('user_id', user.id)
          .maybeSingle();

      if (account == null) {
        throw StateError('Provider account not found.');
      }

      // Centre data is optional for the profile display.
      Map<String, dynamic>? centre;

      try {
        centre = await _db
            .from('confinement_centres')
            .select('centre_id,centre_name,address,phone_number,description,cover_url')
            .eq('provider_user_id', user.id)
            .order('centre_id')
            .limit(1)
            .maybeSingle();
      } catch (error) {
        debugPrint(
          '[PROVIDER.PROFILE][CENTRE] Read failed: '
          '${error.runtimeType}',
        );
      }

      if (!mounted) return;

      setState(() {
        _account = Map<String, dynamic>.from(account);
        _centre = centre == null ? null : Map<String, dynamic>.from(centre);
        _loading = false;
      });

      debugPrint('[PROVIDER.PROFILE][LOAD] Success');
    } catch (error) {
      debugPrint('[PROVIDER.PROFILE][LOAD] Failed: ${error.runtimeType}');

      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Unable to load profile. Please try again.';
      });
    }
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String? _phoneValidator(String? value) {
    final phone = (value ?? '').trim();

    if (phone.isEmpty) return null;

    final normalized = phone.replaceAll(RegExp(r'[^0-9+]'), '');

    final local = normalized.startsWith('+60')
        ? '0${normalized.substring(3)}'
        : normalized;

    if (!RegExp(r'^0(?:1[0-9]{8,9}|[3-9][0-9]{7,8})$').hasMatch(local)) {
      return 'Enter a valid Malaysian phone number.';
    }

    return null;
  }

  String? _optional(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _editProfile() async {
    if (_saving || _editOpen || _account == null) return;
    if (_centre == null) {
      _message('Centre information is unavailable. Please reload your profile.');
      return;
    }
    _editOpen = true;

    final formKey = GlobalKey<FormState>();

    final centreNameController = TextEditingController(
      text: _str(_centre?['centre_name']),
    );

    final centrePhoneController = TextEditingController(
      text: _str(_centre?['phone_number']),
    );

    final addressController = TextEditingController(
      text: _str(_centre?['address']),
    );

    final descriptionController = TextEditingController(
      text: _str(_centre?['description']),
    );

    debugPrint('[PROVIDER.PROFILE][EDIT] Form opened');

    ModalRoute<dynamic>? sheetRoute;
    Map<String, String>? result;
    try {
    result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        sheetRoute = ModalRoute.of(sheetContext);
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: SafeArea(
            top: false,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 750),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6DDEB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'Edit Profile',
                        style: TextStyle(
                          color: AppStyles.navy,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Update your provider and centre information.',
                        style: TextStyle(fontSize: 13, color: AppStyles.grey),
                      ),

                      const SizedBox(height: 20),

                      if (_centre != null) ...[
                        const Text(
                          'Confinement Centre Details',
                          style: TextStyle(
                            color: AppStyles.navy,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 14),

                        _formField(
                          controller: centreNameController,
                          label: 'Centre Name',
                          validator: (value) {
                            final text = (value ?? '').trim();
                            if (text.length < 2) return 'Centre name is required.';
                            if (text.length > 80) return 'Maximum 80 characters.';
                            return null;
                          },
                        ),

                        const SizedBox(height: 14),

                        _formField(
                          controller: centrePhoneController,
                          label: 'Centre Phone Number',
                          keyboardType: TextInputType.phone,
                          validator: (value) {
                            if ((value ?? '').trim().isEmpty) {
                              return 'Centre phone is required.';
                            }
                            return _phoneValidator(value);
                          },
                        ),

                        const SizedBox(height: 14),

                        _formField(
                          controller: addressController,
                          label: 'Centre Address',
                          maxLines: 3,
                          validator: (value) {
                            return (value ?? '').trim().length < 8
                                ? 'Enter a complete address.'
                                : null;
                          },
                        ),

                        const SizedBox(height: 14),

                        _formField(
                          controller: descriptionController,
                          label: 'About the Centre',
                          maxLines: 4,
                        ),
                      ],

                      const SizedBox(height: 24),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(50),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppStyles.pink,
                                minimumSize: const Size.fromHeight(50),
                              ),
                              onPressed: () {
                                if (!formKey.currentState!.validate()) {
                                  return;
                                }

                                Navigator.pop(sheetContext, {
                                  'name': centreNameController.text.trim(),
                                  'centreName': centreNameController.text
                                      .trim(),
                                  'centrePhone': centrePhoneController.text
                                      .trim(),
                                  'address': addressController.text.trim(),
                                  'description': descriptionController.text
                                      .trim(),
                                });
                              },
                              child: const Text('Save Changes'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    // A popped route remains mounted during its reverse animation.
    // Wait until its overlay is removed before disposing form controllers.
    await sheetRoute?.completed;
    } finally {
      centreNameController.dispose();
      centrePhoneController.dispose();
      addressController.dispose();
      descriptionController.dispose();
      _editOpen = false;
    }

    final changes = result;
    if (changes == null || !mounted) return;

    setState(() => _saving = true);

    debugPrint('[PROVIDER.PROFILE][EDIT] Saving');

    try {
      final user = _db.auth.currentUser;

      if (user == null) {
        throw StateError('User session expired.');
      }

      final accountResult = await _db
          .from('user_accounts')
          .update({
            'full_name': changes['name'],
          })
          .eq('user_id', user.id)
          .select('user_id')
          .maybeSingle();

      if (accountResult == null) {
        throw StateError('Account update was not saved.');
      }

      if (_centre != null) {
        final centreId = _centre!['centre_id'];

        final centreResult = await _db
            .from('confinement_centres')
            .update({
              'centre_name': changes['centreName'],
              'phone_number': changes['centrePhone'],
              'address': changes['address'],
              'description': _optional(changes['description']),
            })
            .eq('centre_id', centreId)
            .eq('provider_user_id', user.id)
            .select('centre_id')
            .maybeSingle();

        if (centreResult == null) {
          throw StateError(
            'Centre changes were not saved. Check RLS permissions.',
          );
        }
      }

      debugPrint('[PROVIDER.PROFILE][EDIT] Success');

      if (!mounted) return;

      _message('Profile updated successfully.');
      await _loadProfile();
    } catch (error) {
      debugPrint('[PROVIDER.PROFILE][EDIT] Failed: ${error.runtimeType}');

      _message(
        'Unable to save all profile changes. '
        'Please check permissions and try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _formField({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLines == 1 ? 120 : 1000,
      style: const TextStyle(color: AppStyles.navy, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppStyles.grey),
        filled: true,
        fillColor: Colors.white,
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFE9E1EE)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppStyles.purple),
        ),
      ),
    );
  }

  Future<void> _changeAvatar() async {
    if (_uploadingAvatar || _saving) return;

    final user = _db.auth.currentUser;
    if (user == null) return;

    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
      );

      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();

      if (bytes.length > 5 * 1024 * 1024) {
        _message('Image must be smaller than 5 MB.');
        return;
      }

      final filename = picked.name.toLowerCase();

      final extension = filename.endsWith('.png')
          ? 'png'
          : filename.endsWith('.webp')
          ? 'webp'
          : 'jpg';

      final mime = extension == 'png'
          ? 'image/png'
          : extension == 'webp'
          ? 'image/webp'
          : 'image/jpeg';

      setState(() => _uploadingAvatar = true);

      debugPrint('[PROVIDER.PROFILE][AVATAR] Upload started');

      final storage = _db.storage.from('profile-avatars');

      // Unique object path avoids stale cached profile images.
      final key =
          '${user.id}/provider_${DateTime.now().millisecondsSinceEpoch}.$extension';

      await storage.uploadBinary(
        key,
        bytes,
        fileOptions: FileOptions(
          upsert: false,
          contentType: mime,
          cacheControl: '3600',
        ),
      );

      final avatarUrl = storage.getPublicUrl(key);

      final saved = await _db
          .from('user_accounts')
          .update({'avatar_url': avatarUrl})
          .eq('user_id', user.id)
          .select('avatar_url')
          .maybeSingle();

      if (saved == null) {
        throw StateError('Avatar URL was not saved.');
      }

      debugPrint('[PROVIDER.PROFILE][AVATAR] Success');

      if (!mounted) return;

      _message('Profile photo updated.');
      await _loadProfile();
    } catch (error) {
      debugPrint('[PROVIDER.PROFILE][AVATAR] Failed: ${error.runtimeType}');

      _message('Photo upload failed. Please check Storage permissions.');
    } finally {
      if (mounted) {
        setState(() => _uploadingAvatar = false);
      }
    }
  }

  Future<void> _changeCentreCover() async {
    if (_uploadingCover || _centre == null || _saving) return;
    final user = _db.auth.currentUser;
    final centreId = _centre?['centre_id'];
    if (user == null || centreId == null) return;
    setState(() => _uploadingCover = true);
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      final file = picked.name.toLowerCase();
      final extension = file.endsWith('.png') ? 'png' : file.endsWith('.webp') ? 'webp' : (file.endsWith('.jpg') || file.endsWith('.jpeg')) ? 'jpg' : '';
      if (extension.isEmpty || bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        _message('Choose a JPG, PNG or WEBP photo up to 5 MB.');
        return;
      }
      final mime = extension == 'png' ? 'image/png' : extension == 'webp' ? 'image/webp' : 'image/jpeg';
      final storage = _db.storage.from('confinement-covers');
      final key = '$centreId/${user.id}/cover_${DateTime.now().microsecondsSinceEpoch}.$extension';
      await storage.uploadBinary(key, bytes, fileOptions: FileOptions(upsert: false, contentType: mime));
      final saved = await _db.from('confinement_centres').update({'cover_url': storage.getPublicUrl(key)}).eq('centre_id', centreId).eq('provider_user_id', user.id).select('centre_id').maybeSingle();
      if (saved == null) throw StateError('Cover update failed');
      if (!mounted) return;
      debugPrint('[PROVIDER.PROFILE] event=centre_cover_saved');
      _message('Centre cover updated.');
      await _loadProfile();
    } catch (error) {
      debugPrint('[PROVIDER.PROFILE] event=centre_cover_failed type=${error.runtimeType}');
      _message('Unable to upload the centre cover.');
    } finally {
      if (mounted) setState(() => _uploadingCover = false);
    }
  }

  Future<void> _logout() async {
    if (_signingOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Log Out',
              style: TextStyle(color: AppStyles.pink),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _signingOut = true);

    debugPrint('[PROVIDER.PROFILE][AUTH] Logging out');

    try {
      await _db.auth.signOut();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (error) {
      debugPrint(
        '[PROVIDER.PROFILE][AUTH] Logout failed: ${error.runtimeType}',
      );

      _message('Unable to log out. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _signingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppStyles.pink,
          onRefresh: _loadProfile,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            child: _buildContent(),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const SizedBox(
        height: 500,
        child: Center(child: CircularProgressIndicator(color: AppStyles.pink)),
      );
    }

    if (_error != null) {
      return Column(
        children: [
          _topBar(),
          const SizedBox(height: 90),
          const Icon(Icons.error_outline, size: 54, color: AppStyles.pink),
          const SizedBox(height: 16),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppStyles.navy),
          ),
          const SizedBox(height: 14),
          TextButton.icon(
            onPressed: _loadProfile,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      );
    }

    return Column(
      children: [
        _topBar(),

        const SizedBox(height: 8),

        // Full-width wave header: no horizontal padding.
        _profileHero(),

        const SizedBox(height: 24),

        _pageSection(
          title: 'Profile Settings',
          children: [
            _settingTile(
              icon: Icons.edit_note_rounded,
              title: 'Edit profile information',
              subtitle: 'Update account and centre details',
              onTap: _saving ? null : _editProfile,
            ),
            if (_centre != null) ...[
              _divider(),
              _settingTile(
                icon: Icons.image_outlined,
                title: 'Centre cover photo',
                subtitle: _uploadingCover ? 'Uploading...' : 'Upload a public centre photo for customers',
                onTap: _uploadingCover || _saving ? null : _changeCentreCover,
              ),
            ],
            _divider(),
            _settingTile(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: 'Notification preferences',
              onTap: () {
                _message('Notification settings are not connected yet.');
              },
            ),
          ],
        ),

        const SizedBox(height: 18),

        _pageSection(
          title: 'Contact & Policy',
          children: [
            _settingTile(
              icon: Icons.contact_mail_outlined,
              title: 'Contact Us',
              subtitle: 'Reach the MomEase support team',
              onTap: () {
                _message('Support email: momease921@gmail.com');
              },
            ),
            _divider(),
            _settingTile(
              icon: Icons.lock_outline_rounded,
              title: 'Terms & Privacy Policy',
              subtitle: 'Review terms and privacy details',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TermsPrivacyScreen()),
                );
              },
            ),
          ],
        ),

        const SizedBox(height: 20),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _signingOut ? null : _logout,
                icon: _signingOut
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.logout_rounded),
                label: Text(_signingOut ? 'Logging Out...' : 'Log Out'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppStyles.pink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 35),
      ],
    );
  }

  Widget _topBar() {
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          const SizedBox(width: 10),
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppStyles.navy,
              size: 22,
            ),
            tooltip: 'Back',
          ),
          const Expanded(
            child: Text(
              'Profile',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppStyles.navy,
              ),
            ),
          ),
          const SizedBox(width: 58),
        ],
      ),
    );
  }

  Widget _profileHero() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 228,
          child: Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                bottom: 34,
                child: ClipPath(
                  clipper: _WaveHeaderClipper(),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFFFCE8F3),
                          Color(0xFFF1EEFF),
                          Color(0xFFEAF8FF),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: AnimatedBuilder(
                      animation: _animation,
                      builder: (context, child) {
                        final t = _animation.value * math.pi * 2;

                        return Stack(
                          children: [
                            _orb(
                              size: 115,
                              top: 5 + math.sin(t) * 9,
                              left: 8 + math.cos(t) * 10,
                              colors: const [
                                Color(0x77FF5C9F),
                                Color(0x00FF5C9F),
                              ],
                            ),
                            _orb(
                              size: 112,
                              top: 10 + math.cos(t) * 8,
                              right: 6 + math.sin(t) * 10,
                              colors: const [
                                Color(0x778E6BE8),
                                Color(0x008E6BE8),
                              ],
                            ),
                            _orb(
                              size: 100,
                              bottom: math.sin(t * 1.3) * 7,
                              left: 70 + math.cos(t) * 8,
                              colors: const [
                                Color(0x6677D7FF),
                                Color(0x0077D7FF),
                              ],
                            ),
                            _orb(
                              size: 100,
                              bottom: math.cos(t * 1.2) * 7,
                              right: 55 + math.sin(t) * 8,
                              colors: const [
                                Color(0x66FFC85F),
                                Color(0x00FFC85F),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),

              Positioned(
                top: 90,
                child: SizedBox(
                  width: 120,
                  height: 120,
                  child: Stack(
                    children: [
                      Center(child: _avatar()),

                      // Small pencil on avatar bottom-right.
                      Positioned(
                        right: 1,
                        bottom: 1,
                        child: Material(
                          color: Colors.white,
                          elevation: 3,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _uploadingAvatar ? null : _changeAvatar,
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: Center(
                                child: _uploadingAvatar
                                    ? const SizedBox(
                                        width: 17,
                                        height: 17,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppStyles.pink,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.edit_rounded,
                                        size: 18,
                                        color: AppStyles.navy,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 5),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            _displayName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppStyles.navy,
            ),
          ),
        ),

        const SizedBox(height: 8),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            _contactLine,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppStyles.grey),
          ),
        ),

        const SizedBox(height: 9),

        const Text(
          'Confinement Provider',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppStyles.grey,
          ),
        ),

        const SizedBox(height: 17),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFFE8D9EA)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.badge_outlined, color: AppStyles.pink, size: 18),
              SizedBox(width: 8),
              Text(
                'Provider Account',
                style: TextStyle(
                  color: AppStyles.navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _avatar() {
    final url = _str(_account?['avatar_url']);

    return Container(
      width: 108,
      height: 108,
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            AppStyles.pink,
            AppStyles.purple,
            Color(0xFF77D7FF),
            Color(0xFFFFC85F),
          ],
        ),
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: url.isNotEmpty
              ? Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => _avatarFallback(),
                )
              : _avatarFallback(),
        ),
      ),
    );
  }

  Widget _avatarFallback() {
    return Container(
      alignment: Alignment.center,
      color: const Color(0xFFF9F4FF),
      child: Text(
        _initials,
        style: const TextStyle(
          color: AppStyles.navy,
          fontSize: 28,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _orb({
    required double size,
    required List<Color> colors,
    double? top,
    double? right,
    double? bottom,
    double? left,
  }) {
    return Positioned(
      top: top,
      right: right,
      bottom: bottom,
      left: left,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: colors),
          ),
        ),
      ),
    );
  }

  Widget _pageSection({required String title, required List<Widget> children}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFF0E8F8)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppStyles.navy,
                  ),
                ),
                const SizedBox(height: 12),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider() {
    return const Divider(height: 1, color: Color(0xFFF0E8F8));
  }

  Widget _settingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2F8),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: AppStyles.navy, size: 23),
            ),

            const SizedBox(width: 13),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppStyles.navy,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppStyles.grey,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            const Icon(
              Icons.chevron_right_rounded,
              color: AppStyles.grey,
              size: 23,
            ),
          ],
        ),
      ),
    );
  }
}

class _WaveHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.77)
      ..quadraticBezierTo(
        size.width * 0.52,
        size.height * 1.07,
        0,
        size.height * 0.75,
      )
      ..close();

    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) {
    return false;
  }
}
