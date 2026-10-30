import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/login_screen.dart';
import '../caregiver/chat_room.dart' as caregiver_chat;

class CaregiverHomeScreen extends StatefulWidget {
  const CaregiverHomeScreen({super.key});

  @override
  State<CaregiverHomeScreen> createState() =>
      _CaregiverHomeScreenState();
}

class _CaregiverHomeScreenState extends State<CaregiverHomeScreen> {
  int _selectedIndex = 2;
  bool _isLoggingOut = false;

  // ===============================================================
  // COLORS
  // ===============================================================

  static const Color _pink = Color(0xFFF52E91);
  static const Color _darkPink = Color(0xFFD91C78);
  static const Color _green = Color(0xFF3BB54A);

  // ===============================================================
  // BUILD
  // ===============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double screenWidth = constraints.maxWidth;

            final double horizontalPadding =
            (screenWidth * 0.05).clamp(16.0, 22.0);

            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      12,
                      horizontalPadding,
                      18,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(),

                            const SizedBox(height: 13),

                            _buildDivider(),

                            const SizedBox(height: 13),

                            _buildSectionTitle(
                              'Maternal Health Overview',
                            ),

                            const SizedBox(height: 8),

                            _buildMaternalHealthOverview(),

                            const SizedBox(height: 18),

                            _buildSectionTitle(
                              'Shared Health',
                            ),

                            const SizedBox(height: 8),

                            _buildSharedHealth(),

                            const SizedBox(height: 18),

                            _buildUpcomingHeader(),

                            const SizedBox(height: 8),

                            _buildUpcomingCare(),

                            const SizedBox(height: 18),

                            _buildSectionTitle(
                              'Recent Alerts',
                            ),

                            const SizedBox(height: 8),

                            _buildRecentAlerts(),

