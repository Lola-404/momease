import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/care_notification_service.dart';
import '../screens/notifications/care_notification_screen.dart';

/// Shows the latest authorized pattern notice, never an inferred medical diagnosis.
class SymptomPatternCard extends StatefulWidget {
  const SymptomPatternCard({super.key});
  @override
  State<SymptomPatternCard> createState() => _SymptomPatternCardState();
}

class _SymptomPatternCardState extends State<SymptomPatternCard> with WidgetsBindingObserver {
  final _db = Supabase.instance.client;
  Timer? _timer;
  StreamSubscription<AuthState>? _auth;
  CareNotice? _notice;
  bool _loading = false;
  int _generation = 0;
  String? _owner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CareNotificationService.changes.addListener(_refresh);
    _auth = _db.auth.onAuthStateChange.listen((_) {
      if (_owner != _db.auth.currentUser?.id) {
        _generation++;
        _loading = false;
        if (mounted) setState(() => _notice = null);
      }
      _refresh();
    });
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _refresh());
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
    if (state == AppLifecycleState.paused) {
      _generation++;
      _loading = false;
      if (mounted) setState(() => _notice = null);
    }
  }

  Future<void> _refresh() async {
    if (!mounted || _loading) return;
    final uid = _db.auth.currentUser?.id;
    _owner = uid;
    if (uid == null) {
      setState(() => _notice = null);
      return;
    }
    final generation = ++_generation;
    _loading = true;
    try {
      final rows = await _db.rpc('symptom_pattern_inbox', params: {'p_limit': 1})
          .timeout(const Duration(seconds: 10)) as List;
      CareNotice? next;
      if (rows.isNotEmpty) {
        final item = CareNotice.fromRow('symptom', Map<String, dynamic>.from(rows.first as Map));
        if (DateTime.now().difference(item.createdAt) <= const Duration(hours: 72)) next = item;
      }
      if (mounted && generation == _generation && _db.auth.currentUser?.id == uid) {
        setState(() => _notice = next);
      }
    } catch (_) {
      // Fail closed: never retain a potentially revoked alert after a failed refresh.
      if (mounted && generation == _generation) setState(() => _notice = null);
    } finally {
      if (generation == _generation) _loading = false;
    }
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    _auth?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    CareNotificationService.changes.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notice = _notice;
    if (notice == null || _owner != _db.auth.currentUser?.id) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7FB),
        border: Border.all(color: const Color(0xFFF2C8DC)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFCE4F0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFD91C78),
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Symptom Pattern Alert',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF17214A),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFCE4F0),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'NOTICE',
                  style: TextStyle(
                    color: Color(0xFFD91C78),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            notice.body,
            style: const TextStyle(
              color: Color(0xFF17214A),
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  CareNotificationService.displayTime(notice.createdAt),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF8B8793),
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFD91C78),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => CareNotificationScreen(initialId: notice.id),
                  ));
                  _refresh();
                },
                child: const Text(
                  'View Details',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
