import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'record_symptom.dart';
import 'health_insights_screen.dart';
import '../../services/care_notification_service.dart';

class SymptomsScreen extends StatefulWidget {
  const SymptomsScreen({super.key});

  @override
  State<SymptomsScreen> createState() => _SymptomsScreenState();
}

class _SymptomsScreenState extends State<SymptomsScreen> {
  static const _pink = Color(0xFFD91C78);
  static const _navy = Color(0xFF17214A);
  static const _grey = Color(0xFF8B8793);
  static const _palePink = Color(0xFFFFF7FB);
  static const _softPink = Color(0xFFF2C8DC);

  final _client = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _entries = [];
  bool _loading = true;
  String? _error;
  int _tab = 0;

  String _searchQuery = '';
  String _severityFilter = 'all';
  String _sortMode = 'newest';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Please log in again.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      debugPrint('[Symptoms] Loading saved symptom history.');
      final rows = await _client
          .from('momease_symptom_entries')
          .select('id, symptom_type_id, start_at, end_at, severity, momease_symptom_types(name)')
          .eq('user_id', user.id)
          .order('start_at', ascending: false);

      if (!mounted) return;
      setState(() {
        _entries = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
        _loading = false;
      });
      debugPrint('[Symptoms] History loaded: ${_entries.length} records.');
    } catch (e) {
      debugPrint('[Symptoms] Load failed: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load saved symptoms.';
        });
      }
    }
  }

  String _name(Map<String, dynamic> entry) {
    final relation = entry['momease_symptom_types'];
    return relation is Map
        ? (relation['name']?.toString() ?? 'Symptom')
        : 'Symptom';
  }

  DateTime? _start(Map<String, dynamic> entry) =>
      DateTime.tryParse(entry['start_at']?.toString() ?? '')?.toLocal();

  DateTime? _end(Map<String, dynamic> entry) =>
      DateTime.tryParse(entry['end_at']?.toString() ?? '')?.toLocal();

  String _when(DateTime? date) {
    if (date == null) return 'Not available';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hh = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final mm = date.minute.toString().padLeft(2, '0');
    final ampm = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day} ${months[date.month - 1]} ${date.year} · $hh:$mm $ampm';
  }

  String _severity(Map<String, dynamic> entry) =>
      (entry['severity'] ?? 'mild').toString().toLowerCase();

  int _severityRank(String severity) => switch (severity) {
    'severe' => 3,
    'moderate' => 2,
    _ => 1,
  };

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
    if (text.contains('sleep') || text.contains('fatigue')) {
      return Icons.bedtime_outlined;
    }
    if (text.contains('leg') || text.contains('cramp')) {
      return Icons.monitor_heart_outlined;
    }
    return Icons.monitor_heart_outlined;
  }

  List<Map<String, dynamic>> get _visibleEntries {
    final query = _searchQuery.trim().toLowerCase();

    final result = _entries.where((entry) {
      final name = _name(entry).toLowerCase();
      final severity = _severity(entry);
      final matchesQuery = query.isEmpty ||
          name.contains(query) ||
          severity.contains(query);
      final matchesSeverity =
          _severityFilter == 'all' || severity == _severityFilter;
      return matchesQuery && matchesSeverity;
    }).toList();

    switch (_sortMode) {
      case 'oldest':
        result.sort((a, b) {
          final aDate = _start(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = _start(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
          return aDate.compareTo(bDate);
        });
        break;
      case 'severity':
        result.sort((a, b) {
          final rank = _severityRank(_severity(b)).compareTo(
            _severityRank(_severity(a)),
          );
          if (rank != 0) return rank;
          final aDate = _start(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = _start(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
        break;
      case 'az':
        result.sort((a, b) => _name(a).toLowerCase().compareTo(
              _name(b).toLowerCase(),
            ));
        break;
      case 'newest':
      default:
        result.sort((a, b) {
          final aDate = _start(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = _start(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
        break;
    }
    return result;
  }

  String get _sortLabel => switch (_sortMode) {
    'oldest' => 'Oldest first',
    'severity' => 'Severity: High to low',
    'az' => 'Symptom: A–Z',
    _ => 'Newest first',
  };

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

  Future<void> _edit(Map<String, dynamic> entry) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RecordSymptomScreen(entry: entry),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Symptom record updated successfully.')),
      );
      await _load();
    }
  }

  Future<void> _delete(Map<String, dynamic> entry) async {
    final symptomName = _name(entry);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text(
          'Delete symptom record?',
          style: TextStyle(
            color: _navy,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Delete this $symptomName record? This action cannot be undone.',
          style: const TextStyle(color: _grey, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: _grey, fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: Color(0xFFD6455D),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final user = _client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in again.')),
      );
      return;
    }

    try {
      final deletedRows = await _client
          .from('momease_symptom_entries')
          .delete()
          .eq('id', entry['id'])
          .eq('user_id', user.id)
          .select('id');

      if (deletedRows.isEmpty) {
        throw StateError('No symptom record was deleted.');
      }

      CareNotificationService.refresh();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Symptom record deleted.')),
        );
      }
    } catch (error) {
      debugPrint('[Symptoms] Delete failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete this symptom record. Please try again.'),
          ),
        );
      }
    }
  }

  void _details(Map<String, dynamic> entry) {
    final start = _start(entry);
    final end = _end(entry);
    final severity = _severity(entry);
    final color = _severityColor(severity);

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (sheetContext) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5DDE5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCE4F0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        _symptomIcon(_name(entry)),
                        color: _pink,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name(entry),
                            style: const TextStyle(
                              color: _navy,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'SYMPTOM RECORD',
                            style: TextStyle(
                              color: _grey,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        severity.toUpperCase(),
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: _palePink,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFF5E5EE)),
                  ),
                  child: Column(
                    children: [
                      _detailRow(
                        icon: Icons.play_circle_outline_rounded,
                        label: 'STARTED',
                        value: _when(start),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Divider(
                          height: 1,
                          color: const Color(0xFFEFE3EA),
                        ),
                      ),
                      _detailRow(
                        icon: end == null
                            ? Icons.hourglass_top_rounded
                            : Icons.check_circle_outline_rounded,
                        label: end == null ? 'STATUS' : 'ENDED',
                        value: end == null ? 'Still ongoing' : _when(end),
                        valueColor: end == null
                            ? const Color(0xFF25A66A)
                            : _navy,
                      ),
                      if (start != null && end != null) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          child: Divider(
                            height: 1,
                            color: const Color(0xFFEFE3EA),
                          ),
                        ),
                        _detailRow(
                          icon: Icons.timelapse_rounded,
                          label: 'DURATION',
                          value: _duration(start, end),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _edit(entry);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _pink,
                          side: const BorderSide(color: _softPink),
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _delete(entry);
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 17),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFD6455D),
                          side: const BorderSide(color: Color(0xFFF2C7CE)),
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text(
                      'Close',
                      style: TextStyle(
                        color: _grey,
                        fontWeight: FontWeight.w700,
                      ),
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

  Widget _detailRow({
    required IconData icon,
    required String label,
    required String value,
    Color valueColor = _navy,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _pink, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: _grey,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _duration(DateTime start, DateTime end) {
    final minutes = end.difference(start).inMinutes;
    if (minutes < 0) return 'Not available';
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    if (remainingMinutes == 0) return '$hours hr';
    return '$hours hr $remainingMinutes min';
  }

  Widget _searchAndSort() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 8),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search symptom or severity',
              hintStyle: const TextStyle(color: _grey, fontSize: 12),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: _pink,
                size: 21,
              ),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: _grey,
                        size: 18,
                      ),
                    ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xFFF0E7ED)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: _pink, width: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 13),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('All', 'all'),
                const SizedBox(width: 8),
                _filterChip('Severe', 'severe'),
                const SizedBox(width: 8),
                _filterChip('Moderate', 'moderate'),
                const SizedBox(width: 8),
                _filterChip('Mild', 'mild'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Showing ${_visibleEntries.length} of ${_entries.length} records',
                  style: const TextStyle(
                    color: _grey,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Sort records',
                onSelected: (value) => setState(() => _sortMode = value),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'newest',
                    child: Text('Newest first'),
                  ),
                  PopupMenuItem(
                    value: 'oldest',
                    child: Text('Oldest first'),
                  ),
                  PopupMenuItem(
                    value: 'severity',
                    child: Text('Severity: High to low'),
                  ),
                  PopupMenuItem(
                    value: 'az',
                    child: Text('Symptom: A–Z'),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _palePink,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _softPink),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sort_rounded, color: _pink, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        _sortLabel,
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: _pink,
                        size: 17,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final selected = _severityFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _severityFilter = value),
      labelStyle: TextStyle(
        color: selected ? _pink : _grey,
        fontSize: 11,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
      selectedColor: const Color(0xFFFCE4F0),
      backgroundColor: Colors.white,
      side: BorderSide(
        color: selected ? _softPink : const Color(0xFFEDE7EC),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _history() {
    final visible = _visibleEntries;

    return Column(
      children: [
        if (_entries.isNotEmpty) _searchAndSort(),
        Expanded(
          child: _entries.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 70),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.favorite_border_rounded,
                          size: 48,
                          color: _pink,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No symptoms recorded yet',
                          style: TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Tap + to record your first symptom.',
                          style: TextStyle(color: _grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                )
              : visible.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.search_off_rounded,
                              size: 42,
                              color: _grey,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'No matching records',
                              style: TextStyle(
                                color: _navy,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'Try another keyword or clear the filters.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _grey, fontSize: 11),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _severityFilter = 'all';
                                });
                              },
                              child: const Text(
                                'Clear filters',
                                style: TextStyle(
                                  color: _pink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 7, 18, 100),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final entry = visible[index];
                        final severity = _severity(entry);
                        final color = _severityColor(severity);
                        final name = _name(entry);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 11),
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(17),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(17),
                              onTap: () => _details(entry),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 15,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(17),
                                  border: Border.all(
                                    color: const Color(0xFFF0E7ED),
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x06000000),
                                      blurRadius: 10,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: .12),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _symptomIcon(name),
                                        color: color,
                                        size: 23,
                                      ),
                                    ),
                                    const SizedBox(width: 13),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: _navy,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: color.withValues(
                                                    alpha: .11,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  severity[0].toUpperCase() +
                                                      severity.substring(1),
                                                  style: TextStyle(
                                                    color: color,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _when(_start(entry)),
                                            style: const TextStyle(
                                              color: _grey,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: _grey,
                                      size: 23,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _trend() {
    final counts = {'mild': 0, 'moderate': 0, 'severe': 0};
    for (final row in _entries) {
      final severity = row['severity']?.toString();
      if (counts.containsKey(severity)) {
        counts[severity!] = counts[severity]! + 1;
      }
    }
    final maxCount = counts.values.fold<int>(1, (max, n) => n > max ? n : max);

    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'Symptom Severity Trend',
          style: TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Based on your saved symptom records',
          style: TextStyle(color: _grey, fontSize: 12),
        ),
        const SizedBox(height: 22),
        if (_entries.isEmpty)
          const Text(
            'No data yet. Record a symptom to see the trend.',
            style: TextStyle(color: _grey),
          )
        else
          ...counts.entries.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.key[0].toUpperCase() + item.key.substring(1),
                        style: const TextStyle(
                          color: _navy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${item.value}',
                        style: const TextStyle(color: _grey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: item.value / maxCount,
                      minHeight: 13,
                      backgroundColor: const Color(0xFFF2EDF1),
                      color: _severityColor(item.key),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBFE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _pink,
            size: 20,
          ),
        ),
        title: const Text(
          'Symptoms',
          style: TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Row(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        if (i == 1) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const HealthInsightsScreen(),
                            ),
                          );
                        } else {
                          setState(() => _tab = 0);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _tab == i
                                  ? _pink
                                  : const Color(0xFFEDE8EF),
                              width: _tab == i ? 2 : 1,
                            ),
                          ),
                        ),
                        child: Text(
                          i == 0 ? 'Symptoms' : 'Trend',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _tab == i ? _pink : _grey,
                            fontWeight: _tab == i
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _pink))
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, style: const TextStyle(color: _grey)),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : _tab == 0
                        ? _history()
                        : _trend(),
          ),
        ],
      ),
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