                            const SizedBox(height: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                _buildBottomNavigation(),
              ],
            );
          },
        ),
      ),
    );
  }

  // ===============================================================
  // HEADER
  // ===============================================================

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Good Morning, Alex',
                style: TextStyle(
                  color: Color(0xFF171717),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Supporting Sarah ♥',
                style: TextStyle(
                  color: Color(0xFF6F6A72),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 10),

        _buildNotificationButton(),

        const SizedBox(width: 13),

        _buildProfileButton(),
      ],
    );
  }

  Widget _buildNotificationButton() {
    return SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        padding: EdgeInsets.zero,
        splashRadius: 20,
        onPressed: () {},
        icon: const Icon(
          Icons.notifications_none_rounded,
          color: _darkPink,
          size: 23,
        ),
      ),
    );
  }

  // Profile menu: keep the existing circular profile icon.
  Widget _buildProfileButton() {
    return PopupMenuButton<String>(
      tooltip: 'Profile options',
      enabled: !_isLoggingOut,
      onSelected: (value) {
        if (value == 'logout') {
          _confirmLogout();
        }
      },
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      itemBuilder: (context) => const [
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.logout_rounded, color: _darkPink, size: 19),
              SizedBox(width: 10),
              Text('Log Out'),
            ],
          ),
        ),
      ],
      child: Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: _darkPink,
        ),
        child: const Icon(
          Icons.person_rounded,
          color: Colors.white,
          size: 19,
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    if (_isLoggingOut) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out of MomEase?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Log Out',
              style: TextStyle(color: _darkPink, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    debugPrint('[CaregiverHome] Logout requested.');

    try {
      await Supabase.instance.client.auth.signOut();
      debugPrint('[CaregiverHome] Logout successful.');
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
      );
    } catch (error) {
      debugPrint('[CaregiverHome] Logout failed: ${error.runtimeType}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not log out. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  Widget _buildDivider() {
    return Container(
      height: 1,
      color: const Color(0xFFF0EDF0),
    );
  }

  // ===============================================================
  // SECTION TITLE
  // ===============================================================

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Color(0xFF282228),
        fontSize: 15.5,
        fontWeight: FontWeight.w800,
        height: 1.1,
      ),
    );
  }

  // ===============================================================
  // MATERNAL HEALTH OVERVIEW
  // ===============================================================

  Widget _buildMaternalHealthOverview() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        16,
        14,
        16,
        15,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF7D9EC),
            Color(0xFFF5CDE6),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -30,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 1.5,
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            top: -10,
            child: Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 1.5,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Risk Level',
                          style: TextStyle(
                            color: Color(0xFF7C6675),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              color: _green,
                              size: 15,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Normal',
                              style: TextStyle(
                                color: Color(0xFF352631),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.health_and_safety_outlined,
                      color: Color(0xFFEBA7D0),
                      size: 19,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Container(
                height: 1,
                color: Colors.white.withValues(alpha: 0.55),
              ),

              const SizedBox(height: 12),

              const Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    color: Color(0xFF765D6D),
                    size: 13,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Last updated',
                    style: TextStyle(
                      color: Color(0xFF765D6D),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Spacer(),
                  Text(
                    'Today, 10:30 AM',
                    style: TextStyle(
                      color: Color(0xFF40323B),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===============================================================
  // SHARED HEALTH
  // ===============================================================

  Widget _buildSharedHealth() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const double gap = 9;

        final double cardWidth =
            (constraints.maxWidth - gap) / 2;

        return Wrap(
          spacing: gap,
          runSpacing: 9,
          children: [
            SizedBox(
              width: cardWidth,
              child: _buildHealthCard(
                icon: Icons.favorite_border_rounded,
                iconColor: const Color(0xFFE94492),
                iconBackground: Colors.white,
                background: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF4E6FB),
                    Color(0xFFEADDF8),
                  ],
                ),
                title: 'Heart Rate',
                value: '78',
                unit: 'bpm',
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildHealthCard(
                icon: Icons.nightlight_round,
                iconColor: const Color(0xFFE1448F),
                iconBackground: Colors.white,
                background: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF2E3FC),
                    Color(0xFFE7D9F6),
                  ],
                ),
                title: 'Sleep',
                value: '7h 32m',
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildHealthCard(
                icon: Icons.directions_walk_rounded,
                iconColor: const Color(0xFFDE5E92),
                iconBackground: Colors.white,
                background: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFE8F0FF),
                    Color(0xFFDCE7FA),
                  ],
                ),
                title: 'Activity',
                value: '4,230',
                unit: 'steps',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHealthCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBackground,
    required Gradient background,
    required String title,
    required String value,
    String? unit,
  }) {
    return Container(
      height: 104,
      padding: const EdgeInsets.fromLTRB(
        13,
        11,
        10,
        10,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: background,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 27,
            height: 27,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: iconBackground,
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 15,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF716773),
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
            ),
          ),

          const Spacer(),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF29242B),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Text(
                    unit,
                    style: const TextStyle(
                      color: Color(0xFF716773),
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ===============================================================
  // UPCOMING CARE
  // ===============================================================

  Widget _buildUpcomingHeader() {
    return Row(
      children: [
        Expanded(
          child: _buildSectionTitle('Upcoming Care'),
        ),
        GestureDetector(
          onTap: () {},
          child: const Text(
            'View All',
            style: TextStyle(
              color: _darkPink,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingCare() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFFFFFCE9),
            Color(0xFFFFF7D9),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFF7F0CB),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 35,
            height: 35,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calendar_month_outlined,
              color: _pink,
              size: 18,
            ),
          ),

          const SizedBox(width: 10),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Prenatal Appointment',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _darkPink,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Dr. Sarah Lee',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFD75C94),
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          const Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '25 Aug',
                style: TextStyle(
                  color: _darkPink,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '10:00 AM',
                style: TextStyle(
                  color: _pink,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===============================================================
  // RECENT ALERTS
  // ===============================================================

  Widget _buildRecentAlerts() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFFF7F2FC),
            Color(0xFFFDF5FA),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFF0E4F1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 35,
            height: 35,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: _darkPink,
              size: 18,
            ),
          ),

          const SizedBox(width: 10),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No new health alerts',
                  style: TextStyle(
                    color: Color(0xFF3A3038),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'You will be notified when there are important updates.',
                  style: TextStyle(
                    color: Color(0xFF7A7078),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===============================================================
  // BOTTOM NAVIGATION
  // ===============================================================

  Widget _buildBottomNavigation() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(
            color: Color(0xFFF2EFF2),
            width: 1,
          ),
        ),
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
          height: 65,
          child: Row(
            children: [
              Expanded(
                child: _buildNavItem(
                  index: 0,
                  icon: Icons.favorite_border_rounded,
                  label: 'Care',
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  index: 1,
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Chat',
                ),
              ),
              Expanded(
                child: _buildHomeNavItem(),
              ),
              Expanded(
                child: _buildNavItem(
                  index: 3,
                  icon: Icons.calendar_month_outlined,
                  label: 'Appts',
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  index: 4,
                  icon: Icons.person_outline_rounded,
                  label: 'Profile',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected = _selectedIndex == index;

    return InkWell(
      onTap: () {
        if (index == 1) {
          debugPrint('[CaregiverHome] Opening Chat Room.');
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const caregiver_chat.ChatRoom(),
            ),
          );
          return;
        }

        setState(() {
          _selectedIndex = index;
        });
      },
      child: SizedBox(
        height: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 19,
              color: selected
                  ? _darkPink
                  : const Color(0xFF5C505A),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: selected
                    ? _darkPink
                    : const Color(0xFF5C505A),
                fontSize: 8.5,
                fontWeight: selected
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeNavItem() {
    return InkWell(
      onTap: () {
        setState(() {
          _selectedIndex = 2;
        });
      },
      child: SizedBox(
        height: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 51,
              height: 42,
              decoration: BoxDecoration(
                color: _darkPink,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: _darkPink.withValues(alpha: 0.20),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.home_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                  SizedBox(height: 1),
                  Text(
                    'Home',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
