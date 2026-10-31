import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../controllers/health_records_controller.dart';
import '../../models/health_record_model.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';

class HealthRecordsScreen extends StatefulWidget {
  const HealthRecordsScreen({super.key});
  @override
  State<HealthRecordsScreen> createState() => _HealthRecordsScreenState();
}

class _HealthRecordsScreenState extends State<HealthRecordsScreen> {
  static const navy = Color(0xFF17214A),
      pink = Color(0xFFD91C78),
      purple = Color(0xFF9D63D8),
      grey = Color(0xFF8B8793);
  final controller = HealthRecordsController();
  String? selectedCategory;
  @override
  void initState() {
    super.initState();
    controller.addListener(_refresh);
    controller.load();
    _log('Screen opened');
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _log(String s) {
    if (kDebugMode) debugPrint('[MomEase][HealthRecords][Screen] $s');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Center(
                        child: Text(
                          'Health Records',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: navy,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                            color: navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: controller.load,
                    child: _body(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: controller.busy ? null : _addRecord,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add New Record'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pink,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  Widget _body() {
    if (controller.loading && controller.records.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: pink));
    }
    if (controller.loadError != null && controller.records.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 110),
          const Icon(Icons.cloud_off_outlined, color: grey, size: 48),
          const SizedBox(height: 16),
          Text(
            controller.loadError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: grey),
          ),
          TextButton(onPressed: controller.load, child: const Text('Retry')),
        ],
      );
    }

    final filtered = selectedCategory == null
        ? controller.records
        : controller.records
              .where((r) => r.recordType == selectedCategory)
              .toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 22, bottom: 26),
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 14),
          child: Text(
            'Browse records',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: navy,
            ),
          ),
        ),
        _categoryFilters(),
        const SizedBox(height: 34),
        if (filtered.isEmpty)
          _emptyState()
        else ...[
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selectedCategory == null
                        ? 'All Records'
                        : selectedCategory!,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: navy,
                    ),
                  ),
                ),
                Text(
                  '${filtered.length} ${filtered.length == 1 ? 'record' : 'records'}',
                  style: const TextStyle(color: grey, fontSize: 12),
                ),
              ],
            ),
          ),
          ...filtered.map(_recordTile),
        ],
      ],
    );
  }

  Widget _categoryFilters() {
    const categories = <(String, IconData, Color)>[
      ('Ultrasound', Icons.monitor_heart_outlined, Color(0xFFD91C78)),
      ('Blood Test', Icons.science_outlined, Color(0xFF647DC9)),
      ('Medical Report', Icons.description_outlined, Color(0xFF9362C8)),
      ('Other', Icons.folder_open_outlined, Color(0xFFB17B48)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final itemWidth = (constraints.maxWidth - gap * 3) / 4;
        return Row(
          children: [
            for (var i = 0; i < categories.length; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              SizedBox(
                width: itemWidth,
                child: _categoryTile(
                  categories[i].$1,
                  categories[i].$2,
                  categories[i].$3,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _categoryTile(String label, IconData icon, Color color) {
    final selected = selectedCategory == label;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label filter',
      child: Material(
        color: selected ? const Color(0xFFFFEFF7) : const Color(0xFFF8F7FA),
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: () => setState(() {
            selectedCategory = selected ? null : label;
          }),
          child: Container(
            height: 100,
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: selected ? pink : const Color(0xFFF0EDF3),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 27, color: color),
                const SizedBox(height: 10),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? pink : navy,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() => Padding(
    padding: const EdgeInsets.only(top: 64, left: 14, right: 14),
    child: Column(
      children: [
        Container(
          width: 92,
          height: 92,
          decoration: const BoxDecoration(
            color: Color(0xFFF8F0FC),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.note_alt_outlined, color: purple, size: 44),
        ),
        const SizedBox(height: 22),
        Text(
          selectedCategory == null
              ? 'No records yet'
              : 'No $selectedCategory records',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          selectedCategory == null
              ? 'Add your first medical report or ultrasound image.'
              : 'No records in this category yet. Tap again to view all records.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: grey, fontSize: 13, height: 1.5),
        ),
      ],
    ),
  );

  Widget _recordTile(HealthRecord record) => _SwipeRecordCard(
    key: ValueKey(record.id),
    record: record,
    busy: controller.busy,
    onView: () => _preview(record),
    onEdit: () => _editRecord(record),
    onDelete: () => _confirmDelete(record),
    signedUrl: () => controller.preview(record),
  );

  Future<void> _editRecord(HealthRecord record) async {
    if (controller.busy) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _AddHealthRecordScreen(
          controller: controller,
          existingRecord: record,
        ),
      ),
    );
    if (saved == true && mounted) await controller.load();
  }

  Future<void> _preview(HealthRecord record) async {
    _log('Preview requested');
    try {
      final url = await controller.preview(record);
      if (!mounted) return;
      if (record.isPdf) {
        final launched = await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
        );
        if (!launched && mounted) {
          MomEaseSnackBar.showError(context, message: 'Unable to open PDF.');
        }
      } else {
        final checkupDate = record.checkupDate;
        final formattedDate = checkupDate == null
            ? 'Not provided'
            : '${checkupDate.day.toString().padLeft(2, '0')}/'
                  '${checkupDate.month.toString().padLeft(2, '0')}/'
                  '${checkupDate.year}';

        await showDialog<void>(
          context: context,
          builder: (ctx) => Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 24,
            ),
            backgroundColor: Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFF4A3C4), width: 1.2),
            ),
            child: SizedBox(
              width: double.infinity,
              height: MediaQuery.sizeOf(ctx).height * 0.78,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 6, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF17214A),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                record.recordType,
                                style: const TextStyle(
                                  color: Color(0xFF8B8793),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close preview',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(
                            Icons.close,
                            color: Color(0xFF17214A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      color: Colors.white,
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 5,
                        child: Center(
                          child: Image.network(
                            url,
                            fit: BoxFit.contain,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return const CircularProgressIndicator(
                                color: Color(0xFFD91C78),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) =>
                                const Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                    'Unable to display image.',
                                    style: TextStyle(color: Color(0xFF17214A)),
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_month_outlined,
                          color: Color(0xFFF49AC4),
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Date of checkup: $formattedDate',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF17214A),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    } catch (_) {
      _log('Preview failed');
      if (mounted) {
        MomEaseSnackBar.showError(
          context,
          message: 'Unable to open this record.',
        );
      }
    }
  }

  Future<void> _confirmDelete(HealthRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete record?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final error = await controller.delete(record);
    if (!mounted) return;
    if (error == null) {
      MomEaseSnackBar.showSuccess(
        context,
        message: 'Record deleted successfully.',
      );
    } else {
      MomEaseSnackBar.showError(context, message: error);
      await controller.load();
    }
  }

  Future<void> _addRecord() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => _AddHealthRecordScreen(controller: controller),
      ),
    );
    if (saved == true && mounted) {
      await controller.load();
    }
  }
}

class _AddHealthRecordScreen extends StatefulWidget {
  const _AddHealthRecordScreen({required this.controller, this.existingRecord});
  final HealthRecordsController controller;
  final HealthRecord? existingRecord;
  @override
  State<_AddHealthRecordScreen> createState() => _AddHealthRecordScreenState();
}

class _AddHealthRecordScreenState extends State<_AddHealthRecordScreen> {
  final key = GlobalKey<FormState>();
  final title = TextEditingController(), notes = TextEditingController();
  String type = HealthRecordValidator.types.first;
  DateTime? date;
  Uint8List? bytes;
  String? fileName;
  bool saving = false;
  bool get editing => widget.existingRecord != null;

  @override
  void initState() {
    super.initState();
    final record = widget.existingRecord;
    if (record != null) {
      title.text = record.title;
      notes.text = record.notes ?? '';
      type = record.recordType;
      date = record.checkupDate;
    }
  }

  @override
  void dispose() {
    title.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (saving) return;

    String stage = 'opening picker';
    try {
      if (kDebugMode) {
        debugPrint('[MomEase][HealthRecords] Opening file picker');
      }

      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      // User cancelled file selection.
      if (file == null) {
        if (kDebugMode) {
          debugPrint('[MomEase][HealthRecords] File selection cancelled');
        }
        return;
      }

      if (!mounted) return;

      // file_picker 13.x: length() returns int?; size was removed.
      // A null length means the picker could not determine the file size.
      stage = 'checking file size';
      final int? fileSize = await file.length();

      if (!mounted) return;

      if (fileSize == null) {
        MomEaseSnackBar.showError(
          context,
          message: 'Unable to read file size. Please choose another file.',
        );
        return;
      }

      if (fileSize > HealthRecordValidator.maxBytes) {
        MomEaseSnackBar.showError(
          context,
          message: 'File size must not exceed 10 MB.',
        );
        return;
      }

      // Read the selected file asynchronously.
      stage = 'reading bytes';
      final Uint8List data = await file.readAsBytes();

      if (!mounted) return;

      // Validate file extension, size and signature.
      stage = 'validating file';
      final String? error = HealthRecordValidator.file(file.name, data);

      if (error != null) {
        MomEaseSnackBar.showError(context, message: error);
        return;
      }

      setState(() {
        fileName = file.name;
        bytes = data;
      });

      if (kDebugMode) {
        debugPrint('[MomEase][HealthRecords] File selected successfully');
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          '[MomEase][HealthRecords] File selection failed at $stage: '
          '${error.runtimeType}',
        );
        debugPrintStack(stackTrace: stackTrace);
      }

      if (!mounted) return;

      MomEaseSnackBar.showError(
        context,
        message: 'Unable to select file. Please try again.',
      );
    }
  }

  Future<void> _save() async {
    if (saving || !key.currentState!.validate()) return;
    if (!editing && (bytes == null || fileName == null)) {
      MomEaseSnackBar.showError(context, message: 'Please choose a file.');
      return;
    }
    setState(() => saving = true);
    final String? error;
    if (editing) {
      error = await widget.controller.update(
        record: widget.existingRecord!,
        title: title.text,
        recordType: type,
        notes: notes.text,
        checkupDate: date,
      );
    } else {
      error = await widget.controller.upload(
        title: title.text,
        recordType: type,
        fileName: fileName!,
        bytes: bytes!,
        notes: notes.text,
        checkupDate: date,
      );
    }
    if (!mounted) return;
    setState(() => saving = false);
    if (error != null) {
      await MomEaseErrorDialog.show(context, message: error);
      return;
    }
    await MomEaseSuccessDialog.show(
      context,
      title: editing ? 'Record Updated!' : 'Record Saved!',
      message: editing
          ? 'Your health record has been updated successfully.'
          : 'Your health record has been uploaded successfully.',
    );
    if (mounted) Navigator.pop(context, true);
  }

  static const _navy = Color(0xFF17214A);
  static const _pink = Color(0xFFD91C78);
  static const _muted = Color(0xFF8B8793);
  static const _surface = Color(0xFFFAF7FA);

  InputDecoration _fieldDecoration(String hint, {IconData? icon}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFFA6A0AE), fontSize: 14),
        prefixIcon: icon == null
            ? null
            : Icon(icon, color: const Color(0xFF9D83A7), size: 20),
        filled: true,
        fillColor: _surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 17,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFF0EAF0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _pink, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
      );

  Widget _label(String text, {bool optional = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      children: [
        Text(
          text,
          style: const TextStyle(
            color: _navy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (optional)
          const Text(
            '  Optional',
            style: TextStyle(color: _muted, fontSize: 12),
          ),
      ],
    ),
  );

  Widget _typeOption(String value, IconData icon) {
    final selected = type == value;
    return InkWell(
      onTap: saving ? null : () => setState(() => type = value),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFEDF5) : _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFFECA3C8) : const Color(0xFFF0EAF0),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: selected ? _pink : const Color(0xFF92849D),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? _pink : _navy,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, size: 16, color: _pink),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseDate() async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: date ?? today,
      firstDate: DateTime(1950),
      lastDate: today,
      builder: (context, child) => Theme(
        data: Theme.of(
          context,
        ).copyWith(colorScheme: const ColorScheme.light(primary: _pink)),
        child: child!,
      ),
    );
    if (selected != null && mounted) setState(() => date = selected);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: SizedBox(
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Center(
                        child: Text(
                          editing ? 'Edit Health Record' : 'Add Health Record',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _navy,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                            color: _navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Form(
                  key: key,
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
                    children: [
                      const Text(
                        'Keep your checkup details together',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Add a report or image to your personal records.',
                        style: TextStyle(color: _muted, fontSize: 13),
                      ),
                      const SizedBox(height: 26),
                      _label('Record title'),
                      TextFormField(
                        controller: title,
                        maxLength: 60,
                        enabled: !saving,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _fieldDecoration(
                          'e.g. 12 Weeks Ultrasound',
                          icon: Icons.edit_note_rounded,
                        ),
                        validator: HealthRecordValidator.title,
                      ),
                      const SizedBox(height: 13),
                      _label('Record type'),
                      Row(
                        children: [
                          Expanded(
                            child: _typeOption(
                              'Ultrasound',
                              Icons.monitor_heart_outlined,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: _typeOption(
                              'Blood Test',
                              Icons.science_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(
                            child: _typeOption(
                              'Medical Report',
                              Icons.description_outlined,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: _typeOption('Other', Icons.folder_outlined),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _label('Date of checkup', optional: true),
                      InkWell(
                        onTap: saving ? null : _chooseDate,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: _surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFF0EAF0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_outlined,
                                color: Color(0xFF9D83A7),
                                size: 21,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  date == null
                                      ? 'Select a date'
                                      : '${date!.day}/${date!.month}/${date!.year}',
                                  style: TextStyle(
                                    color: date == null ? _muted : _navy,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (date != null)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Clear date',
                                  onPressed: saving
                                      ? null
                                      : () => setState(() => date = null),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: _muted,
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: _muted,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      _label('Notes', optional: true),
                      TextFormField(
                        controller: notes,
                        maxLength: 300,
                        maxLines: 3,
                        enabled: !saving,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _fieldDecoration(
                          'Anything you would like to remember?',
                        ),
                        validator: HealthRecordValidator.notes,
                      ),
                      const SizedBox(height: 12),
                      if (!editing) ...[
                        _label('Attachment'),
                        InkWell(
                          onTap: saving ? null : _pick,
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 22,
                            ),
                            decoration: BoxDecoration(
                              color: fileName == null
                                  ? const Color(0xFFFFF6FA)
                                  : const Color(0xFFF7F3FD),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFFF0D7E5),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(
                                    fileName == null
                                        ? Icons.cloud_upload_outlined
                                        : Icons.insert_drive_file_outlined,
                                    color: _pink,
                                    size: 25,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        fileName == null
                                            ? 'Choose a file'
                                            : fileName!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: _navy,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        fileName == null
                                            ? 'PDF, JPG or PNG • Up to 10 MB'
                                            : 'Tap to change attachment',
                                        style: const TextStyle(
                                          color: _muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: _pink,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (editing) ...[
                        _label('Attachment'),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _surface,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Text(
                            'Your existing attachment will be kept unchanged.',
                            style: TextStyle(color: _muted, fontSize: 13),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: _pink,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                    ),
                    child: saving
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            editing ? 'Save Changes' : 'Save Record',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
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

/// Swipe left to reveal actions. A swipe never deletes the record.
class _SwipeRecordCard extends StatefulWidget {
  const _SwipeRecordCard({
    super.key,
    required this.record,
    required this.busy,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.signedUrl,
  });

  final HealthRecord record;
  final bool busy;
  final VoidCallback onView, onEdit, onDelete;
  final Future<String> Function() signedUrl;

  @override
  State<_SwipeRecordCard> createState() => _SwipeRecordCardState();
}

class _SwipeRecordCardState extends State<_SwipeRecordCard> {
  bool open = false;
  double dragDistance = 0;
  late Future<Uint8List?> thumbnail;

  static const navy = Color(0xFF17214A);
  static const grey = Color(0xFF8B8793);

  @override
  void initState() {
    super.initState();
    thumbnail = _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant _SwipeRecordCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record.id != widget.record.id ||
        oldWidget.record.filePath != widget.record.filePath) {
      thumbnail = _loadThumbnail();
    }
  }

  Future<Uint8List?> _loadThumbnail() async {
    try {
      final url = await widget.signedUrl();
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) return null;
      final data = response.bodyBytes;
      if (!widget.record.isPdf) return data;

      // Render only the first PDF page at thumbnail resolution.
      final document = await PdfDocument.openData(data);
      try {
        final page = await document.getPage(1);
        try {
          final rendered = await page.render(
            width: page.width * 0.7,
            height: page.height * 0.7,
            format: PdfPageImageFormat.png,
          );
          return rendered?.bytes;
        } finally {
          await page.close();
        }
      } finally {
        await document.close();
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[MomEase][HealthRecords] Thumbnail unavailable: ${error.runtimeType}',
        );
      }
      return null;
    }
  }

  Color get categoryColor => switch (widget.record.recordType) {
    'Ultrasound' => const Color(0xFFD91C78),
    'Blood Test' => const Color(0xFF647DC9),
    'Medical Report' => const Color(0xFF9362C8),
    _ => const Color(0xFFB17B48),
  };

  Widget _thumbnail() => ClipRRect(
    borderRadius: BorderRadius.circular(11),
    child: Container(
      width: 52,
      height: 52,
      color: categoryColor.withValues(alpha: 0.09),
      child: FutureBuilder<Uint8List?>(
        future: thumbnail,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: categoryColor,
                ),
              ),
            );
          }
          final data = snapshot.data;
          if (data != null && data.isNotEmpty) {
            return Image.memory(
              data,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, error, stackTrace) => _fallbackIcon(),
            );
          }
          return _fallbackIcon();
        },
      ),
    ),
  );

  Widget _fallbackIcon() => Icon(
    widget.record.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
    color: categoryColor,
    size: 25,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => dragDistance = 0,
      onHorizontalDragUpdate: (details) => dragDistance += details.delta.dx,
      onHorizontalDragEnd: (_) {
        if (dragDistance < -30 && !open) setState(() => open = true);
        if (dragDistance > 30 && open) setState(() => open = false);
      },
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFF0EDF0)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: open
                    ? () => setState(() => open = false)
                    : widget.onView,
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Container(width: 5, color: categoryColor),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(11, 12, 12, 12),
                          child: Row(
                            children: [
                              _thumbnail(),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      widget.record.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: navy,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${widget.record.recordType} • ${widget.record.checkupDate == null ? 'Checkup date not provided' : _date(widget.record.checkupDate!)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: grey,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: grey,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: open
                ? Row(
                    children: [
                      const SizedBox(width: 6),
                      _action(
                        Icons.edit_outlined,
                        'Edit',
                        const Color(0xFF647DC9),
                        widget.onEdit,
                      ),
                      const SizedBox(width: 6),
                      _action(
                        Icons.delete_outline_rounded,
                        'Delete',
                        const Color(0xFFD84A62),
                        widget.onDelete,
                      ),
                    ],
                  )
                : const SizedBox(width: 0),
          ),
        ],
      ),
    ),
  );

  Widget _action(
    IconData icon,
    String label,
    Color color,
    VoidCallback action,
  ) => Material(
    color: color.withValues(alpha: 0.10),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: widget.busy ? null : action,
      child: SizedBox(
        width: 58,
        height: 72,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}
