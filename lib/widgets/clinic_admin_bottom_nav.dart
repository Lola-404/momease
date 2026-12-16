import 'package:material_ui/material_ui.dart';

class ClinicAdminBottomNav extends StatelessWidget {
  const ClinicAdminBottomNav({
    super.key,
    required this.selectedIndex,
    this.onUsersTap,
    this.onServicesTap,
    this.onHomeTap,
    this.onPartnershipsTap,
    this.onReportsTap,
  });

  final int selectedIndex;

  final VoidCallback? onUsersTap;
  final VoidCallback? onServicesTap;
  final VoidCallback? onHomeTap;
  final VoidCallback? onPartnershipsTap;
  final VoidCallback? onReportsTap;

  static const Color _darkPink = Color(0xFFD91C78);
  static const Color _unselectedColor = Color(0xFF5C505A);
  static const Color _borderColor = Color(0xFFF0EDF0);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(
            color: _borderColor,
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
                  icon: Icons.people_outline_rounded,
                  label: 'Users',
                  onTap: onUsersTap,
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  index: 1,
                  icon: Icons.medical_services_outlined,
                  label: 'Services',
                  onTap: onServicesTap,
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  index: 2,
                  icon: Icons.home_rounded,
                  label: 'Home',
                  onTap: onHomeTap,
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  index: 3,
                  icon: Icons.handshake_outlined,
                  label: 'Partnerships',
                  onTap: onPartnershipsTap,
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  index: 4,
                  icon: Icons.bar_chart_rounded,
                  label: 'Reports',
                  onTap: onReportsTap,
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
    VoidCallback? onTap,
  }) {
    final bool selected = selectedIndex == index;

    return InkWell(
      onTap: () {
        debugPrint(
          '[ClinicAdminBottomNav] Navigation selected: $label',
        );

        onTap?.call();
      },
      child: SizedBox(
        height: double.infinity,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: selected ? 64 : 58,
            height: selected ? 44 : 48,
            padding: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: selected ? _darkPink : Colors.transparent,
              borderRadius: BorderRadius.circular(
                selected ? 10 : 0,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: _darkPink.withValues(alpha: 0.20),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: selected
                      ? Colors.white
                      : _unselectedColor,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: selected
                          ? Colors.white
                          : _unselectedColor,
                      fontSize: 8.2,
                      fontWeight: selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}