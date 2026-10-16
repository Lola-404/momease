import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/login_screen.dart';
import '../home/pregnant_home_screen.dart';
import 'package:momease/screens/pregnant_woman/premium_package_details.dart';
import 'package:momease/services/premium_service.dart';

class PregnantProfileScreen extends StatefulWidget {
  const PregnantProfileScreen({super.key, this.isPremium = false});
  // Only pass true after verifying Premium access from Supabase.
  final bool isPremium;
  @override
  State<PregnantProfileScreen> createState() => _PregnantProfileScreenState();
}

class _PregnantProfileScreenState extends State<PregnantProfileScreen> {
  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _purple = Color(0xFF9D63D8);
  static const Color _grey = Color(0xFF8B8793);
  static const Color _line = Color(0xFFF0EDF0);
  bool _loggingOut = false;
  bool _checkingPremium = true;
  bool _isPremium = false;

  User? get _user => Supabase.instance.client.auth.currentUser;
  @override
  void initState() {
    super.initState();
    _isPremium = widget.isPremium;
    _refreshPremiumStatus();
  }

  Future<void> _refreshPremiumStatus() async {
    if (!mounted) return;
    setState(() => _checkingPremium = true);
    try {
      debugPrint('[PregnantProfile] Checking Premium status from Supabase.');
      final bool active = await PremiumService.instance.isPremiumActive();
      if (!mounted) return;
      setState(() => _isPremium = active);
      debugPrint('[PregnantProfile] Premium active: $active');
    } catch (error, stackTrace) {
      debugPrint('[PregnantProfile] Premium status check failed: $error');
      debugPrintStack(
        label: '[PregnantProfile] Premium status stack trace',
        stackTrace: stackTrace,
      );
    } finally {
      if (mounted) setState(() => _checkingPremium = false);
    }
  }

