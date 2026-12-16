import '../../services/iot_trained_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Experimental fitted-model screening or manual test. Not a diagnosis.
class ClinicalRiskAssessmentResult {
  final String riskLevel;
  final DateTime assessedAt;
  final bool isManualInput;

  const ClinicalRiskAssessmentResult(
    this.riskLevel,
    this.assessedAt, {
    this.isManualInput = false,
  });
}

class ClinicalRiskAssessmentScreen extends StatefulWidget {
  final double? heartRate;
  final String sleepDuration;
  final int? steps;
  final DateTime? heartMeasuredAt;
  final DateTime? sleepEndedAt;
  final DateTime? stepsReadAt;

  const ClinicalRiskAssessmentScreen({
    super.key,
    required this.heartRate,
    required this.sleepDuration,
    required this.steps,
    this.heartMeasuredAt,
    this.sleepEndedAt,
    this.stepsReadAt,
  });

  @override
  State<ClinicalRiskAssessmentScreen> createState() =>
      _ClinicalRiskAssessmentScreenState();
}

class _ClinicalRiskAssessmentScreenState
    extends State<ClinicalRiskAssessmentScreen> {
  static const _pink = Color(0xFFD91C78);
  static const _navy = Color(0xFF29263F);

  final _formKey = GlobalKey<FormState>();
  final _heartController = TextEditingController();
  final _sleepHoursController = TextEditingController();
  final _sleepMinutesController = TextEditingController();
  final _stepsController = TextEditingController();

  bool _manualInputMode = false;
  bool _sendingTest = false;
  String? _testDeliveryMessage;
  Future<void> _sendTest() async {
    if (_sendingTest || !_manualInputMode || _status != 'High Risk') return;
    setState(() => _sendingTest = true);
    try {
      final raw = await Supabase.instance.client.rpc('send_iot_high_risk_test').timeout(const Duration(seconds: 15));
      final response = Map<String, dynamic>.from(raw as Map);
      if (!mounted) return;
      final count = response['recipient_count'] as int? ?? 0;
      final devices = response['device_delivery_count'] as int? ?? 0;
      final motherNotified = response['mother_notified'] == true;
      final message = response['queued'] == true && motherNotified
          ? 'Test alert created for you and $count authorised caregiver(s). ${devices > 0 ? 'Push delivery pending.' : 'No active Android device registered for push.'}'
          : response['rate_limited'] == true
              ? 'A test alert was recently queued.'
              : 'Unable to confirm the test alert. Check notification backend.';
      setState(() => _testDeliveryMessage = message);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      debugPrint('[RiskTest] Request failed: ${error.runtimeType}');
      if (mounted) {
        const message = 'Unable to confirm test alert. Check connection and inbox before retrying.';
        setState(() => _testDeliveryMessage = message);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(message)));
      }
    } finally { if (mounted) setState(() => _sendingTest = false); }
  }

  String? _status;
  DateTime? _assessedAt;
  List<String> _findings = const [];

  @override
  void dispose() {
    _heartController.dispose();
    _sleepHoursController.dispose();
    _sleepMinutesController.dispose();
    _stepsController.dispose();
    super.dispose();
  }

  int? _parseSleep(String text) {
    final match = RegExp(r'^(\d+)h\s+(\d+)m$').firstMatch(text.trim());
    if (match == null) return null;
    final hours = int.tryParse(match.group(1)!);
    final minutes = int.tryParse(match.group(2)!);
    if (hours == null || minutes == null || minutes >= 60) return null;
    return hours * 60 + minutes;
  }

  bool _isRecent(DateTime? timestamp, Duration maxAge) {
    if (timestamp == null) return false;
    final age = DateTime.now().difference(timestamp);
    return !age.isNegative && age <= maxAge;
  }

  void _changeMode(bool manualInput) {
    setState(() {
      _manualInputMode = manualInput;
      _testDeliveryMessage = null;
      _status = null;
      _assessedAt = null;
      _findings = const [];
    });
    debugPrint('[HealthPattern] Input mode changed: ${manualInput ? 'manual' : 'live'}');
  }

  String? _validateWhole(String? value, int minimum, int maximum) {
    final number = int.tryParse((value ?? '').trim());
    if (number == null || number < minimum || number > maximum) {
      return 'Enter $minimum–$maximum';
    }
    return null;
  }

  String? _validateHeart(String? value) {
    final heart = double.tryParse((value ?? '').trim());
    if (heart == null || !heart.isFinite || heart < 30 || heart > 220) {
      return 'Enter 30–220 bpm';
    }
    return null;
  }

  Future<void> _analyze() async {
    if (_sendingTest) return;
    if (_manualInputMode) {
      if (!_formKey.currentState!.validate()) return;
      final heart = double.parse(_heartController.text.trim());
      final sleep = int.parse(_sleepHoursController.text.trim()) * 60 +
          int.parse(_sleepMinutesController.text.trim());
      final steps = int.parse(_stepsController.text.trim());
      if (sleep == 0 || sleep > 1440) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a sleep duration between 1 minute and 24 hours.')),
        );
        return;
      }

      final flags = IotTrainedModel.predict(heart, sleep, steps)!;
      final heartFlag = flags[0], sleepFlag = flags[1], stepsFlag = flags[2];
      final count = flags.where((flag) => flag).length;
      final status = IotTrainedModel.level(flags);

      final findings = <String>[
        'Heart Rate: ${heart.toStringAsFixed(0)} bpm — '
            '${heartFlag ? 'Unusual pattern' : 'No anomaly detected'}.',
        'Sleep Duration: ${sleep ~/ 60}h ${sleep % 60}m — '
            '${sleepFlag ? 'Unusual pattern' : 'No anomaly detected'}.',
        'Full-day Steps: $steps — '
            '${stepsFlag ? 'Unusual pattern' : 'No anomaly detected'}.',
        'Combined score: ${heartFlag ? 1 : 0} + ${sleepFlag ? 1 : 0} + ${stepsFlag ? 1 : 0} = $count '
            '($count of 3 unusual patterns).',
      ];
      debugPrint('[HealthPattern] Manual input screening calculated: status=$status');
      setState(() {
        _status = status;
        _testDeliveryMessage = null;
        _findings = findings;
        _assessedAt = DateTime.now();
      });
      if (status == 'High Risk') await _sendTest();
      return;
    }

    final flags = IotTrainedModel.predict(
      _isRecent(widget.heartMeasuredAt, const Duration(hours: 1)) ? widget.heartRate : null,
      _isRecent(widget.sleepEndedAt, const Duration(hours: 48)) ? _parseSleep(widget.sleepDuration) : null,
      _isRecent(widget.stepsReadAt, const Duration(minutes: 2)) ? widget.steps : null,
    );
    final status = IotTrainedModel.level(flags);
    final findings = <String>[
      if (flags == null) 'Recent heart rate, sleep and verified full-day steps are required.',
      if (flags != null) ...[
        'Heart rate: ${flags[0] ? 1 : 0}',
        'Sleep: ${flags[1] ? 1 : 0}',
        'Full-day steps: ${flags[2] ? 1 : 0}',
        'Combined score: ${flags.where((v) => v).length} of 3.',
      ],
      'Experimental statistical anomaly screening, not a clinical diagnosis.',
    ];
    setState(() {
      _status = status;
      _findings = findings;
      _assessedAt = DateTime.now();
    });
  }

  Color _statusColor(String? status) {
    if (status == 'High Risk') return const Color(0xFFD84A54);
    if (status == 'Moderate Risk' || status == 'Medium Risk' || status == 'Needs Attention') {
      return const Color(0xFFC17D21);
    }
    if (status == 'Normal') return const Color(0xFF27845C);
    return const Color(0xFF667482);
  }

  Widget _reading(String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 15),
        decoration: BoxDecoration(
          color: const Color(0xFFF9F5F9),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(children: [
          Icon(icon, color: _pink, size: 22),
          const SizedBox(height: 9),
          Text(title, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFF756B78))),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: _navy)),
          ),
        ]),
      ),
    );
  }

  Widget _numberField(String label, TextEditingController controller,
      {required String? Function(String?) validator, String? suffix}) {
    return TextFormField(
      controller: controller,
      enabled: !_sendingTest,
      onChanged: (_) {
        if (_status != null) {
          setState(() { _status = null; _assessedAt = null; _findings = const []; _testDeliveryMessage = null; });
        }
      },
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        filled: true,
        fillColor: const Color(0xFFF9F5F9),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _pink, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rate = widget.heartRate;
    final liveHeart = rate == null || !rate.isFinite || rate <= 0
        ? '--' : '${rate.toStringAsFixed(0)} bpm';
    final displayHeart = _manualInputMode && _heartController.text.isNotEmpty
        ? '${_heartController.text} bpm' : _manualInputMode ? '--' : liveHeart;
    final displaySleep = _manualInputMode && _sleepHoursController.text.isNotEmpty
        ? '${_sleepHoursController.text}h ${_sleepMinutesController.text.isEmpty ? '0' : _sleepMinutesController.text}m'
        : _manualInputMode ? '--' : widget.sleepDuration;
    final displaySteps = _manualInputMode
        ? (_stepsController.text.isEmpty ? '--' : _stepsController.text)
        : (widget.steps == null ? '--' : '${widget.steps}');

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: _navy, size: 30),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Health Risk Assessment',
          style: TextStyle(color: _navy, fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Experimental Health Screening',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _navy)),
              const SizedBox(height: 8),
              Text(
                _manualInputMode
                    ? 'Enter heart rate, sleep duration and full-day steps to check the screening result. Uses fitted Isolation Forest models trained on PMData wearable data.'
                    : 'Based on recent Samsung Health readings. Uses experimental Isolation Forest models trained on PMData wearable data, not a clinical prediction.',
                style: const TextStyle(fontSize: 13, color: Color(0xFF756B78)),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF9F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SwitchListTile(
                  value: _manualInputMode,
                  onChanged: _sendingTest ? null : _changeMode,
                  activeThumbColor: _pink,
                  title: const Text('Manual Input Mode',
                    style: TextStyle(color: _navy, fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: Text(_manualInputMode ? 'Test mode: predicting High Risk automatically queues a labelled test notification for you and authorised linked caregivers. Manual values are not wearable measurements.' : 'Off — analyzes real Samsung Health readings',
                    style: const TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(height: 18),
              Row(children: [
                _reading('Heart Rate', displayHeart, Icons.favorite_border),
                const SizedBox(width: 8),
                _reading('Sleep', displaySleep, Icons.nightlight_round),
                const SizedBox(width: 8),
                _reading('Full-day Steps', displaySteps, Icons.directions_walk),
              ]),
              if (_manualInputMode) ...[
                const SizedBox(height: 18),
                const Text('Enter health measurements',
                  style: TextStyle(fontWeight: FontWeight.w700, color: _navy)),
                const SizedBox(height: 8),
                const Text('Enter example measurements. Steps must represent a complete day, not a partial-day total.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF756B78))),
                const SizedBox(height: 10),
                Form(
                  key: _formKey,
                  child: Column(children: [
                    _numberField('Heart rate', _heartController, suffix: 'bpm', validator: _validateHeart),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _numberField('Sleep hours', _sleepHoursController,
                        validator: (v) => _validateWhole(v, 0, 24))),
                      const SizedBox(width: 10),
                      Expanded(child: _numberField('Sleep minutes', _sleepMinutesController,
                        validator: (v) => _validateWhole(v, 0, 59))),
                    ]),
                    const SizedBox(height: 10),
                    _numberField('Full-day steps', _stepsController,
                      validator: (v) => _validateWhole(v, 0, 100000)),
                  ]),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _sendingTest ? null : _analyze,
                icon: const Icon(Icons.analytics_outlined),
                label: Text(_manualInputMode ? 'Predict Risk Level' : 'Analyze Health Patterns',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _pink,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (_status != null) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9F6FA),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Expanded(child: Text('Risk Level',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _navy))),
                        if (_manualInputMode)
                          const Text('TEST INPUT', style: TextStyle(
                            color: _pink, fontWeight: FontWeight.w800, fontSize: 10)),
                      ]),
                      const SizedBox(height: 12),
                      Text(_status!, style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800, color: _statusColor(_status))),
                      const SizedBox(height: 15),
                      const Text('Analysis Findings',
                        style: TextStyle(fontWeight: FontWeight.w700, color: _navy)),
                      const SizedBox(height: 10),
                      for (final finding in _findings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Icon(Icons.info_outline, color: _pink, size: 17),
                            const SizedBox(width: 8),
                            Expanded(child: Text(finding,
                              style: const TextStyle(fontSize: 12, height: 1.4))),
                          ]),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        _manualInputMode
                          ? 'Test-input result from PMData-trained models. A High Risk test result automatically queues a labelled test alert for you and authorised caregivers. This is not a clinical risk assessment.'
                          : 'Normal means no model flag, not absence of medical risk. PMData-trained model is not clinically validated; no caregiver alert is sent. Consult a healthcare professional for concerns.',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF756B78)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_manualInputMode && _status == 'High Risk') ...[
                  Text(
                    _sendingTest ? 'Queuing test alerts...' : (_testDeliveryMessage ?? 'Test alert status unavailable.'),
                    style: const TextStyle(fontSize: 12, color: _navy),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton(
                  onPressed: _sendingTest ? null : () => Navigator.of(context).pop(
                    ClinicalRiskAssessmentResult(_status!, _assessedAt!, isManualInput: _manualInputMode),
                  ),
                  child: const Text('Back to Homepage'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
