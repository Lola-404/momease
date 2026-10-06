import 'package:flutter/material.dart';

class PregnantHomeScreen extends StatefulWidget {
  const PregnantHomeScreen({super.key});

  @override
  State<PregnantHomeScreen> createState() =>
      _PregnantHomeScreenState();
}

class _PregnantHomeScreenState extends State<PregnantHomeScreen> {
  int _selectedIndex = 2;

  // ===============================================================
  // COLORS
  // ===============================================================

  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFF52E91);
  static const Color _darkPink = Color(0xFFD91C78);
  static const Color _purple = Color(0xFF9D63D8);
  static const Color _grey = Color(0xFF8B8793);
  static const Color _lightGrey = Color(0xFFF6F4F6);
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
                        constraints:
                            const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            _buildHeader(),

                            const SizedBox(height: 13),

                            _buildDivider(),

                            const SizedBox(height: 13),

                            _buildSectionTitle(
                              'Pregnancy Overview',
                            ),

                            const SizedBox(height: 8),

                            _buildPregnancyOverview(),

                            const SizedBox(height: 18),

                            _buildSectionTitle(
                              'Health Overview',
                            ),

                            const SizedBox(height: 8),

                            _buildHealthOverview(),

                            const SizedBox(height: 18),

                            _buildUpcomingHeader(),

                            const SizedBox(height: 8),

                            _buildUpcomingCare(),

                            const SizedBox(height: 18),

                            _buildSectionTitle(
                              'Quick Access',
                            ),

                            const SizedBox(height: 8),

                            _buildQuickAccess(),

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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Good Morning, Mama',
                style: TextStyle(
                  color: Color(0xFF171717),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              SizedBox(height: 4),
              Text(
                '24 weeks + 3 days',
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

  Widget _buildProfileButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(50),
      onTap: () {},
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
  // PREGNANCY OVERVIEW
  // ===============================================================

  Widget _buildPregnancyOverview() {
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
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Stage',
                          style: TextStyle(
                            color: Color(0xFF7C6675),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          '24 weeks + 3 days',
                          style: TextStyle(
                            color: Color(0xFF352631),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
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
                      Icons.pregnant_woman_rounded,
                      color: Color(0xFFEBA7D0),
                      size: 21,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 13),

              const Row(
                children: [
                  Expanded(
                    child: Text(
                      'Progress',
                      style: TextStyle(
                        color: Color(0xFF765D6D),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    '60%',
                    style: TextStyle(
                      color: Color(0xFF40323B),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 5),

              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 5,
                  child: LinearProgressIndicator(
                    value: 0.60,
                    backgroundColor:
                        Colors.white.withValues(alpha: 0.92),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(
                      _darkPink,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              const Text(
                'Expected Delivery Date',
                style: TextStyle(
                  color: Color(0xFF7C6675),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 3),

              const Text(
                '12 December 2026',
                style: TextStyle(
                  color: Color(0xFF2C2229),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===============================================================
  // HEALTH OVERVIEW
  // ===============================================================

  Widget _buildHealthOverview() {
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
            SizedBox(
              width: cardWidth,
              child: _buildRiskCard(),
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

  Widget _buildRiskCard() {
    return Container(
      height: 104,
      padding: const EdgeInsets.fromLTRB(
        13,
        11,
        10,
        10,
      ),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(
          Radius.circular(12),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFE3FAF6),
            Color(0xFFD4F4F0),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 27,
            height: 27,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: const Icon(
              Icons.health_and_safety_outlined,
              color: Color(0xFF4CAF67),
              size: 15,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Risk Level',
            style: TextStyle(
              color: Color(0xFF65736E),
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
            ),
          ),

          const Spacer(),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: _green,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_rounded,
                  size: 9,
                  color: Colors.white,
                ),
                SizedBox(width: 3),
                Text(
                  'Normal',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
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
  // QUICK ACCESS
  // ===============================================================

  Widget _buildQuickAccess() {
    const List<_QuickAccessItem> items = [
      _QuickAccessItem(
        title: 'Record\nSymptom',
        icon: Icons.edit_note_rounded,
        background: Color(0xFFF1E3FA),
        iconColor: Color(0xFFC648A0),
      ),
      _QuickAccessItem(
        title: 'Record\nMood',
        icon: Icons.sentiment_satisfied_alt_rounded,
        background: Color(0xFFF0E0F9),
        iconColor: Color(0xFFC7469F),
      ),
      _QuickAccessItem(
        title: 'Join\nConsult',
        icon: Icons.videocam_outlined,
        background: Color(0xFFEBDDF7),
        iconColor: Color(0xFFB8429A),
      ),
      _QuickAccessItem(
        title: 'Emergency\nSOS',
        icon: Icons.emergency_rounded,
        background: Color(0xFFF9D6D2),
        iconColor: Color(0xFFE85B50),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const double spacing = 7;

        final double itemWidth =
            (constraints.maxWidth - (spacing * 3)) / 4;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(
            items.length,
            (index) {
              final item = items[index];

              return Padding(
                padding: EdgeInsets.only(
                  right: index == items.length - 1
                      ? 0
                      : spacing,
                ),
                child: SizedBox(
                  width: itemWidth,
                  child: _buildQuickAccessItem(item),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildQuickAccessItem(
    _QuickAccessItem item,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {},
      child: Container(
        height: 77,
        padding: const EdgeInsets.symmetric(
          horizontal: 3,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: item.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.9),
              ),
              child: Icon(
                item.icon,
                color: item.iconColor,
                size: 15,
              ),
            ),

            const SizedBox(height: 5),

            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF725D75),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w500,
                    height: 1.12,
                  ),
                ),
              ),
            ),
          ],
        ),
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
                  icon: Icons.explore_outlined,
                  label: 'Explore',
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
                    color:
                        _darkPink.withValues(alpha: 0.20),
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

// =================================================================
// QUICK ACCESS MODEL
// =================================================================

class _QuickAccessItem {
  final String title;
  final IconData icon;
  final Color background;
  final Color iconColor;

  const _QuickAccessItem({
    required this.title,
    required this.icon,
    required this.background,
    required this.iconColor,
  });
}