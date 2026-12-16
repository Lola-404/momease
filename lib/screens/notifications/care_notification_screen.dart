import '../pregnant_woman/medication_reminder_screen.dart';
import '../confinement/bookings_screen.dart';
import '../confinement/booking_requests_screen.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../services/care_notification_service.dart';
import '../../services/sos_push_service.dart';
import '../../services/teleconsultation/teleconsultation_service.dart';
import '../../widgets/snackbar.dart';
import '../teleconsultation/teleconsultation_screen.dart';

const _navy = Color(0xFF19264B);
const _pink = Color(0xFFD91C78);

class CareNotificationScreen extends StatefulWidget {
  const CareNotificationScreen({super.key, this.initialId});
  final String? initialId;

  @override
  State<CareNotificationScreen> createState() => _CareNotificationScreenState();
}

class _CareNotificationScreenState extends State<CareNotificationScreen> {
  final api = CareNotificationService();

  List<CareNotice> _items = [];
  List<String> _failed = [];
  bool _loading = true;
  bool _busy = false;
  bool _unreadOnly = false;
  String? _error;
  int _limit = 100;
  Timer? _timer;
  bool _fetching = false;
  bool _reloadRequested = false;
  int _revision = 0;
  late final String? _uid;

  @override
  void initState() {
    super.initState();
    _uid = api.db.auth.currentUser?.id;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final id = widget.initialId;
      if (id == null || !mounted) return;
      try {
        final notice = await api.byId(id);
        if (!mounted) return;
        if (notice != null) {
          await _open(notice);
        } else {
          MomEaseSnackBar.showInfo(
            context,
            message: 'This notification is no longer available.',
          );
        }
      } catch (_) {
        if (mounted) {
          MomEaseSnackBar.showError(
            context,
            message: 'Unable to open notification.',
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || api.db.auth.currentUser?.id != _uid) return;
    if (_fetching) {
      _reloadRequested = true;
      return;
    }

    _fetching = true;
    final revision = _revision;
    try {
      final result = await api.load(limit: _limit);
      if (mounted && api.db.auth.currentUser?.id == _uid && revision == _revision) {
        setState(() {
          _items = result.items;
          _failed = result.failedSources;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Unable to load notifications. Please retry.';
        });
      }
    } finally {
      _fetching = false;
      if (_reloadRequested || revision != _revision) {
        _reloadRequested = false;
        unawaited(_load());
      }
    }
  }

  Future<void> _markAll() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await api.markAll();
      if (!mounted || api.db.auth.currentUser?.id != _uid) return;
      setState(() {
        _revision++;
        _items = _items.map((n) => n.markedRead()).toList();
      });
      await _load();
    } catch (_) {
      if (mounted) {
        MomEaseSnackBar.showError(
          context,
          message: 'Unable to mark all notifications as read.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(CareNotice n) async {
    if (_busy || api.db.auth.currentUser?.id != _uid) return;
    setState(() => _busy = true);
    try {
      await api.markRead(n);
      if (!mounted || api.db.auth.currentUser?.id != _uid) return;
      setState(() {
        _revision++;
        _items = _items.map((e) => e.key == n.key ? e.markedRead() : e).toList();
      });

      if (n.source == 'medication') {
        if(n.type == 'medication_due') {
          final notice = await api.db.from('medication_notifications').select('reminder_id').eq('id',n.id).single();
          final row = await api.db.from('medication_reminders').select().eq('id',notice['reminder_id']).maybeSingle();
          if(!mounted)return;
          if(row!=null && row['status']!='Taken'){await showMedicationIntake(context,row);return;}
        }
        if(!mounted)return;
        await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:Colors.white,title:Text(n.title,style:const TextStyle(fontWeight:FontWeight.bold)),content:Text(n.body),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));
      } else if (n.source == 'symptom') {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            scrollable: true,
            titlePadding: const EdgeInsets.fromLTRB(22, 24, 22, 0),
            contentPadding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
            actionsPadding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE4F0),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.warning_amber_rounded, color: _pink, size: 27),
                ),
                const SizedBox(height: 14),
                Text(_title(n), style: const TextStyle(
                  color: _navy, fontSize: 20, fontWeight: FontWeight.w800, height: 1.25,
                )),
                const SizedBox(height: 8),
                Text(CareNotificationService.displayTime(n.createdAt),
                  style: const TextStyle(color: Color(0xFF7A7380), fontSize: 12)),
              ],
            ),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(height: 1, color: Color(0xFFE7E1EA)),
                const SizedBox(height: 16),
                ..._symptomDetails(n),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _pink,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        );
      } else if(n.confinementBookingId != null){
        final provider=await api.db.rpc('conf_provider_centre_id');
        if(!mounted)return;
        await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>provider!=null?ConfinementBookingsScreen(openRequests:true,requestId:n.confinementRequestId):BookingRequestsScreen(bookingId:n.confinementBookingId,requestId:n.confinementRequestId,initialType:n.type=='confinement_early'?'early':n.type=='confinement_late'?'late':null)));
      } else if (n.sosId != null) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => SosInboxScreen(eventId: n.sosId)),
        );
      } else if (n.bookingId != null) {
        final tele = TeleconsultationService();
        final role = await tele.role();
        final rows = await tele.bookings();
        final matches = rows.where((b) => int.tryParse(b['id'].toString()) == n.bookingId).toList();
        if (!mounted || api.db.auth.currentUser?.id != _uid) return;
        if (matches.length != 1) {
          MomEaseSnackBar.showInfo(
            context,
            message: 'Appointment details are no longer available.',
          );
        } else {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TeleconsultationDetailScreen(
                booking: matches.single,
                role: role,
                onChange: () async {},
              ),
            ),
          );
        }
      } else if (n.source == 'tele') {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const TeleconsultationScreen()),
        );
      }
    } catch (e) {
      debugPrint('[CareInbox] event=open_failed type=${e.runtimeType}');
      if (mounted) {
        MomEaseSnackBar.showError(
          context,
          message: 'Unable to open notification. Please retry.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  String _group(DateTime time) {
    final now = CareNotificationService.malaysiaTime(DateTime.now());
    final date = CareNotificationService.malaysiaTime(time);
    final days = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(date.year, date.month, date.day))
        .inDays;
    return days == 0 ? 'Today' : days == 1 ? 'Yesterday' : 'Earlier';
  }

  IconData _icon(CareNotice n) {
    if(n.source=='medication')return Icons.medication_outlined;
    if (n.type == 'symptom_pattern') return Icons.warning_amber_rounded;
    if (n.sosId != null || n.type == 'sos') return Icons.warning_amber_rounded;
    if (n.type == 'doctor_instructions') return Icons.assignment_outlined;
    if (n.type == 'pregnancy_stage') return Icons.pregnant_woman_rounded;
    if (n.type.contains('appointment') || n.source == 'tele') return Icons.calendar_month_outlined;
    return Icons.notifications_none_rounded;
  }

  Color _color(CareNotice n) {
    if (n.type == 'symptom_pattern') return _pink;
    if (n.sosId != null || n.type == 'sos') return const Color(0xFFC93448);
    if (n.type == 'doctor_instructions') return const Color(0xFF4679C4);
    if (n.type == 'pregnancy_stage') return const Color(0xFF8C59B3);
    if (n.type.contains('appointment') || n.source == 'tele') return _pink;
    return _pink;
  }

  String _title(CareNotice n) {
    if (n.sosId != null || n.type == 'sos') return 'Emergency SOS';
    if (n.type == 'doctor_instructions') return 'Doctor Instructions';
    if (n.type == 'pregnancy_stage') return 'Pregnancy Update';
    if (n.type == 'appointment_reminder') return 'Prenatal Appointment';
    return n.title.trim().isEmpty ? 'Notification' : n.title.trim();
  }

  // Extract only facts explicitly present in the existing server message.
  RegExpMatch? _durationPattern(CareNotice n) => RegExp(
    r'^(\d+|one|two|three|four|five|six|seven|eight|nine|ten) recent (mild|moderate|severe) (.+?) episodes have increasing recorded durations\.',
    caseSensitive: false,
  ).firstMatch(n.body.trim());

  String _capitalise(String value) => value.isEmpty
      ? value : value[0].toUpperCase() + value.substring(1);

  Widget _detailRow(String label, String value, {bool emphasis = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: const TextStyle(
            color: Color(0xFF77717E), fontSize: 13,
          ))),
          const SizedBox(width: 10),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: TextStyle(
            color: emphasis ? const Color(0xFFC43C42) : _navy,
            fontSize: 14, fontWeight: FontWeight.w700,
          ))),
        ],
      ),
    );
  }

  List<Widget> _symptomDetails(CareNotice n) {
    final match = _durationPattern(n);
    if (match == null) {
      // Unknown rule or older message: retain its original advice and facts.
      return [Text(n.body, style: const TextStyle(color: _navy, fontSize: 14, height: 1.5))];
    }
    const counts = {'one':'1','two':'2','three':'3','four':'4','five':'5',
      'six':'6','seven':'7','eight':'8','nine':'9','ten':'10'};
    final rawCount = match.group(1)!.toLowerCase();
    final count = counts[rawCount] ?? rawCount;
    final severity = match.group(2)!;
    final symptom = match.group(3)!;
    return [
      _detailRow('Symptom', symptom),
      _detailRow('Severity', _capitalise(severity.toLowerCase()), emphasis: severity.toLowerCase() == 'severe'),
      _detailRow('Occurrences', '$count recent episodes'),
      _detailRow('Duration trend', 'Increasing', emphasis: true),
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF0F5),
          borderRadius: BorderRadius.circular(12)),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recommended Action', style: TextStyle(color: _pink, fontWeight: FontWeight.w800, fontSize: 13)),
            SizedBox(height: 5),
            Text('Contact your doctor promptly. Do not wait for another alert.',
              style: TextStyle(color: _navy, fontSize: 13, height: 1.4)),
          ],
        ),
      ),
      const SizedBox(height: 10),
      const Text('This alert is not a medical diagnosis.', style: TextStyle(color: Color(0xFF77717E), fontSize: 12)),
      if (n.body.trim().substring(match.end).trim() != 'This is a pattern reminder, not a diagnosis. Please seek medical advice; do not wait for another alert.') ...[
        const SizedBox(height: 8),
        Text(n.body.trim().substring(match.end).trim(), style: const TextStyle(color: _navy, fontSize: 13)),
      ],
    ];
  }

  String _shortBody(CareNotice n) {
    if (n.source == 'symptom') {
      final match = _durationPattern(n);
      if (match != null) {
        return '${_capitalise(match.group(2)!.toLowerCase())} ${match.group(3)!.toLowerCase()} are lasting longer.';
      }
      return 'Symptom pattern detected. Tap for details.';
    }
    if (n.sosId != null || n.type == 'sos') {
      return 'Your linked family member needs help.';
    }
    if (n.type == 'doctor_instructions') {
      return 'Tap to view the latest advice.';
    }
    if (n.type == 'pregnancy_stage') {
      final week = RegExp(r'Week\s+(\d+)', caseSensitive: false).firstMatch(n.body)?.group(1);
      final trimester = RegExp(r'(First|Second|Third)\s+Trimester', caseSensitive: false)
          .firstMatch(n.body)
          ?.group(1);
      if (week != null && trimester != null) {
        return 'Week $week · $trimester Trimester';
      }
      return 'Tap to view pregnancy stage update.';
    }
    if (n.type == 'appointment_reminder' || n.source == 'tele') {
      final start = n.appointmentStart;
      if (start != null) {
        final t = CareNotificationService.malaysiaTime(start);
        final now = CareNotificationService.malaysiaTime(DateTime.now());
        final today = DateTime(now.year, now.month, now.day);
        final target = DateTime(t.year, t.month, t.day);
        final diff = target.difference(today).inDays;
        final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
        final minute = t.minute.toString().padLeft(2, '0');
        final meridiem = t.hour < 12 ? 'AM' : 'PM';
        final when = diff == 0
            ? 'Today'
            : diff == 1
                ? 'Tomorrow'
                : '${t.day}/${t.month}/${t.year}';
        return '$when · $hour:$minute $meridiem';
      }
      return 'Tap to view appointment details.';
    }

    final text = n.body.replaceAll('\n', ' ').trim();
    if (text.isEmpty) return 'Open to view details.';
    if (text.length <= 48) return text;
    return '${text.substring(0, 45).trimRight()}...';
  }

  Widget _filterButton({required String label, required bool selected, required VoidCallback onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFCE2F0) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFFF5D2E4) : const Color(0xFFD9D1DA),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _pink : _navy,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(CareNotice n) {
    final color = _color(n);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: n.read ? Colors.white : const Color(0xFFFFF3F8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: n.read ? const Color(0xFFE7E1EA) : const Color(0xFFF4D6E5),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _busy ? null : () => _open(n),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: .10),
                  ),
                  child: Icon(_icon(n), color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              _title(n),
                              style: const TextStyle(
                                color: _navy,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (!n.read)
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(left: 8, top: 4),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE53D55),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _shortBody(n),
                        maxLines: n.source == 'symptom' ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF5C5662),
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        CareNotificationService.displayTime(n.createdAt),
                        style: const TextStyle(
                          color: Color(0xFF7A7380),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (n.hasDetails)
                  const Padding(
                    padding: EdgeInsets.only(left: 6, top: 10),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF968F9D),
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_uid == null || api.db.auth.currentUser?.id != _uid) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }

    final visible = _items.where((n) => !_unreadOnly || !n.read).toList();
    final unread = _items.where((n) => !n.read).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _navy,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 30),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Notifications',
          style: TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _pink))
          : SafeArea(
              child: RefreshIndicator(
                color: _pink,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$unread unread notification${unread == 1 ? '' : 's'}',
                            style: const TextStyle(
                              color: Color(0xFF77717E),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _busy || unread == 0 ? null : _markAll,
                          child: const Text(
                            'Mark all as read',
                            style: TextStyle(
                              color: _pink,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _filterButton(
                          label: 'All',
                          selected: !_unreadOnly,
                          onTap: () => setState(() => _unreadOnly = false),
                        ),
                        const SizedBox(width: 12),
                        _filterButton(
                          label: 'Unread',
                          selected: _unreadOnly,
                          onTap: () => setState(() => _unreadOnly = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (_error != null || _failed.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F3),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFF4CCD6)),
                        ),
                        child: const Text(
                          'Some notifications could not be loaded. Pull down to retry.',
                          style: TextStyle(
                            color: Color(0xFF9B3349),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (visible.isEmpty && _error == null && _failed.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 80),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.notifications_none_rounded,
                              size: 56,
                              color: Color(0xFFC3B3C8),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _unreadOnly ? 'You’re all caught up.' : 'No notifications yet.',
                              style: const TextStyle(
                                color: _navy,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    for (final group in ['Today', 'Yesterday', 'Earlier'])
                      if (visible.any((n) => _group(n.createdAt) == group)) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10, top: 4),
                          child: Text(
                            group,
                            style: const TextStyle(
                              color: _navy,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        for (final n in visible.where((n) => _group(n.createdAt) == group)) _tile(n),
                        const SizedBox(height: 6),
                      ],
                    if (_items.length >= _limit && _limit < 1000)
                      Center(
                        child: TextButton(
                          onPressed: () {
                            _limit = (_limit + 100).clamp(100, 1000).toInt();
                            _load();
                          },
                          child: const Text('Load older notifications'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