  String get _displayName {
    final metadata = _user?.userMetadata ?? {};
    for (final key in ['full_name', 'display_name', 'name']) {
      final value = metadata[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    final email = _user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return 'MomEase Mama';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openPage(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  void _goHome() {
    debugPrint('[PregnantProfile] Navigating to Home');
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute(builder: (_) => const PregnantHomeScreen()),
    );
  }

  void _showPremium() {
    debugPrint('[PregnantProfile] Premium benefits opened');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _line,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFFD6A22C),
                    size: 42,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'MomEase Premium',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _navy,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Enjoy more care and convenience.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _grey, fontSize: 12, height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  _premiumDetailRow(
                    Icons.favorite_outline_rounded,
                    'Health Records',
                    'Access your health information.',
                  ),
                  const SizedBox(height: 14),
                  _premiumDetailRow(
                    Icons.people_outline_rounded,
                    'Linked Caregiver',
                    'Connect with your caregiver.',
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'More Premium benefits will be announced soon.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _grey, fontSize: 11, height: 1.4),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'RM 88',
                    style: TextStyle(
                      color: _pink,
                      fontSize: 35,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'ONE-TIME PAYMENT',
                    style: TextStyle(
                      color: _grey,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _openPremiumDetails();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _pink,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Upgrade to Premium',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _premiumDetailRow(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFCE4F0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: _pink, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(color: _grey, fontSize: 11, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log Out'),
          content: const Text('Are you sure you want to log out of MomEase?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Log Out', style: TextStyle(color: _pink)),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      debugPrint('[PregnantProfile] Logging out');
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (error) {
      debugPrint('[PregnantProfile] Logout failed: $error');
      _showMessage('Unable to log out. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _loggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontalPadding = (constraints.maxWidth * 0.05).clamp(
                    16.0,
                    22.0,
                  );
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      12,
                      horizontalPadding,
                      24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 28),
                            _buildIdentity(),
                            const SizedBox(height: 24),
                            _buildQuickLinks(),
                            const SizedBox(height: 26),
                            _buildSectionHeading(),
                            const SizedBox(height: 12),
                            _buildCaregiverCard(),
                            const SizedBox(height: 26),
                            if (_checkingPremium)
                              _buildPremiumChecking()
                            else if (_isPremium)
                              _buildPremiumActive()
                            else
                              _buildPremiumCard(),
                            const SizedBox(height: 26),
                            _buildSettings(),
                            const SizedBox(height: 22),
                            _buildLogoutButton(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // HEADER
  // ==========================================================
  Widget _buildHeader() {
    return Row(
      children: [
        IconButton(
          onPressed: _goHome,
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _navy,
            size: 20,
          ),
          tooltip: 'Back',
        ),
        const Expanded(
          child: Text(
            'My Profile',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _navy,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 48),
      ],
    );
  }

  // ==========================================================
  // USER INFORMATION
  // ==========================================================
  Widget _buildIdentity() {
    return Row(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: const BoxDecoration(
            color: Color(0xFFFCE4F0),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.person_rounded, color: _pink, size: 36),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _user?.email ?? 'No email available',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _grey,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // BOOKINGS AND HEALTH RECORDS
  // ==========================================================
  Widget _buildQuickLinks() {
    return Row(
      children: [
        Expanded(
          child: _buildQuickCard(
            title: 'My Bookings',
            icon: Icons.calendar_month_outlined,
            background: const Color(0xFFF7D9EC),
            foreground: _pink,
            locked: false,
            onTap: () {
              _showMessage('Bookings page is not connected yet.');
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildQuickCard(
            title: 'Health Records',
            icon: Icons.favorite_border_rounded,
            background: _isPremium
                ? const Color(0xFFF1E3FA)
                : const Color(0xFFE8E6E9),
            foreground: _isPremium ? _purple : const Color(0xFF97919B),
            locked: !_isPremium,
            onTap: () {
              if (!_isPremium) {
                _showPremium();
              } else {
                _showMessage('Health Records page is not connected yet.');
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuickCard({
    required String title,
    required IconData icon,
    required Color background,
    required Color foreground,
    required bool locked,
    required VoidCallback onTap,
  }) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 120,
          child: Stack(
            children: [
              if (locked)
                const Positioned(
                  top: 12,
                  right: 12,
                  child: Icon(
                    Icons.lock_rounded,
                    color: Color(0xFF89838D),
                    size: 18,
                  ),
                ),
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: foreground, size: 30),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: locked ? const Color(0xFF77717A) : _navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (locked) ...[
                      const SizedBox(height: 5),
                      const Text(
                        'PREMIUM ONLY',
                        style: TextStyle(
                          color: Color(0xFF89838D),
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // LINKED CAREGIVER
  // ==========================================================
  Widget _buildSectionHeading() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Linked Caregiver',
            style: TextStyle(
              color: Color(0xFF282228),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (!_isPremium)
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded, color: _grey, size: 14),
              SizedBox(width: 4),
              Text(
                'PREMIUM ONLY',
                style: TextStyle(
                  color: _grey,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildCaregiverCard() {
    return Material(
      color: _isPremium
          ? const Color(0xFFF8EDF5)
          : const Color(0xFFF0EEF1),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _isPremium
            ? () => _showMessage('Caregiver linking is not connected yet.')
            : _showPremium,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Colors.white,
                radius: 23,
                child: Icon(
                  Icons.people_outline_rounded,
                  color: _grey,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No Caregiver Linked',
                      style: TextStyle(
                        color: _isPremium
                            ? _navy
                            : const Color(0xFF77717A),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _isPremium
                          ? 'Tap to manage your caregiver'
                          : 'Upgrade to connect a caregiver',
                      style: const TextStyle(color: _grey, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Icon(
                _isPremium
                    ? Icons.chevron_right_rounded
                    : Icons.lock_outline_rounded,
                color: _grey,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // MOMEASE PREMIUM
  // ==========================================================
  Future<void> _openPremiumDetails() async {
    debugPrint('[PregnantProfile] Opening Premium Package Details');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const PremiumPackageDetailsScreen(),
      ),
    );
    if (!mounted) return;
    debugPrint('[PregnantProfile] Refreshing Premium status after return.');
    await _refreshPremiumStatus();
  }

  Widget _buildPremiumCard() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openPremiumDetails,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFE0EC), Color(0xFFF4DDF8), Color(0xFFE8D8FF)],
          ),
          boxShadow: [
            BoxShadow(
              color: _purple.withValues(alpha: 0.10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Premium header
            Row(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFFD6A22C),
                    size: 27,
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MomEase Premium',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'More care, more peace of mind',
                        style: TextStyle(
                          color: Color(0xFF725D75),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.auto_awesome_rounded, color: _pink, size: 22),
              ],
            ),
            const SizedBox(height: 18),
            // Price
            Align(
              alignment: Alignment.centerRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'RM ',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: '88',
                          style: TextStyle(
                            fontSize: 35,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    style: TextStyle(color: _pink, height: 1),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'ONE-TIME PAYMENT',
                    style: TextStyle(
                      color: Color(0xFF725D75),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // Upgrade button
            Container(
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF52E91), Color(0xFFB632E8)],
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: _openPremiumDetails,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Upgrade to Premium',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            // View details
            Center(
              child: TextButton(
                onPressed: _openPremiumDetails,
                child: const Text(
                  'View Premium Benefits',
                  style: TextStyle(
                    color: Color(0xFF725D75),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumChecking() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: _purple,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Checking MomEase Premium status...',
              style: TextStyle(
                color: _navy,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumActive() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF1E3FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.workspace_premium_rounded, color: _purple, size: 28),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'MomEase Premium Active',
              style: TextStyle(
                color: _navy,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Icon(Icons.check_circle_rounded, color: Color(0xFF3BB54A)),
        ],
      ),
    );
  }

  // ==========================================================
  // SETTINGS - NO GREY OUTER CONTAINER
  // ==========================================================
  Widget _buildSettings() {
    return Column(
      children: [
        _buildSettingTile(
          title: 'Personal Information',
          icon: Icons.person_outline_rounded,
          onTap: () {
            _openPage(
              _PersonalInfoPage(
                name: _displayName,
                email: _user?.email ?? 'Not available',
              ),
            );
          },
        ),
        _buildSettingTile(
          title: 'Account Security',
          icon: Icons.shield_outlined,
          onTap: () {
            _openPage(const _AccountSecurityPage());
          },
        ),
        _buildSettingTile(
          title: 'Notification Settings',
          icon: Icons.notifications_none_rounded,
          onTap: () {
            _openPage(const _NotificationSettingsPage());
          },
        ),
        _buildSettingTile(
          title: 'Help & Support',
          icon: Icons.help_outline_rounded,
          onTap: () {
            _openPage(const _HelpSupportPage());
          },
          last: true,
        ),
      ],
    );
  }

  Widget _buildSettingTile({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    bool last = false,
  }) {
    return Column(
      children: [
        Material(
          color: Colors.white,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 15),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: const Color(0xFFFCE4F0),
                    child: Icon(icon, color: _pink, size: 23),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _grey,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!last)
          const Divider(color: Color(0xFFF3F0F3), height: 1, thickness: 1),
      ],
    );
  }

  // ==========================================================
  // LOG OUT
  // ==========================================================
  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _loggingOut ? null : _logout,
        icon: _loggingOut
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.logout_rounded, size: 21),
        label: const Text(
          'Log Out',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFFCE4E4),
          foregroundColor: const Color(0xFFC53B4D),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // BOTTOM NAVIGATION
  // ==========================================================
  Widget _buildBottomNavigation() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFF2EFF2))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Row(
            children: [
              _buildNavItem(
                Icons.explore_outlined,
                'Explore',
                () => _showMessage('Explore page is not connected yet.'),
              ),
              _buildNavItem(
                Icons.chat_bubble_outline_rounded,
                'Chat',
                () => _showMessage('Chat page is not connected yet.'),
              ),
              _buildNavItem(Icons.home_rounded, 'Home', _goHome),
              _buildNavItem(
                Icons.calendar_month_outlined,
                'Appts',
                () => _showMessage('Appointments page is not connected yet.'),
              ),
              Expanded(
                child: Center(
                  child: Container(
                    width: 62,
                    height: 50,
                    decoration: BoxDecoration(
                      color: _pink,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: _pink.withValues(alpha: 0.20),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 23,
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Profile',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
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

  Widget _buildNavItem(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 23, color: const Color(0xFF5C505A)),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF5C505A),
                fontSize: 8,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// SHARED PROFILE SUBPAGE
// ============================================================
class _ProfileSubpage extends StatelessWidget {
  const _ProfileSubpage({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF17214A),
        elevation: 0,
        centerTitle: true,
        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// PERSONAL INFORMATION
// ============================================================
class _PersonalInfoPage extends StatelessWidget {
  const _PersonalInfoPage({required this.name, required this.email});
  final String name;
  final String email;
  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Personal Information',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _readOnlyField('Display Name', name),
          const SizedBox(height: 18),
          _readOnlyField('Email Address', email),
          const SizedBox(height: 22),
          const Text(
            'Information shown is from your signed-in account. '
            'Editing personal details will be available '
            'after the profile database is connected.',
            style: TextStyle(
              color: Color(0xFF8B8793),
              fontSize: 10,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _readOnlyField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF17214A),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFFF6F4F6),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(value, style: const TextStyle(fontSize: 11)),
        ),
      ],
    );
  }
}

// ============================================================
// ACCOUNT SECURITY
// ============================================================
class _AccountSecurityPage extends StatefulWidget {
  const _AccountSecurityPage();
  @override
  State<_AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<_AccountSecurityPage> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _saving = false;
  bool _obscure = true;
  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _updatePassword() async {
    final password = _password.text;
    if (password.length < 8) {
      _message('Use a password with at least 8 characters.');
      return;
    }
    if (password != _confirm.text) {
      _message('Passwords do not match.');
      return;
    }
    setState(() => _saving = true);
    try {
      debugPrint('[PregnantProfile] Requesting password update');
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: password),
      );
      if (!mounted) return;
      _password.clear();
      _confirm.clear();
      _message('Password updated successfully.');
    } catch (error) {
      debugPrint('[PregnantProfile] Password update failed: $error');
      _message('Unable to update password. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Account Security',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Change Password',
            style: TextStyle(
              color: Color(0xFF17214A),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'New Password',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscure = !_obscure);
                },
                icon: Icon(
                  _obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _confirm,
            obscureText: _obscure,
            decoration: const InputDecoration(
              labelText: 'Confirm New Password',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _updatePassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD91C78),
                foregroundColor: Colors.white,
              ),
              child: Text(
                _saving ? 'Updating...' : 'Update Password',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'For security, you may be asked to '
            'reauthenticate before changing your password.',
            style: TextStyle(
              color: Color(0xFF8B8793),
              fontSize: 10,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// NOTIFICATION SETTINGS
// ============================================================
class _NotificationSettingsPage extends StatefulWidget {
  const _NotificationSettingsPage();
  @override
  State<_NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<_NotificationSettingsPage> {
  bool _booking = true;
  bool _health = true;
  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Notification Settings',
      child: Column(
        children: [
          SwitchListTile(
            title: const Text(
              'Booking Reminders',
              style: TextStyle(fontSize: 13),
            ),
            subtitle: const Text('Local preview preference'),
            value: _booking,
            activeThumbColor: const Color(0xFFD91C78),
            onChanged: (value) {
              setState(() => _booking = value);
            },
          ),
          SwitchListTile(
            title: const Text(
              'Health Reminders',
              style: TextStyle(fontSize: 13),
            ),
            subtitle: const Text('Local preview preference'),
            value: _health,
            activeThumbColor: const Color(0xFFD91C78),
            onChanged: (value) {
              setState(() => _health = value);
            },
          ),
          const SizedBox(height: 18),
          const Text(
            'These switches are UI preferences only. '
            'They are not saved to Supabase or '
            'connected to push notifications yet.',
            style: TextStyle(
              color: Color(0xFF8B8793),
              fontSize: 10,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HELP & SUPPORT
// ============================================================
class _HelpSupportPage extends StatelessWidget {
  const _HelpSupportPage();
  @override
  Widget build(BuildContext context) {
    return _ProfileSubpage(
      title: 'Help & Support',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How can we help?',
            style: TextStyle(
              color: Color(0xFF17214A),
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'For account and technical issues, '
            'contact the MomEase support team '
            'using the official contact information '
            'provided by your project administrator.',
            style: TextStyle(fontSize: 11, height: 1.6),
          ),
          const SizedBox(height: 24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.copy_rounded, color: Color(0xFFD91C78)),
            title: const Text(
              'Copy your account email',
              style: TextStyle(fontSize: 12),
            ),
            onTap: () async {
              final email = Supabase.instance.client.auth.currentUser?.email;
              if (email == null) return;
              await Clipboard.setData(ClipboardData(text: email));
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Email copied')));
              }
            },
          ),
        ],
      ),
    );
  }
}
