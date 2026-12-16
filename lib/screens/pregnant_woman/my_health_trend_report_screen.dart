
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

/// Personal health trends and recorded symptoms from Supabase.
class MyHealthTrendReportScreen extends StatefulWidget {
  const MyHealthTrendReportScreen({super.key});

  @override
  State<MyHealthTrendReportScreen> createState() =>
      _MyHealthTrendReportScreenState();
}

class _MyHealthTrendReportScreenState
    extends State<MyHealthTrendReportScreen> {
  static const navy = Color(0xFF292638);
  static const purple = Color(0xFF67348E);
  static const background = Color(0xFFFBFAFD);

  bool exporting = false;
  bool loading = true;
  String? loadError;
  List<DateTime> days = [];
  Map<String, List<double?>> trends = {
    'heart': [null, null, null],
    'sleep': [null, null, null],
    'steps': [null, null, null],
  };

  final Map<String, int> selected = {'heart': 2, 'sleep': 2, 'steps': 2};
  final Set<String> expanded = {};
  DateTime? dueDate;
  int? pregnancyWeek;
  List<Map<String, dynamic>> symptoms = [];
  Map<String, int> previousCounts = {};
  String? pregnancyError;
  String? symptomError;

  String _symptomName(Map<String, dynamic> row) {
    final relation = row['momease_symptom_types'];
    return relation is Map ? (relation['name']?.toString() ?? 'Symptom') : 'Symptom';
  }

  String _symptomKey(Map<String, dynamic> row) => row['symptom_type_id'].toString();

  String _symptomDuration(Map<String, dynamic> row) {
    final start = DateTime.tryParse('${row['start_at']}');
    final end = DateTime.tryParse('${row['end_at']}');
    if (start == null) return 'Unavailable';
    if (end == null) return 'Ongoing';
    if (end.isBefore(start)) return 'Unavailable';
    final minutes = end.difference(start).inMinutes;
    return minutes < 60 ? '$minutes min' : '${minutes ~/ 60}h ${minutes % 60}m';
  }

  String _symptomDate(Map<String, dynamic> row) {
    final start = DateTime.tryParse('${row['start_at']}');
    if (start == null) return 'Unknown date';
    final t = start.toUtc().add(const Duration(hours: 8));
    return '${_fullDate(t)} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Map<String, List<Map<String, dynamic>>> get _symptomGroups {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in symptoms) {
      groups.putIfAbsent(_symptomKey(row), () => []).add(row);
    }
    return groups;
  }

  String get _trimester => pregnancyWeek == null ? 'Not available' : pregnancyWeek! < 14 ? 'First Trimester' : pregnancyWeek! < 28 ? 'Second Trimester' : 'Third Trimester';

  IconData _symptomIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('nausea')) return Icons.sick_outlined;
    if (n.contains('back')) return Icons.accessibility_new_rounded;
    if (n.contains('head')) return Icons.psychology_alt_outlined;
    return Icons.monitor_heart_outlined;
  }


  // Samsung Health history is displayed in Malaysia time (UTC+08:00).
  // Fixed-offset conversion avoids device timezone discrepancies.
  static DateTime _malaysiaNowDate() {
    final t = DateTime.now().toUtc().add(const Duration(hours: 8));
    return DateTime.utc(t.year, t.month, t.day);
  }

  static DateTime _malaysiaDate(DateTime utcInstant) {
    final t = utcInstant.toUtc().add(const Duration(hours: 8));
    return DateTime.utc(t.year, t.month, t.day);
  }

  static String _dayLabel(DateTime date) => '${date.day}/${date.month}';
  static String _fullDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  void initState() {
    super.initState();
    _loadTrends();
  }

  Future<void> _loadTrends() async {
    if (mounted) setState(() { loading = true; loadError = null; pregnancyError = null; symptomError = null; pregnancyWeek = null; dueDate = null; symptoms = []; previousCounts = {}; });
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw StateError('Please sign in to view your health history.');
      final last = _malaysiaNowDate();
      final first = last.subtract(const Duration(days: 2));
      final localEnd = last.add(const Duration(days: 1));
      final startUtc = first.subtract(const Duration(hours: 8));
      final endUtc = localEnd.subtract(const Duration(hours: 8));
      DateTime? loadedDue;
      int? loadedWeek;
      String? profileFailure;
      String? symptomFailure;
      final currentSymptoms = <Map<String, dynamic>>[];
      final priorCounts = <String, int>{};
      try {
        final profile = await client.from('pregnancy_profiles')
            .select('expected_delivery_date').eq('user_id', userId).maybeSingle();
        final parsed = DateTime.tryParse('${profile?['expected_delivery_date']}');
        if (parsed != null) {
          loadedDue = DateTime.utc(parsed.year, parsed.month, parsed.day);
          loadedWeek = ((280 - loadedDue.difference(last).inDays) ~/ 7).clamp(0, 42).toInt();
        }
      } catch (e) {
        profileFailure = 'Unable to load pregnancy information.';
        debugPrint('[HealthTrend] pregnancy load failed: ${e.runtimeType}');
      }
      try {
        const size = 500;
        final previousStart = startUtc.subtract(const Duration(days: 3));
        for (var offset = 0; ; offset += size) {
          final page = await client.from('momease_symptom_entries')
              .select('id, symptom_type_id, start_at, end_at, severity, momease_symptom_types(name)')
              .eq('user_id', userId)
              .gte('start_at', previousStart.toIso8601String())
              .lt('start_at', endUtc.toIso8601String())
              .order('start_at', ascending: false).order('id', ascending: false)
              .range(offset, offset + size - 1);
          for (final item in page) {
            final row = Map<String, dynamic>.from(item);
            final start = DateTime.tryParse('${row['start_at']}');
            if (start == null) continue;
            if (start.isBefore(startUtc)) {
              final key = _symptomKey(row);
              priorCounts[key] = (priorCounts[key] ?? 0) + 1;
            } else {
              currentSymptoms.add(row);
            }
          }
          if (page.length < size) break;
        }
      } catch (e) {
        currentSymptoms.clear();
        priorCounts.clear();
        symptomFailure = 'Unable to load symptoms. Pull down to retry.';
        debugPrint('[HealthTrend] symptom load failed: ${e.runtimeType}');
      }
      final records = <Map<String, dynamic>>[];
      // Supabase commonly limits a response to 1,000 rows; page until complete.
      const pageSize = 500;
      for (var offset = 0; ; offset += pageSize) {
        final page = await client
            .from('health_metric_history')
            .select('id, metric_type, metric_value, unit, measured_at, source')
            .eq('user_id', userId)
            .eq('source', 'samsung_health')
            .inFilter('metric_type', ['heart_rate', 'sleep', 'steps'])
            .gte('measured_at', startUtc.toIso8601String())
            .lt('measured_at', endUtc.toIso8601String())
            .order('measured_at', ascending: true)
            .order('id', ascending: true)
            .range(offset, offset + pageSize - 1);
        records.addAll(page.map((e) => Map<String, dynamic>.from(e)));
        if (page.length < pageSize) break;
      }
      final dates = List.generate(3, (i) => first.add(Duration(days: i)));
      final heartSum = List<double>.filled(3, 0);
      final heartCount = List<int>.filled(3, 0);
      final sleepSum = List<double>.filled(3, 0);
      final sleepCount = List<int>.filled(3, 0);
      final stepsLatest = List<DateTime?>.filled(3, null);
      final stepsIds = List<String>.filled(3, '');
      final result = <String, List<double?>>{
        'heart': List<double?>.filled(3, null),
        'sleep': List<double?>.filled(3, null),
        'steps': List<double?>.filled(3, null),
      };
      for (final row in records) {
        final timestamp = DateTime.tryParse('${row['measured_at']}');
        final value = (row['metric_value'] as num?)?.toDouble();
        if (timestamp == null || value == null || !value.isFinite || value < 0) continue;
        final date = _malaysiaDate(timestamp);
        final i = dates.indexWhere((d) => d == date);
        if (i < 0) continue;
        switch (row['metric_type']) {
          case 'heart_rate':
            if (row['unit'] != 'bpm' || value <= 0) break;
            heartSum[i] += value;
            heartCount[i]++;
          case 'sleep':
            // Sync contract: measured_at is the sleep END instant.
            // Each unique sleep session should be stored once in the history table.
            if (row['unit'] != 'minutes') break;
            sleepSum[i] += value / 60.0;
            sleepCount[i]++;
          case 'steps':
            if (row['unit'] != 'steps') break;
            final id = '${row['id']}';
            if (stepsLatest[i] == null ||
                timestamp.isAfter(stepsLatest[i]!) ||
                (timestamp.isAtSameMomentAs(stepsLatest[i]!) && id.compareTo(stepsIds[i]) > 0)) {
              stepsLatest[i] = timestamp;
              stepsIds[i] = id;
              result['steps']![i] = value;
            }
        }
      }
      for (var i = 0; i < 3; i++) {
        if (heartCount[i] > 0) result['heart']![i] = heartSum[i] / heartCount[i];
        if (sleepCount[i] > 0) result['sleep']![i] = sleepSum[i];
      }
      if (!mounted) return;
      setState(() {
        dueDate = loadedDue;
        pregnancyWeek = loadedWeek;
        pregnancyError = profileFailure;
        symptomError = symptomFailure;
        symptoms = currentSymptoms;
        previousCounts = priorCounts;
        expanded.retainAll(currentSymptoms.map(_symptomKey).toSet());
        days = dates;
        trends = result;
        loading = false;
        for (final key in selected.keys) {
          final vals = result[key]!;
          final latestIndex = vals.lastIndexWhere((v) => v != null);
          selected[key] = latestIndex >= 0 ? latestIndex : 2;
        }
      });
      debugPrint('[HealthTrend] loaded chart history successfully');
    } catch (e) {
      debugPrint('[HealthTrend] history load failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        loading = false;
        loadError = 'Unable to load health records. Pull down to retry.';
        days = [];
        trends = {
          'heart': [null, null, null],
          'sleep': [null, null, null],
          'steps': [null, null, null],
        };
      });
    }
  }

  String _formatValue(String metric, double? value) {
    if (value == null) return 'No data';
    if (metric == 'heart') return value.toStringAsFixed(1);
    if (metric == 'sleep') return value.toStringAsFixed(1);
    return value.round().toString();
  }

  String _summary(String metric) {
    final values = trends[metric]!.whereType<double>().toList();
    if (values.isEmpty) return 'No data';
    final mean = values.reduce((a, b) => a + b) / values.length;
    return _formatValue(metric, mean);
  }

  double _chartMax(String metric) {
    final vals = trends[metric]!.whereType<double>();
    final high = vals.isEmpty ? 0.0 : vals.reduce(math.max);
    if (metric == 'heart') return math.max(120.0, (high / 30).ceil() * 30.0);
    if (metric == 'sleep') return math.max(9.0, (high / 3).ceil() * 3.0);
    return math.max(6000.0, (high / 2000).ceil() * 2000.0);
  }

  Widget card({
    required Widget child,
    EdgeInsets? padding,
    Color? fill,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: fill ?? Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFF2EFF5),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9A8FA7).withValues(alpha: 0.055),
            blurRadius: 17,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Future<void> downloadPdf() async {
    if (exporting || loading || loadError != null || days.length != 3) return;
    setState(() => exporting = true);
    try {
      // Use the same immutable snapshot of aggregated data that the charts render.
      final dates = List<DateTime>.from(days);
      final snapshot = trends.map(
        (key, value) => MapEntry(key, List<double?>.from(value)),
      );
      // Export every loaded symptom record, regardless of dropdown state.
      final symptomSnapshot = symptoms.map((row) => Map<String, dynamic>.from(row)).toList();
      final symptomLoadFailure = symptomError;
      final previousSnapshot = Map<String, int>.from(previousCounts);
      final symptomGroups = <String, List<Map<String, dynamic>>>{};
      for (final row in symptomSnapshot) {
        symptomGroups.putIfAbsent(_symptomKey(row), () => []).add(row);
      }
      final doc = pw.Document();
      final ink = PdfColor.fromHex('#292638');
      final muted = PdfColor.fromHex('#77717E');
      final pink = PdfColor.fromHex('#D91C78');
      final border = PdfColor.fromHex('#EDE9F1');
      final user = Supabase.instance.client.auth.currentUser;
      final metadataName = user?.userMetadata?['full_name'];
      final name = metadataName is String && metadataName.trim().isNotEmpty
          ? metadataName.trim()
          : (user?.email?.split('@').first ?? 'MomEase User');
      final generated = DateTime.now().toUtc().add(const Duration(hours: 8))
          .toIso8601String().replaceFirst('T', ' ').substring(0, 16);

      pw.TextStyle style(double size, {PdfColor? color, bool bold = false}) =>
          pw.TextStyle(fontSize: size, color: color ?? ink,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);

      pw.Widget reportCard(pw.Widget child, {PdfColor? fill}) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(13),
        decoration: pw.BoxDecoration(
          color: fill ?? PdfColors.white,
          border: pw.Border.all(color: border),
          borderRadius: pw.BorderRadius.circular(13),
        ),
        child: child,
      );

      pw.Widget reportLine(String title, String key, String unit,
          String hex, String detail, String symbol) {
        final color = PdfColor.fromHex(hex);
        final values = snapshot[key]!;
        final actual = values.whereType<double>().toList();
        final average = actual.isEmpty ? null :
            actual.reduce((a, b) => a + b) / actual.length;
        // Match the dashboard scale and cubic interpolation. No interpolation
        // across missing days, no invented zero values, no artificial bars.
        final maxY = _chartMax(key);
        final ticks = key == 'heart' ? 4 : 3;
        const width = 480.0;
        const height = 91.0;
        const left = 39.0;
        const right = 477.0;
        const top = 7.0;
        const bottom = 84.0;
        double x(int i) => left + (right - left) * (i + .5) / 3;
        double y(double v) => bottom - (bottom - top) * v / maxY;
        final svg = StringBuffer(
          '<svg xmlns="http://www.w3.org/2000/svg" width="$width" '
          'height="$height" viewBox="0 0 $width $height">',
        );
        for (var i = 0; i <= ticks; i++) {
          final yy = y(maxY * i / ticks);
          svg.write('<line x1="$left" y1="$yy" x2="$right" y2="$yy" '
              'stroke="#EDE9F1" stroke-width="0.8"/>');
        }
        for (var i = 0; i < values.length - 1; i++) {
          final a = values[i];
          final b = values[i + 1];
          if (a == null || b == null) continue;
          final mid = (x(i) + x(i + 1)) / 2;
          svg.write('<path d="M ${x(i)} ${y(a)} C $mid ${y(a)} '
              '$mid ${y(b)} ${x(i + 1)} ${y(b)}" fill="none" '
              'stroke="$hex" stroke-width="2.4" stroke-linecap="round"/>');
        }
        for (var i = 0; i < values.length; i++) {
          final v = values[i];
          if (v == null) continue;
          svg.write('<circle cx="${x(i)}" cy="${y(v)}" r="4" '
              'fill="$hex" stroke="#FFFFFF" stroke-width="1.3"/>');
        }
        svg.write('</svg>');
        return reportCard(pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(children: [
              pw.Container(width: 29, height: 29,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F8F3FA'),
                  borderRadius: pw.BorderRadius.circular(15)),
                child: pw.Text(symbol, style: style(10, color: color, bold: true))),
              pw.SizedBox(width: 9),
              pw.Expanded(child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [pw.Text(title, style: style(14, bold: true)),
                  pw.SizedBox(height: 3),
                  pw.Text(detail, style: style(8, color: muted))])),
              pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                pw.Text(average == null ? 'No data' : '${_formatValue(key, average)} $unit',
                    style: style(17, color: color, bold: true)),
                pw.Text('Daily avg | ${actual.length}/${dates.length} days',
                    style: style(8, color: muted)),
              ]),
            ]),
            pw.SizedBox(height: 9),
            pw.Align(alignment: pw.Alignment.center, child: pw.SizedBox(
              width: width, height: height,
              child: pw.Stack(children: [
                pw.SvgImage(svg: svg.toString(), width: width, height: height),
                for (var i = 0; i <= ticks; i++)
                  pw.Positioned(left: 0, top: y(maxY * i / ticks) - 4,
                    child: pw.Text((maxY * i / ticks).toStringAsFixed(0),
                        style: style(8, color: muted))),
                if (actual.isEmpty)
                  pw.Positioned(left: 150, top: 36,
                    child: pw.Text('No recorded data for this period',
                        style: style(10, color: muted))),
              ]),
            )),
            pw.Align(alignment: pw.Alignment.center, child: pw.SizedBox(
              width: width,
              child: pw.Row(children: [
                pw.SizedBox(width: left),
                for (var i = 0; i < dates.length; i++)
                  pw.Expanded(child: pw.Column(children: [
                    pw.Text(_fullDate(dates[i]), style: style(8, color: muted)),
                    pw.SizedBox(height: 3),
                    pw.Text(values[i] == null ? 'No data' : '${_formatValue(key, values[i])} $unit',
                        style: style(9, color: values[i] == null ? muted : color, bold: true)),
                  ])),
                pw.SizedBox(width: width - right),
              ]),
            )),
          ],
        ));
      }

      final symptomPurple = PdfColor.fromHex('#9637E8');
      pw.Widget symptomCell(String text, {bool header = false, PdfColor? color}) =>
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 7),
            child: pw.Text(text, style: style(9, bold: header, color: color)),
          );

      String frequencyStatus(String key, int count) {
        final previous = previousSnapshot[key] ?? 0;
        if (previous == 0) return 'New Record';
        if (count > previous) return 'Increasing';
        if (count < previous) return 'Decreasing';
        return 'Stable';
      }

      PdfColor frequencyColor(String status) => status == 'Increasing'
          ? PdfColor.fromHex('#C93648')
          : status == 'Decreasing' ? PdfColor.fromHex('#21804D') : muted;

      doc.addPage(pw.MultiPage(
        // Allow reports with many symptom entries to span additional pages.
        maxPages: 20 + symptomSnapshot.length,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 29, 32, 27),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [pw.Text('MomEase | Personal health information', style: style(8, color: muted)),
            pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}', style: style(8, color: muted))]),
        build: (_) => [
          pw.Text('MomEase', style: style(22, color: pink, bold: true)),
          pw.SizedBox(height: 3),
          pw.Text('Long Term Health Trends', style: style(21, bold: true)),
          pw.SizedBox(height: 4),
          pw.Text('Personal Health Trend Report', style: style(10, color: muted)),
          pw.SizedBox(height: 12),
          reportCard(pw.Row(children: [
            pw.Container(width: 34, height: 34, alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F7E4F4'),
                  borderRadius: pw.BorderRadius.circular(17)),
              child: pw.Text('ME', style: style(12, bold: true))),
            pw.SizedBox(width: 10),
            pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(name, style: style(13, bold: true), maxLines: 2),
              pw.SizedBox(height: 4),
              pw.Text('${_fullDate(dates.first)} - ${_fullDate(dates.last)}  |  MYT (UTC+08:00)',
                  style: style(9, color: muted)),
            ])),
            pw.Container(padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F9F3B9'),
                  borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Text('${dates.length} Days', style: style(10, bold: true))),
          ])),
          pw.SizedBox(height: 10),
          reportLine('Heart Rate Trend', 'heart', 'bpm', '#FF4656', 'Daily mean heart rate', 'HR'),
          pw.SizedBox(height: 9),
          reportLine('Sleep Trend', 'sleep', 'hr', '#4D83FF', 'Total sleep by sleep end date', 'SL'),
          pw.SizedBox(height: 9),
          reportLine('Activity Trend', 'steps', 'steps', '#9636E9', 'Latest cumulative step reading per day', 'ST'),
          pw.SizedBox(height: 10),
          reportCard(pw.Row(children: [
            pw.Container(width: 29, height: 29, alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F2E7FF'),
                borderRadius: pw.BorderRadius.circular(15)),
              child: pw.Text('SY', style: style(10, color: symptomPurple, bold: true))),
            pw.SizedBox(width: 9),
            pw.Expanded(child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Symptom Trend', style: style(14, bold: true)),
                pw.SizedBox(height: 3),
                pw.Text('Self-reported symptoms | Compared with previous 3 days',
                  style: style(8, color: muted)),
              ],
            )),
            pw.Text(symptomLoadFailure != null ? 'Unavailable' :
              '${symptomSnapshot.length} ${symptomSnapshot.length == 1 ? 'record' : 'records'}',
              style: style(11, color: symptomPurple, bold: true)),
          ]), fill: PdfColor.fromHex('#FBF7FF')),
          pw.SizedBox(height: 7),
          if (symptomLoadFailure != null)
            pw.Text('Symptom records could not be loaded. Refresh the report in MomEase and export again.',
              style: style(10, color: muted))
          else if (symptomSnapshot.isEmpty)
            pw.Text('No symptoms recorded in this period.', style: style(10, color: muted))
          else ...[
            pw.Table(
              border: pw.TableBorder.all(color: border, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.0),
                1: pw.FlexColumnWidth(1.65),
                2: pw.FlexColumnWidth(1.0),
                3: pw.FlexColumnWidth(1.0),
                4: pw.FlexColumnWidth(1.45),
              },
              children: [
                pw.TableRow(
                  repeat: true,
                  decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F2E7FF')),
                  children: [
                    symptomCell('Symptom / Frequency', header: true),
                    symptomCell('Start (MYT)', header: true),
                    symptomCell('Duration', header: true),
                    symptomCell('Severity', header: true),
                    symptomCell('Frequency trend', header: true),
                  ],
                ),
                for (final group in symptomGroups.entries)
                  for (final row in group.value)
                    pw.TableRow(children: [
                      symptomCell('${_symptomName(row)}\n${group.value.length} ${group.value.length == 1 ? 'time' : 'times'} in period'),
                      symptomCell(_symptomDate(row)),
                      symptomCell(_symptomDuration(row)),
                      symptomCell((row['severity'] ?? 'Not recorded').toString()),
                      symptomCell(frequencyStatus(group.key, group.value.length),
                        color: frequencyColor(frequencyStatus(group.key, group.value.length))),
                    ]),
              ],
            ),
            pw.SizedBox(height: 5),
            pw.Text('Frequency is the number of records in the report period, not symptom severity or medical risk. New Record means no record of that symptom in the previous 3 days.',
              style: style(8, color: muted)),
          ],
          pw.SizedBox(height: 10),
          pw.Text('Generated: $generated MYT | Sources: Samsung Health and MomEase symptom records via Supabase.', style: style(8, color: muted)),
          pw.SizedBox(height: 3),
          pw.Text('Missing wearable data is excluded from averages. Symptoms are grouped by start date (Malaysia time).', style: style(8, color: muted)),
          pw.SizedBox(height: 3),
          pw.Text('For health awareness only. This report is not a medical diagnosis.', style: style(8, color: muted, bold: true)),
        ],
      ));
      await Printing.layoutPdf(
        onLayout: (_) async => doc.save(),
        name: 'MomEase_Health_Trend_Report.pdf',
      );
      debugPrint('[HealthTrend] PDF export requested');
    } catch (e) {
      debugPrint('[HealthTrend] PDF export failed: ${e.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to export PDF. Please try again.')),
      );
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        surfaceTintColor: background,
        elevation: 0,
        centerTitle: true,

        // Back button only. No profile icon.
        leading: IconButton(
          icon: const Icon(
            Icons.chevron_left,
            color: navy,
            size: 25,
          ),
          onPressed: () => Navigator.pop(context),
        ),

        title: const Text(
          'Long Term Health Trends',
          style: TextStyle(
            color: navy,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadTrends,
                child: ListView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(15, 10, 15, 24),
                children: [
                  _patientHeader(),
                  if (loading) const LinearProgressIndicator(minHeight: 2),
                  if (loadError != null)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(loadError!, style: const TextStyle(color: Colors.red, fontSize: 12))),
                  const SizedBox(height: 12),
                  _pregnancyProgress(),
                  const SizedBox(height: 13),

                  _trendCard(
                    keyName: 'heart',
                    title: 'Heart Rate Trend',
                    average: loading ? 'Loading' : _summary('heart'),
                    unit: 'bpm',
                    icon: Icons.favorite_border_rounded,
                    color: const Color(0xFFFF4656),
                    values: trends['heart']!,
                    minY: 0,
                    maxY: _chartMax('heart'),
                    tick: _chartMax('heart') / 4,
                    valueUnit: 'bpm',
                  ),

                  const SizedBox(height: 13),

                  _trendCard(
                    keyName: 'sleep',
                    title: 'Sleep Trend',
                    average: loading ? 'Loading' : _summary('sleep'),
                    unit: 'hr',
                    icon: Icons.nightlight_round,
                    color: const Color(0xFF4D83FF),
                    values: trends['sleep']!,
                    minY: 0,
                    maxY: _chartMax('sleep'),
                    tick: _chartMax('sleep') / 3,
                    valueUnit: 'hr',
                  ),

                  const SizedBox(height: 13),

                  _trendCard(
                    keyName: 'steps',
                    title: 'Activity Trend',
                    average: loading ? 'Loading' : _summary('steps'),
                    unit: 'steps',
                    icon: Icons.directions_walk_rounded,
                    color: const Color(0xFF9636E9),
                    values: trends['steps']!,
                    minY: 0,
                    maxY: _chartMax('steps'),
                    tick: _chartMax('steps') / 3,
                    valueUnit: 'steps',
                  ),

                  const SizedBox(height: 13),
                  _symptomTrend(),
                  const SizedBox(height: 12),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      'Samsung Health: last 3 days (Malaysia time). '
                      'Symptoms are grouped by start date (Malaysia time). Not a medical diagnosis.',
                      style: TextStyle(
                        color: Color(0xFF99909D),
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
              ),
            ),

            // PDF download button
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(17, 9, 17, 12),
              child: SizedBox(
                width: double.infinity,
                height: 47,
                child: ElevatedButton.icon(
                  onPressed: (exporting || loading || loadError != null) ? null : downloadPdf,
                  icon: exporting
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 20,
                        ),
                  label: Text(
                    exporting ? 'Preparing PDF...' : 'Download PDF',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD91C78),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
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

  Widget _patientHeader() {
    return card(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 22,
            backgroundColor: Color(0xFFF7E4F4),
            child: Text(
              'ME',
              style: TextStyle(
                color: navy,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (Supabase.instance.client.auth.currentUser?.userMetadata?['full_name'] as String?)?.trim().isNotEmpty == true
                      ? (Supabase.instance.client.auth.currentUser!.userMetadata!['full_name'] as String)
                      : (Supabase.instance.client.auth.currentUser?.email?.split('@').first ?? 'MomEase User'),
                  style: TextStyle(
                    color: navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: Color(0xFF9690A0),
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        days.isEmpty ? 'Last 3 days' : '${_fullDate(days.first)} - ${_fullDate(days.last)}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 7,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF9F3B9),
              borderRadius: BorderRadius.circular(5),
            ),
            child: const Text(
              '3 Days',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFF666044),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pregnancyProgress() {
    final week = pregnancyWeek;
    final progress = ((week ?? 0) / 40).clamp(0.0, 1.0).toDouble();
    return card(
      fill: const Color(0xFFFBF5FB),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _circleIcon(
                Icons.pregnant_woman_rounded,
                purple,
                const Color(0xFFF1E2FA),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Pregnancy Progress',
                  style: TextStyle(
                    fontSize: 14,
                    color: navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.circle,
                color: Color(0xFFF8BEE3),
                size: 10,
              ),
              const SizedBox(width: 17),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: week?.toString() ?? '--',
                            style: TextStyle(
                              fontSize: 39,
                              fontWeight: FontWeight.w800,
                              color: purple,
                            ),
                          ),
                          TextSpan(
                            text: ' Weeks',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: purple,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      loading ? 'Loading...' : pregnancyError ?? (week == null ? 'Set your expected delivery date' : _trimester),
                      style: TextStyle(
                        color: purple,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 85,
                height: 85,
                decoration: const BoxDecoration(
                  color: Color(0xFFFBE3F1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.child_care_rounded,
                  color: Color(0xFFF58AC9),
                  size: 49,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            week == null ? 'Pregnancy week unavailable' : 'Week $week of 40',
            style: TextStyle(
              color: Color(0xFF625A6B),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 9,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7DBED),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: progress,
                    child: Container(
                      height: 9,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFF67BB5),
                            Color(0xFFF53B90),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  if (week != null) Positioned(
                    left: (constraints.maxWidth * progress - 11).clamp(0.0, math.max(0.0, constraints.maxWidth - 22)).toDouble(),
                    top: -29,
                    child: Column(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF73E83),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$week',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          height: 16,
                          width: 2,
                          color: const Color(0xFFF73E83),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Trimester(
                label: '1st Tri',
                range: 'Weeks 1-13',
                active: week != null && week < 14,
              ),
              _Trimester(
                label: '2nd Trimester',
                range: 'Weeks 14-27',
                active: week != null && week >= 14 && week < 28,
              ),
              _Trimester(
                label: '3rd Tri',
                range: 'Weeks 28+',
                active: week != null && week >= 28,
                right: true,
              ),
            ],
          ),
          const SizedBox(height: 15),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: const Color(0xFFF0E8F1),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.event_outlined,
                    color: purple,
                    size: 16,
                  ),
                  SizedBox(width: 6),
                  Text(
                    dueDate == null ? 'Due date unavailable' : 'Due ${_fullDate(dueDate!)}',
                    style: TextStyle(
                      color: navy,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleIcon(
    IconData icon,
    Color color,
    Color fill,
  ) {
    return Container(
      height: 35,
      width: 35,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        color: color,
        size: 20,
      ),
    );
  }

  Widget _trendCard({
    required String keyName,
    required String title,
    required String average,
    required String unit,
    required IconData icon,
    required Color color,
    required List<double?> values,
    required double minY,
    required double maxY,
    required double tick,
    required String valueUnit,
  }) {
    final idx = (selected[keyName] ?? 2).clamp(0, 2);
    final chosen = values[idx];
    final tooltip = '${days.length == 3 ? _fullDate(days[idx]) : 'Date unavailable'}  •  '
        '${_formatValue(keyName, chosen)}${chosen == null ? '' : ' $valueUnit'}';

    return card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _circleIcon(
                icon,
                color,
                color.withValues(alpha: 0.08),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: average,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                        TextSpan(
                          text: average == 'No data' || average == 'Loading' ? '' : ' $unit',
                          style: const TextStyle(
                            color: Color(0xFF77707E),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    keyName == 'steps' ? 'daily avg' : 'avg',
                    style: TextStyle(
                      color: Color(0xFF89838F),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 11),
          SizedBox(
            height: 205,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const left = 32.0;
                const top = 34.0;
                const bottom = 28.0;

                final chartWidth =
                    constraints.maxWidth - left - 8;

                final chartHeight =
                    constraints.maxHeight - top - bottom;

                final x = left + chartWidth * (idx + 0.5) / 3;
                final y = chosen == null ? top :
                    top + (maxY - chosen) / (maxY - minY) * chartHeight;

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) {
                          final x0 =
                              details.localPosition.dx - left;

                          final n =
                              ((x0 / chartWidth * 3) - 0.5)
                                  .round()
                                  .clamp(0, 2);

                          setState(() {
                            selected[keyName] = n;
                          });
                        },
                        onHorizontalDragUpdate: (details) {
                          final x0 =
                              details.localPosition.dx - left;

                          final n =
                              ((x0 / chartWidth * 3) - 0.5)
                                  .round()
                                  .clamp(0, 2);

                          if (selected[keyName] != n) {
                            setState(() {
                              selected[keyName] = n;
                            });
                          }
                        },
                        child: CustomPaint(
                          painter: _SmoothChartPainter(
                            values: values,
                            labels: days.map(_dayLabel).toList(),
                            color: color,
                            minY: minY,
                            maxY: maxY,
                            tick: tick,
                            selected: idx,
                            left: left,
                            top: top,
                            bottom: bottom,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: math.max(0, y - 49),
                      left: (x - 55).clamp(
                        0.0,
                        math.max(
                          0.0,
                          constraints.maxWidth - 124,
                        ),
                      ),
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: 0.09,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Text(
                            tooltip,
                            style: const TextStyle(
                              fontSize: 10,
                              color: navy,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _symptomTrend() {
    return card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _circleIcon(
                Icons.assignment_outlined,
                const Color(0xFF9637E8),
                const Color(0xFFF2E7FF),
              ),
              const SizedBox(width: 9),
              const Text(
                'Symptom Trend',
                style: TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(
            height: 1,
            color: Color(0xFFF2EEF5),
          ),
          if (loading)
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Loading symptoms...'))
          else if (symptomError != null || loadError != null)
            Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(symptomError ?? loadError!))
          else if (symptoms.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No symptoms recorded in this period.'))
          else ...[
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('Compared with the previous 3 days', style: TextStyle(fontSize: 10, color: Color(0xFF716B78)))),
            for (final group in _symptomGroups.entries) ...[
              _symptomRow(
                keyId: group.key,
                name: _symptomName(group.value.first),
                count: group.value.length == 1 ? '1 time' : '${group.value.length} times',
                comparison: group.value.length.compareTo(previousCounts[group.key] ?? 0),
                isNewRecord: (previousCounts[group.key] ?? 0) == 0,
                icon: _symptomIcon(_symptomName(group.value.first)),
                entries: group.value.map((row) => [
                  _symptomDate(row), _symptomDuration(row),
                  (row['severity'] ?? 'Not recorded').toString(),
                ]).toList(),
              ),
              const Divider(height: 1, color: Color(0xFFF2EEF5)),
            ],
          ],
        ],
      ),
    );
  }

  Widget _symptomRow({
    required String name,
    required String count,
    required String keyId,
    required int comparison,
    required bool isNewRecord,
    required IconData icon,
    required List<List<String>> entries,
  }) {
    final isOpen = expanded.contains(keyId);
    final increasing = !isNewRecord && comparison > 0;

    final statusColor = isNewRecord || comparison == 0 ? const Color(0xFF88828E) : increasing
        ? const Color(0xFFFF4656)
        : const Color(0xFF2EAE67);

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            setState(() {
              if (isOpen) {
                expanded.remove(keyId);
              } else {
                expanded.add(keyId);
              }
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 12,
            ),
            child: Row(
              children: [
                _circleIcon(
                  icon,
                  increasing
                      ? const Color(0xFFFF596A)
                      : const Color(0xFFB353F1),
                  increasing
                      ? const Color(0xFFFFEFF0)
                      : const Color(0xFFF8EBFF),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 11,
                      color: navy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  count,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF716B78),
                  ),
                ),
                const SizedBox(width: 13),
                Icon(
                  isNewRecord || comparison == 0 ? Icons.remove_rounded : increasing
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  color: statusColor,
                  size: 13,
                ),
                const SizedBox(width: 2),
                Text(
                  isNewRecord ? 'New Record' : comparison == 0 ? 'Stable' : increasing ? 'Increasing' : 'Decreasing',
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  isOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: const Color(0xFF88828E),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 230),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: isOpen
              ? Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFFF6D9DF),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0xFFFFFDFE),
                  ),
                  child: Column(
                    children: [
                      const Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Date',
                              style: TextStyle(
                                color: Color(0xFF88818F),
                                fontWeight: FontWeight.w600,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          Text(
                            'Duration / Severity',
                            style: TextStyle(
                              color: Color(0xFF88818F),
                              fontWeight: FontWeight.w600,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const Divider(
                        color: Color(0xFFF0EBF0),
                        height: 16,
                      ),
                      ...entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry[0],
                                  style: const TextStyle(
                                    color: Color(0xFF77717E),
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                              Text(
                                '${entry[1]} / ${entry[2]}',
                                style: const TextStyle(
                                  color: Color(0xFF77717E),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Trimester extends StatelessWidget {
  final String label;
  final String range;
  final bool active;
  final bool right;

  const _Trimester({
    required this.label,
    required this.range,
    this.active = false,
    this.right = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: right
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: active
                ? const Color(0xFF67348E)
                : const Color(0xFF45404A),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          range,
          style: const TextStyle(
            fontSize: 9,
            color: Color(0xFF77717E),
          ),
        ),
      ],
    );
  }
}

class _SmoothChartPainter extends CustomPainter {
  final List<double?> values;
  final List<String> labels;
  final Color color;
  final double minY, maxY, tick, left, top, bottom;
  final int selected;

  _SmoothChartPainter({
    required this.values,
    required this.labels,
    required this.color,
    required this.minY,
    required this.maxY,
    required this.tick,
    required this.selected,
    required this.left,
    required this.top,
    required this.bottom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - left - 8;
    final height = size.height - top - bottom;
    double x(int i) => left + width * (i + 0.5) / 3;
    double y(double v) => top + (maxY - v) / (maxY - minY) * height;
    final grid = Paint()..color = const Color(0xFFEFEAF2)..strokeWidth = 0.8;
    for (double v = minY; v <= maxY + .00001; v += tick) {
      final yy = y(v);
      canvas.drawLine(Offset(left, yy), Offset(size.width - 7, yy), grid);
      final tp = TextPainter(
        text: TextSpan(text: v.toStringAsFixed(0), style: const TextStyle(
          fontSize: 10, color: Color(0xFF96909B))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, yy - 6));
    }
    // Connect only adjacent actual records; missing days never appear as zero.
    for (var i = 0; i < 2; i++) {
      if (values[i] == null || values[i + 1] == null) continue;
      final a = Offset(x(i), y(values[i]!));
      final b = Offset(x(i + 1), y(values[i + 1]!));
      final path = Path()..moveTo(a.dx, a.dy)
        ..cubicTo((a.dx + b.dx) / 2, a.dy,
          (a.dx + b.dx) / 2, b.dy, b.dx, b.dy);
      canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke
        ..strokeWidth = 2.3..strokeCap = StrokeCap.round);
    }
    final selectedX = x(selected);
    canvas.drawLine(Offset(selectedX, top), Offset(selectedX, y(minY)),
      Paint()..color = const Color(0xFFD7D0DF)..strokeWidth = 1);
    for (var i = 0; i < 3; i++) {
      final v = values[i];
      if (v != null) {
        final point = Offset(x(i), y(v));
        canvas.drawCircle(point, i == selected ? 7 : 5, Paint()..color = Colors.white);
        canvas.drawCircle(point, i == selected ? 5 : 3.3, Paint()..color = color);
      }
      final label = labels.length == 3 ? labels[i] : '--';
      final tp = TextPainter(text: TextSpan(text: label,
        style: const TextStyle(fontSize: 10, color: Color(0xFF77717E))),
        textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(x(i) - tp.width / 2, size.height - 16));
    }
  }

  @override
  bool shouldRepaint(covariant _SmoothChartPainter old) =>
      old.selected != selected || old.color != color ||
      old.maxY != maxY || old.minY != minY || old.tick != tick ||
      !listEquals(old.values, values) || !listEquals(old.labels, labels);
}
