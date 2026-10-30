import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'record_symptom.dart';

class SymptomsScreen extends StatefulWidget {
  const SymptomsScreen({super.key});

  @override
  State<SymptomsScreen> createState() => _SymptomsScreenState();
}

class _SymptomsScreenState extends State<SymptomsScreen> {
  static const _pink = Color(0xFFD91C78);
  static const _navy = Color(0xFF17214A);
  static const _grey = Color(0xFF8B8793);
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _entries = [];
  bool _loading = true;
  String? _error;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      setState(() { _loading = false; _error = 'Please log in again.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      debugPrint('[Symptoms] Loading saved symptom history.');
      final rows = await _client.from('momease_symptom_entries')
          .select('id, start_at, end_at, severity, momease_symptom_types(name)')
          .eq('user_id', user.id)
          .order('start_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _entries = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _loading = false;
      });
      debugPrint('[Symptoms] History loaded: ${_entries.length} records.');
    } catch (e) {
      debugPrint('[Symptoms] Load failed: $e');
      if (mounted) setState(() { _loading = false; _error = 'Could not load saved symptoms.'; });
    }
  }

  String _name(Map<String, dynamic> entry) {
    final relation = entry['momease_symptom_types'];
    return relation is Map ? (relation['name']?.toString() ?? 'Symptom') : 'Symptom';
  }

  DateTime? _start(Map<String, dynamic> entry) =>
      DateTime.tryParse(entry['start_at']?.toString() ?? '')?.toLocal();

  String _when(DateTime? date) {
    if (date == null) return '';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final mm = date.minute.toString().padLeft(2, '0');
    final ampm = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day} ${months[date.month - 1]} ${date.year} · $hh:$mm $ampm';
  }

  Color _severityColor(String severity) => switch (severity) {
    'severe' => const Color(0xFFE83F59),
    'moderate' => const Color(0xFFF1A600),
    _ => const Color(0xFF25B76C),
  };

  IconData _symptomIcon(String name) {
    final text = name.toLowerCase();
    if (text.contains('head')) return Icons.psychology_alt_outlined;
    if (text.contains('back')) return Icons.accessibility_new_rounded;
    if (text.contains('nausea')) return Icons.sick_outlined;
    if (text.contains('sleep') || text.contains('fatigue')) return Icons.bedtime_outlined;
    return Icons.monitor_heart_outlined;
  }

  Future<void> _add() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const RecordSymptomScreen()),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Symptom saved successfully.')),
      );
      await _load();
    }
  }

  void _details(Map<String, dynamic> entry) {
    final end = DateTime.tryParse(entry['end_at']?.toString() ?? '')?.toLocal();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_name(entry), style: const TextStyle(color: _navy, fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 18),
              Text('Severity: ${(entry['severity'] ?? '').toString().toUpperCase()}'),
              const SizedBox(height: 12),
              Text('Started: ${_when(_start(entry))}'),
              const SizedBox(height: 12),
              Text(end == null ? 'Still ongoing' : 'Ended: ${_when(end)}'),
              const SizedBox(height: 12),
            ]),
      )),
    );
  }

  Widget _history() {
    if (_entries.isEmpty) return const Center(child: Padding(
      padding: EdgeInsets.only(top: 90),
      child: Column(children: [
        Icon(Icons.favorite_border, size: 48, color: Color(0xFFD91C78)),
        SizedBox(height: 12),
        Text('No symptoms recorded yet', style: TextStyle(color: _navy, fontWeight: FontWeight.w700)),
        SizedBox(height: 6),
        Text('Tap + to record your first symptom.', style: TextStyle(color: _grey)),
      ]),
    ));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 100),
      itemCount: _entries.length,
      itemBuilder: (context, index) {
        final entry = _entries[index];
        final severity = (entry['severity'] ?? 'mild').toString();
        final color = _severityColor(severity);
        final name = _name(entry);
        return Padding(
          padding: const EdgeInsets.only(bottom: 13),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => _details(entry),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: const Color(0xFFF2EDF1)),
                  boxShadow: const [BoxShadow(color: Color(0x07000000), blurRadius: 12, offset: Offset(0, 4))],
                ),
                child: Row(children: [
                  CircleAvatar(radius: 24, backgroundColor: color.withValues(alpha: .13),
                      child: Icon(_symptomIcon(name), color: color, size: 24)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(color: _navy, fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(severity[0].toUpperCase() + severity.substring(1),
                        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(_when(_start(entry)), style: const TextStyle(color: _grey, fontSize: 10)),
                  ])),
                  const Icon(Icons.chevron_right_rounded, color: _grey),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _trend() {
    final counts = {'mild': 0, 'moderate': 0, 'severe': 0};
    for (final row in _entries) {
      final severity = row['severity']?.toString();
      if (counts.containsKey(severity)) counts[severity!] = counts[severity]! + 1;
    }
    final maxCount = counts.values.fold<int>(1, (max, n) => n > max ? n : max);
    return ListView(padding: const EdgeInsets.all(22), children: [
      const Text('Symptom Severity Trend', style: TextStyle(color: _navy, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      const Text('Based on your saved symptom records', style: TextStyle(color: _grey, fontSize: 12)),
      const SizedBox(height: 22),
      if (_entries.isEmpty) const Text('No data yet. Record a symptom to see the trend.',
          style: TextStyle(color: _grey))
      else ...counts.entries.map((item) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(item.key[0].toUpperCase() + item.key.substring(1),
                style: const TextStyle(color: _navy, fontWeight: FontWeight.w600)),
            Text('${item.value}', style: const TextStyle(color: _grey)),
          ]),
          const SizedBox(height: 9),
          ClipRRect(borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: item.value / maxCount,
                minHeight: 13,
                backgroundColor: const Color(0xFFF2EDF1),
                color: _severityColor(item.key),
              )),
        ]),
      )),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBFE),
      appBar: AppBar(backgroundColor: Colors.white, centerTitle: true,
          leading: IconButton(onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _pink, size: 20)),
          title: const Text('Symptoms', style: TextStyle(color: _navy, fontSize: 18, fontWeight: FontWeight.w800))),
      body: Column(children: [
        Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Row(children: [
              for (var i = 0; i < 2; i++) Expanded(child: InkWell(
                onTap: () => setState(() => _tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: _tab == i ? _pink : const Color(0xFFEDE8EF), width: _tab == i ? 2 : 1)),
                  ),
                  child: Text(i == 0 ? 'Symptoms' : 'Trend', textAlign: TextAlign.center,
                      style: TextStyle(color: _tab == i ? _pink : _grey, fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w400)),
                ),
              )),
            ])),
        Expanded(child: _loading
            ? const Center(child: CircularProgressIndicator(color: _pink))
            : _error != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, style: const TextStyle(color: _grey)),
          TextButton(onPressed: _load, child: const Text('Retry')),
        ]))
            : _tab == 0 ? _history() : _trend()),
      ]),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Record a symptom',
        onPressed: _add,
        backgroundColor: Colors.white,
        foregroundColor: _pink,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 30),
      ),
    );
  }
}
