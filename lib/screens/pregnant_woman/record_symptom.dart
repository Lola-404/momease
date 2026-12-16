import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/care_notification_service.dart';

class RecordSymptomScreen extends StatefulWidget {
  const RecordSymptomScreen({super.key, this.entry});

  /// Existing symptom row when this screen is opened in edit mode.
  final Map<String, dynamic>? entry;

  bool get isEditing => entry != null;

  @override
  State<RecordSymptomScreen> createState() => _RecordSymptomScreenState();
}

class _RecordSymptomScreenState extends State<RecordSymptomScreen> {
  static const _pink = Color(0xFFD91C78);
  static const _navy = Color(0xFF17214A);
  static const _grey = Color(0xFF8B8793);
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _types = [];
  int? _typeId;
  DateTime _start = DateTime.now();
  DateTime? _end;
  String _severity = 'mild';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadTypes();
  }

  Future<void> _loadTypes() async {
    try {
      debugPrint('[RecordSymptom] Loading symptom catalog.');
      final result = await _client
          .from('momease_symptom_types')
          .select('id, name')
          .eq('is_active', true)
          .order('name');
      final loadedTypes = (result as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();

      final entry = widget.entry;
      int? initialTypeId;
      if (entry != null) {
        final rawTypeId = entry['symptom_type_id'];
        initialTypeId = rawTypeId is int
            ? rawTypeId
            : int.tryParse(rawTypeId?.toString() ?? '');

        // Keep an existing historical type editable even if it is now inactive.
        if (initialTypeId != null &&
            !loadedTypes.any((type) => type['id'] == initialTypeId)) {
          final historicalType = await _client
              .from('momease_symptom_types')
              .select('id, name')
              .eq('id', initialTypeId)
              .maybeSingle();
          if (historicalType != null) {
            loadedTypes.add(Map<String, dynamic>.from(historicalType));
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _types = loadedTypes;
        if (entry != null) {
          _typeId = initialTypeId;
          _start = DateTime.tryParse(
                entry['start_at']?.toString() ?? '',
              )?.toLocal() ??
              _start;
          _end = DateTime.tryParse(
            entry['end_at']?.toString() ?? '',
          )?.toLocal();
          _severity = (entry['severity'] ?? 'mild').toString().toLowerCase();
        }
        _loading = false;
      });
    } catch (error) {
      debugPrint('[RecordSymptom] Catalog error: $error');
      if (!mounted) return;
      setState(() => _loading = false);
      _notify('Could not load symptoms. Please try again.');
    }
  }

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(today) ? today : initial,
      firstDate: DateTime(2000),
      lastDate: today,
      builder: (context, child) => Theme(
        data: Theme.of(
          context,
        ).copyWith(colorScheme: const ColorScheme.light(primary: _pink)),
        child: child!,
      ),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => Theme(
        data: Theme.of(
          context,
        ).copyWith(colorScheme: const ColorScheme.light(primary: _pink)),
        child: child!,
      ),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  String _timeLabel(DateTime date) =>
      TimeOfDay.fromDateTime(date).format(context);

  Future<void> _save() async {
    if (_saving) return;
    final user = _client.auth.currentUser;
    if (user == null) {
      _notify('Please log in again.');
      return;
    }
    if (_typeId == null) {
      _notify('Please select a symptom type.');
      return;
    }
    if (_start.isAfter(DateTime.now())) {
      _notify('Start time cannot be in the future.');
      return;
    }
    if (_end != null &&
        (_end!.isBefore(_start) || _end!.isAfter(DateTime.now()))) {
      _notify('End time must be after start time and not in the future.');
      return;
    }

    setState(() => _saving = true);
    try {
      final startAtUtc = _start.toUtc().toIso8601String();
      final existingEntry = widget.entry;
      final isEditing = existingEntry != null;
      final currentEntryId = existingEntry?['id'];

      // Only check duplicates when creating a record or changing its identity.
      // An unchanged legacy duplicate can still be edited (e.g. to correct severity).
      var identityChanged = !isEditing;
      if (existingEntry != null) {
        final rawOriginalTypeId = existingEntry['symptom_type_id'];
        final originalTypeId = rawOriginalTypeId is int
            ? rawOriginalTypeId
            : int.tryParse(rawOriginalTypeId?.toString() ?? '');
        final originalStart = DateTime.tryParse(
          existingEntry['start_at']?.toString() ?? '',
        );
        identityChanged = originalTypeId != _typeId ||
            originalStart == null ||
            !_start.toUtc().isAtSameMomentAs(originalStart.toUtc());
      }

      if (identityChanged) {
        debugPrint('[RecordSymptom] Checking for an existing symptom episode.');
        var duplicateQuery = _client
            .from('momease_symptom_entries')
            .select('id')
            .eq('user_id', user.id)
            .eq('symptom_type_id', _typeId!)
            .eq('start_at', startAtUtc);

        if (isEditing) {
          duplicateQuery = duplicateQuery.neq('id', currentEntryId);
        }

        final existingEntries = await duplicateQuery.limit(1);
        if (existingEntries.isNotEmpty) {
          _notify(
            'This symptom has already been recorded at the selected start time. '
            'Please choose a different start time.',
          );
          return;
        }
      }

      final values = {
        'user_id': user.id,
        'symptom_type_id': _typeId,
        'start_at': startAtUtc,
        'end_at': _end?.toUtc().toIso8601String(),
        'severity': _severity,
      };

      if (isEditing) {
        debugPrint('[RecordSymptom] Updating symptom entry.');
        final updated = await _client
            .from('momease_symptom_entries')
            .update(values)
            .eq('id', currentEntryId)
            .eq('user_id', user.id)
            .select('id')
            .maybeSingle();

        if (updated == null) {
          _notify('This symptom record could not be updated. Please try again.');
          return;
        }
      } else {
        debugPrint('[RecordSymptom] Saving symptom entry.');
        await _client.from('momease_symptom_entries').insert(values);
      }

      if (!mounted) return;
      debugPrint(
        isEditing ? '[RecordSymptom] Symptom updated.' : '[RecordSymptom] Symptom saved.',
      );
      CareNotificationService.refresh();
      Navigator.of(context).pop(true);
    } on PostgrestException catch (error) {
      debugPrint('[RecordSymptom] Save failed: $error');
      if (error.code == 'P0001' &&
          error.message.contains('MOMEASE_DUPLICATE_SYMPTOM_EPISODE')) {
        _notify(
          'This symptom has already been recorded at the selected start time. '
          'Please choose a different start time.',
        );
      } else {
        _notify(
          widget.isEditing
              ? 'Unable to update. Please check your connection.'
              : 'Unable to save. Please check your connection.',
        );
      }
    } catch (error) {
      debugPrint('[RecordSymptom] Save failed: $error');
      _notify(
        widget.isEditing
            ? 'Unable to update. Please check your connection.'
            : 'Unable to save. Please check your connection.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _section(String title, String hint, Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFF2EDF1)),
      boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 10)],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 6),
        Text(hint, style: const TextStyle(color: _grey, fontSize: 11)),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );

  Widget _dateRow(
    DateTime? value, {
    required VoidCallback onTap,
    bool optional = false,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(11),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9FC),
        border: Border.all(color: const Color(0xFFF0E4EB)),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month_outlined, color: _pink, size: 19),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value == null ? 'Select date' : _dateLabel(value),
              style: const TextStyle(fontSize: 12, color: _navy),
            ),
          ),
          const Icon(Icons.access_time_rounded, color: _pink, size: 18),
          const SizedBox(width: 6),
          Text(
            value == null ? 'Select time' : _timeLabel(value),
            style: const TextStyle(fontSize: 12, color: _navy),
          ),
          if (optional && value != null)
            IconButton(
              tooltip: 'Clear end time',
              onPressed: () => setState(() => _end = null),
              icon: const Icon(Icons.close_rounded, size: 18, color: _grey),
            ),
        ],
      ),
    ),
  );

  Widget _severityButton(String key, String title, IconData icon, Color color) {
    final selected = _severity == key;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _severity = key),
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 17),
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected ? .14 : .055),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? color : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 29),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Icon(
                Icons.circle,
                size: 7,
                color: selected ? color : Colors.transparent,
              ),
            ],
          ),
        ),
      ),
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
        title: Text(
          widget.isEditing ? 'Edit Symptom' : 'Record Symptom',
          style: const TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Text(
                    widget.isEditing
                        ? 'Update the details of this symptom record.'
                        : 'Please provide the details of the symptom you are experiencing.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _grey, fontSize: 11),
                  ),
                  const SizedBox(height: 20),
                  _section(
                    'Symptom Type',
                    'Select the symptom you are experiencing.',
                    _loading
                        ? const Center(
                            child: CircularProgressIndicator(color: _pink),
                          )
                        : DropdownButtonFormField<int>(
                            initialValue: _typeId,
                            isExpanded: true,
                            hint: const Text('Choose from common symptoms'),
                            items: _types
                                .map(
                                  (row) => DropdownMenuItem<int>(
                                    value: row['id'] as int,
                                    child: Text(
                                      row['name'].toString(),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _typeId = value),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(
                                Icons.list_alt_rounded,
                                color: _pink,
                              ),
                              filled: true,
                              fillColor: const Color(0xFFFFF4FA),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 13),
                  _section(
                    'Start Time',
                    'When did the symptom start?',
                    _dateRow(
                      _start,
                      onTap: () async {
                        final chosen = await _pickDateTime(_start);
                        if (chosen != null && mounted) {
                          setState(() => _start = chosen);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 13),
                  _section(
                    'End Time (Optional)',
                    'When did the symptom end?',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _dateRow(
                          _end,
                          optional: true,
                          onTap: () async {
                            final chosen = await _pickDateTime(_end ?? _start);
                            if (chosen != null && mounted) {
                              setState(() => _end = chosen);
                            }
                          },
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Leave blank if the symptom is still ongoing.',
                          style: TextStyle(color: _grey, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 13),
                  _section(
                    'Severity Level',
                    'How severe is the symptom?',
                    Row(
                      children: [
                        _severityButton(
                          'mild',
                          'Mild',
                          Icons.sentiment_satisfied_alt_rounded,
                          const Color(0xFF25B76C),
                        ),
                        const SizedBox(width: 9),
                        _severityButton(
                          'moderate',
                          'Moderate',
                          Icons.sentiment_neutral_rounded,
                          const Color(0xFFF1A600),
                        ),
                        const SizedBox(width: 9),
                        _severityButton(
                          'severe',
                          'Severe',
                          Icons.sentiment_very_dissatisfied_rounded,
                          const Color(0xFFE83F59),
                        ),
                      ],
                    ),
                  ),
                  if (_severity == 'severe') ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7FB),
                        border: Border.all(color: const Color(0xFFF2C8DC)),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            color: Color(0xFFD91C78),
                            size: 19,
                          ),
                          const SizedBox(width: 9),
                          const Expanded(
                            child: Text(
                              'Severe symptoms may need urgent medical attention. Contact a healthcare professional promptly. If you have an emergency, seek emergency care now. Do not wait for a pattern alert.',
                              style: TextStyle(
                                color: Color(0xFF17214A),
                                fontSize: 12,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _loading || _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _pink,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _saving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          widget.isEditing ? 'Update Symptom' : 'Save Symptom',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
