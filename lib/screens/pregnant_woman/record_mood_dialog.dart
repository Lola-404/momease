import 'package:material_ui/material_ui.dart';
import '../../services/pregnancy_mood_service.dart';

/// Returns true only after a mood record is stored successfully.
class RecordMoodDialog extends StatefulWidget {
  const RecordMoodDialog({super.key});

  static Future<bool?> show(BuildContext context) => showDialog<bool>(
        context: context,
        barrierDismissible: true,
        barrierColor: Colors.black.withValues(alpha: .45),
        builder: (_) => const RecordMoodDialog(),
      );

  @override
  State<RecordMoodDialog> createState() => _RecordMoodDialogState();
}

class _RecordMoodDialogState extends State<RecordMoodDialog> {
  PregnancyMood? _selected = PregnancyMood.good;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_selected == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await PregnancyMoodService().recordMood(_selected!);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Unable to save your mood. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 21, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  const SizedBox(width: double.infinity, height: 26),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton(
                      onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded, size: 20,
                          color: Color(0xFF77717C)),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 26),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              const Text('How are you feeling today?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                      color: Color(0xFF24212C))),
              const SizedBox(height: 7),
              const Text('Select your mood for today.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF77717C))),
              const SizedBox(height: 17),
              Row(
                children: [
                  _moodTile(PregnancyMood.good, 'Good', '😊',
                      const Color(0xFFE7F5E9), const Color(0xFF52B768)),
                  const SizedBox(width: 8),
                  _moodTile(PregnancyMood.neutral, 'Neutral', '😐',
                      const Color(0xFFF9F3E5), const Color(0xFFD8AF32)),
                  const SizedBox(width: 8),
                  _moodTile(PregnancyMood.low, 'Low', '😢',
                      const Color(0xFFEAF2FD), const Color(0xFF79AEEB)),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 11)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 43,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFFD90083), Color(0xFFEA008D),
                    ]),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: TextButton(
                    onPressed: _saving || _selected == null ? null : _save,
                    child: _saving
                        ? const SizedBox(height: 19, width: 19,
                            child: CircularProgressIndicator(strokeWidth: 2,
                                color: Colors.white))
                        : Text('Save Mood',
                            style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12,
                              color: _selected == null
                                  ? Colors.white70 : Colors.white,
                            )),
                  ),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _moodTile(PregnancyMood mood, String label, String emoji,
      Color background, Color accent) {
    final selected = _selected == mood;
    return Expanded(
      child: InkWell(
        onTap: _saving ? null : () => setState(() => _selected = mood),
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 87,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? accent : Colors.transparent,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 27)),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600,
                color: Color(0xFF302B33),
              )),
            ],
          ),
        ),
      ),
    );
  }
}
