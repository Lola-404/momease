import 'package:material_ui/material_ui.dart';
import '../utils/app_styles.dart';

/// Shared read-only summary for physical and online appointment lists.
/// The caller owns navigation, authorization and booking actions.
class AppointmentSummaryCard extends StatelessWidget {
  const AppointmentSummaryCard({super.key, required this.name,
    required this.startAt, required this.subtitle, required this.status,
    required this.onTap, this.endAt});

  final String name;
  final Object? startAt;
  final Object? endAt;
  final String subtitle;
  final String status;
  final VoidCallback? onTap;

  static DateTime? _myt(Object? value) => value == null ? null :
      DateTime.tryParse(value.toString())?.toUtc().add(const Duration(hours: 8));
  static String _clock(DateTime d) => '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';

  @override
  Widget build(BuildContext context) {
    final start = _myt(startAt);
    final end = _myt(endAt);
    final date = start == null ? '—' : '${start.day}/${start.month}/${start.year}';
    final time = start == null ? '—' : end == null ? _clock(start) : '${_clock(start)} – ${_clock(end)}';
    final confirmed = status == 'confirmed';
    final completed = status == 'completed';
    final cancelled = status == 'cancelled';
    final fg = confirmed ? const Color(0xFF117A72) : completed ? const Color(0xFF8065A7) : cancelled ? const Color(0xFFB53950) : const Color(0xFF945018);
    final bg = confirmed ? const Color(0xFFD8F5F0) : completed ? const Color(0xFFE9DFF7) : cancelled ? const Color(0xFFFCE0E7) : const Color(0xFFFFF2E1);
    final label = status.isEmpty ? 'Unknown' : status.split('_').where((s) => s.isNotEmpty).map((s) => '${s[0].toUpperCase()}${s.substring(1)}').join(' ');
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(17), side: const BorderSide(color: Color(0xFFF7E5EF)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFFFFF7FB), shape: shape, clipBehavior: Clip.antiAlias,
        child: Semantics(button: onTap != null, hint: 'View appointment details',
          child: InkWell(onTap: onTap, customBorder: shape,
            child: Padding(padding: const EdgeInsets.all(15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.calendar_month_outlined, color: AppStyles.pink, size: 24),
                  const SizedBox(width: 8),
                  Expanded(child: Text(name, style: const TextStyle(color: AppStyles.navy, fontSize: 15, fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  Flexible(child: Align(alignment: Alignment.centerRight, child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                    child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
                  ))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(date, style: const TextStyle(color: Color(0xFF8065A7), fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(time, style: const TextStyle(color: AppStyles.navy, fontSize: 17, fontWeight: FontWeight.w800)),
                    if (subtitle.trim().isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(subtitle, style: const TextStyle(color: AppStyles.textGrey, fontSize: 13)),
                    ],
                  ])),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded, color: onTap == null ? AppStyles.textGrey : AppStyles.navy, size: 23),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
