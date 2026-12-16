import 'package:material_ui/material_ui.dart';
import '../../utils/app_styles.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/snackbar.dart';
import '../../controllers/doctor_controller.dart';
import '../../services/doctor_service.dart';

/// Use as a route from your existing Clinic Admin dashboard.
class ClinicAdminDoctorScreen extends StatefulWidget {
  const ClinicAdminDoctorScreen({super.key});
  @override State<ClinicAdminDoctorScreen> createState() => _ClinicAdminDoctorScreenState();
}
class _ClinicAdminDoctorScreenState extends State<ClinicAdminDoctorScreen> {
  final controller = DoctorController();
  final search = TextEditingController();
  int? branchFilter;
  String sortOrder = 'Name A–Z';
  String statusFilter = 'All';
  @override void initState() {
    super.initState();
    controller.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }
  void _refresh() { if (mounted) setState(() {}); }
  Future<void> _load() async {
    try { await controller.load(); }
    on DoctorServiceException catch (e) {
      if (mounted) await MomEaseErrorDialog.show(context, message: e.message);
    }
  }
  @override void dispose() {
    controller.removeListener(_refresh); controller.dispose(); search.dispose(); super.dispose();
  }
  Future<void> _edit([DoctorRecord? doctor]) async {
    if (controller.loading) return;
    if (controller.branches.isEmpty) {
      MomEaseSnackBar.showError(context, message: 'No active hospital branches loaded. Please refresh.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _DoctorForm(controller: controller, doctor: doctor),
    ));
    if (mounted) setState(() {});
  }
  Future<void> _status(DoctorRecord doctor) async {
    final next = doctor.status != 'active';
    final confirmed = await MomEaseConfirmationDialog.show(context,
      title: next ? 'Activate Doctor?' : 'Deactivate Doctor?',
      message: next ? 'Allow this doctor to access MomEase?' : 'Block this doctor from signing in to MomEase?',
      confirmText: next ? 'Activate' : 'Deactivate', isDestructive: !next);
    if (!confirmed || !mounted) return;
    try {
      await controller.status(doctor.userId, next);
      if (mounted) MomEaseSnackBar.showSuccess(context, message: 'Doctor status updated.');
    } on DoctorServiceException catch (e) {
      if (mounted) await MomEaseErrorDialog.show(context, message: e.message);
    }
  }
  @override Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
    final effectiveBranch = controller.branches.any((b) => b.id == branchFilter) ? branchFilter : null;
    final visible = controller.doctors.where((d) =>
      (effectiveBranch == null || d.branchId == effectiveBranch) &&
      (statusFilter == 'All' || d.status == statusFilter.toLowerCase()) &&
      [d.name, d.email, d.hospital, d.specialisation, d.status]
        .any((v) => v.toLowerCase().contains(query))).toList();
    visible.sort((a,b) {
      final name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (sortOrder == 'Name Z–A') return -name;
      if (sortOrder == 'Hospital branch') {
        final branch = a.hospital.toLowerCase().compareTo(b.hospital.toLowerCase());
        return branch == 0 ? name : branch;
      }
      return name;
    });
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _doctorAppBar(context, 'Doctor Management'),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: RefreshIndicator(onRefresh: _load, child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          children: [
            AppStyles.primaryActionButton(label: '+ Add New Doctor',
              onPressed: controller.loading ? null : () => _edit()),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(color: const Color(0xFFF7F6F9), borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFE9E5EB)),
                boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 8, offset: Offset(0,3))]),
              child: TextField(controller: search, onChanged: (_) => setState(() {}),
                decoration: InputDecoration(hintText: 'Search doctors...', hintStyle: const TextStyle(color: Color(0xFF8B8793), fontSize: 14),
                  suffixIcon: search.text.isEmpty ? const Icon(Icons.search_rounded, color: Color(0xFF8B8793)) : IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close_rounded), onPressed: () => setState(search.clear)),
                  border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                  filled: false, contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15))),
            ),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final status in ['All', 'Active', 'Inactive'])
                ChoiceChip(label: Text(status), selected: statusFilter == status,
                  showCheckmark: false, selectedColor: const Color(0xFFFCE4F0),
                  backgroundColor: const Color(0xFFFCF9FB),
                  labelStyle: TextStyle(color: statusFilter == status ? const Color(0xFFD91C78) : const Color(0xFF17214A), fontWeight: FontWeight.w600),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  side: BorderSide(color: statusFilter == status ? const Color(0xFFE9B6D1) : const Color(0xFFE9E2E7)),
                  onSelected: (_) => setState(() => statusFilter = status)),
            ]),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, constraints) {
              final branch = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Hospital Branch', style: _doctorLabel), const SizedBox(height: 6),
                DropdownButtonFormField<int>(key: ValueKey(effectiveBranch), isExpanded: true, initialValue: effectiveBranch ?? 0,
                  decoration: _filterInput('All branches'),
                  items: [const DropdownMenuItem<int>(value: 0, child: Text('All branches', overflow: TextOverflow.ellipsis)), ...controller.branches.map((b) => DropdownMenuItem<int>(value: b.id, child: Text(b.name, overflow: TextOverflow.ellipsis)))],
                  onChanged: (value) => setState(() => branchFilter = value == 0 ? null : value)),
              ]);
              final sort = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Sort by', style: _doctorLabel), const SizedBox(height: 6),
                DropdownButtonFormField<String>(isExpanded: true, initialValue: sortOrder,
                  decoration: _filterInput('Sort by'),
                  items: ['Name A–Z', 'Name Z–A', 'Hospital branch'].map((v) => DropdownMenuItem(value: v, child: Text(v, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) { if (v != null) setState(() => sortOrder = v); }),
              ]);
              if (constraints.maxWidth < 300 || MediaQuery.textScalerOf(context).scale(14) > 18) {
                return Column(children: [branch, const SizedBox(height: 10), sort]);
              }
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: branch), const SizedBox(width: 10), Expanded(child: sort)]);
            }),
            const SizedBox(height: 18),
            Text('Doctors (${visible.length})', style: AppStyles.sectionTitle),
            const SizedBox(height: 12),
            if (controller.loading) const Center(child: Padding(
              padding: EdgeInsets.all(18), child: CircularProgressIndicator())),
            if (!controller.loading && visible.isEmpty)
              Padding(padding: const EdgeInsets.all(28), child: Center(
                child: Text(query.isEmpty && effectiveBranch == null && statusFilter == 'All' ? 'No doctor accounts yet.' : 'No matching doctor found.',
                  style: AppStyles.inputText))),
            for (final d in visible) Card(
              color: const Color(0xFFFFF9FC), margin: const EdgeInsets.only(bottom: 12), elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFEFE3EB))),
              child: Padding(padding: const EdgeInsets.all(14), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.name, style: AppStyles.sectionTitle),
                  const SizedBox(height: 7),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _doctorTag(d.status == 'active' ? 'Active' : 'Inactive', d.status == 'active' ? const Color(0xFFD9F4EE) : const Color(0xFFFCE5E8), d.status == 'active' ? const Color(0xFF176E64) : const Color(0xFFB42D46)),
                    if (d.specialisation.trim().isNotEmpty) _doctorTag(d.specialisation, const Color(0xFFF0E7F8), const Color(0xFF725096)),
                  ]),
                  const SizedBox(height: 9),
                  Text(d.email, style: AppStyles.helperText),
                  const SizedBox(height: 5),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.local_hospital_outlined, size: 15, color: Color(0xFF8B8793)), const SizedBox(width: 5), Expanded(child: Text(d.hospital, style: AppStyles.helperText))]),
                ])),
                const SizedBox(width: 4),
                Column(children: [
                  IconButton(tooltip: 'Edit doctor', onPressed: controller.loading ? null : () => _edit(d), icon: const Icon(Icons.edit_outlined, color: Color(0xFF7955A1), size: 21)),
                  IconButton(tooltip: d.status == 'active' ? 'Deactivate doctor' : 'Activate doctor', onPressed: controller.loading ? null : () => _status(d), icon: Icon(d.status == 'active' ? Icons.block_rounded : Icons.check_circle_outline_rounded, color: d.status == 'active' ? const Color(0xFFC03950) : const Color(0xFF238A73), size: 21)),
                ]),
              ]))),
          ],
        )),
      ))),
    );
  }
}

class _DoctorForm extends StatefulWidget {
  final DoctorController controller;
  final DoctorRecord? doctor;
  const _DoctorForm({required this.controller, this.doctor});
  @override State<_DoctorForm> createState() => _DoctorFormState();
}
class _DoctorFormState extends State<_DoctorForm> {
  final keyForm = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.doctor?.name ?? '');
  late final email = TextEditingController(text: widget.doctor?.email ?? '');
  late final phone = TextEditingController(text: widget.doctor?.phone ?? '');
  String? selectedSpecialisation;
  int? branchId;
  bool submitting = false;
  @override void initState() {
    super.initState(); branchId = widget.doctor?.branchId;
    final existing = widget.doctor?.specialisation.trim();
    selectedSpecialisation = DoctorController.specialisations.contains(existing)
        ? existing : null;
  }
  @override void dispose() { name.dispose(); email.dispose(); phone.dispose(); super.dispose(); }
  Widget field(String label, TextEditingController value, IconData icon,
    String? Function(String?) validate, {bool readOnly = false, TextInputType? keyboard}) =>
    Padding(padding: const EdgeInsets.only(bottom: 18), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [Expanded(child: Text(label, style: _doctorLabel)),
          if (readOnly) const Icon(Icons.lock_outline_rounded, size: 15, color: Color(0xFF8B8793)),
          if (readOnly) const Text(' Read only', style: TextStyle(fontSize: 11, color: Color(0xFF8B8793))),
        ]),
        const SizedBox(height: 9),
        TextFormField(
          controller: value, readOnly: readOnly, enabled: !submitting, validator: validate,
          keyboardType: keyboard, autovalidateMode: AutovalidateMode.onUserInteraction,
          maxLength: label == 'Email Address' ? 254 : label == 'Specialisation' ? 120 : label == 'Full Name' ? 100 : 20,
          style: AppStyles.inputText,
          decoration: _doctorInput(label, icon, readOnly: readOnly),
        ),
      ],
    ));
  Future<void> save() async {
    if (submitting || !keyForm.currentState!.validate()) {
      if (!submitting) MomEaseSnackBar.showError(context, message: 'Please correct the highlighted fields.');
      return;
    }
    if (branchId == null || !widget.controller.branches.any((b) => b.id == branchId)) { MomEaseSnackBar.showError(context, message: 'Please select a hospital branch.'); return; }
    final confirmed = await MomEaseConfirmationDialog.show(context,
      title: widget.doctor == null ? 'Create Doctor?' : 'Save Changes?',
      message: widget.doctor == null ? 'Create a doctor account and generate temporary login details?' : 'Update this doctor account?');
    if (!confirmed || !mounted) return;
    setState(() => submitting = true);
    try {
      final values = <String, dynamic>{
        'full_name': name.text.trim(), 'phone_number': phone.text.trim(),
        'specialisation': selectedSpecialisation!, 'hospital_branch_id': branchId,
      };
      if (widget.doctor == null) {
        final result = await widget.controller.create({...values, 'email': email.text.trim().toLowerCase()});
        if (!mounted) return;
        final temp = result['temporary_password'] as String? ?? '';
        // Do not persist or log this temporary password. Show once to the admin.
        await MomEaseSuccessDialog.show(context, title: 'Doctor Created!',
          message: 'Email: ${email.text.trim()}\nTemporary password: $temp\n\nShare these details securely. This password is displayed only once.');
      } else {
        await widget.controller.update({...values, 'user_id': widget.doctor!.userId});
        if (!mounted) return;
        await MomEaseSuccessDialog.show(context, title: 'Updated!', message: 'Doctor details saved successfully.');
      }
      if (mounted) Navigator.of(context).pop();
    } on DoctorServiceException catch (e) {
      if (mounted) await MomEaseErrorDialog.show(context, message: e.message);
    } finally { if (mounted) setState(() => submitting = false); }
  }
  @override Widget build(BuildContext context) {
    return Scaffold(backgroundColor: Colors.white,
      appBar: _doctorAppBar(context, widget.doctor == null ? 'Add New Doctor' : 'Edit Doctor', busy: submitting),
      body: SafeArea(child: Align(alignment: Alignment.topCenter, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Form(key: keyForm, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Column(children: [
              Container(width: 70, height: 70, decoration: const BoxDecoration(color: Color(0xFFFCE4F0), shape: BoxShape.circle),
                child: const Icon(Icons.medical_services_outlined, size: 34, color: Color(0xFFD91C78))),
              const SizedBox(height: 14),
              Text('Doctor Information', style: AppStyles.pageTitleNavy, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(widget.doctor == null ? 'Enter the doctor’s details to create an account.' : 'Update the doctor’s account details.',
                textAlign: TextAlign.center, style: AppStyles.helperText),
            ])),
            const SizedBox(height: 24),
            Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFFFFFCFD), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFF0E7EC))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [ 
            field('Full Name', name, Icons.person_outline, DoctorController.name),
            field('Email Address', email, Icons.email_outlined, DoctorController.email,
              readOnly: widget.doctor != null, keyboard: TextInputType.emailAddress),
            field('Contact Number', phone, Icons.phone_outlined, DoctorController.phone,
              keyboard: TextInputType.phone),
            const Text('Specialisation', style: _doctorLabel),
            const SizedBox(height: 9),
            DropdownButtonFormField<String>(
              initialValue: selectedSpecialisation,
              isExpanded: true,
              style: AppStyles.inputText,
              decoration: _doctorInput('Select Specialisation', Icons.medical_services_outlined),
              items: DoctorController.specialisations.map((value) =>
                DropdownMenuItem<String>(value: value,
                  child: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
                )).toList(),
              onChanged: submitting ? null : (value) =>
                setState(() => selectedSpecialisation = value),
              validator: DoctorController.specialisation,
              autovalidateMode: AutovalidateMode.onUserInteraction,
            ),
            if (widget.doctor != null &&
                !DoctorController.specialisations.contains(widget.doctor!.specialisation.trim()))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Previous specialisation: ${widget.doctor!.specialisation}. Select an approved specialisation to save.',
                  style: AppStyles.helperText),
              ),
            const SizedBox(height: 18),
            const Text('Hospital Branch', style: _doctorLabel),
            const SizedBox(height: 9),
            DropdownButtonFormField<int>(
              initialValue: widget.controller.branches.any((b) => b.id == branchId) ? branchId : null, isExpanded: true,
              decoration: _doctorInput('Select Hospital Branch', Icons.local_hospital_outlined),
              items: widget.controller.branches.map((b) => DropdownMenuItem<int>(value: b.id,
                child: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis))).toList(),
              onChanged: submitting ? null : (v) => setState(() => branchId = v),
              validator: (v) => v == null || !widget.controller.branches.any((b) => b.id == v) ? 'Select a hospital branch.' : null,
            ),
            ])),
            const SizedBox(height: 26),
            AppStyles.primaryActionButton(label: widget.doctor == null ? 'Create Account' : 'Save Changes',
              isLoading: submitting, onPressed: submitting ? null : save),
          ]))),
      ))),
    );
  }
}


const _doctorLabel = TextStyle(color: Color(0xFF17214A), fontSize: 14, fontWeight: FontWeight.w700);
AppBar _doctorAppBar(BuildContext context, String title, {bool busy = false}) => AppBar(
  backgroundColor: Colors.white, foregroundColor: const Color(0xFF17214A),
  surfaceTintColor: Colors.transparent, elevation: 0, centerTitle: true,
  automaticallyImplyLeading: false,
  leading: IconButton(tooltip: 'Back', onPressed: busy ? null : () => Navigator.of(context).pop(),
    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF17214A), size: 22)),
  title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
);
InputDecoration _doctorInput(String hint, IconData icon, {bool readOnly = false}) {
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: color, width: width));
  return InputDecoration(hintText: hint, hintStyle: const TextStyle(color: Color(0xFFAAA3AA), fontSize: 13),
    prefixIcon: Icon(icon, color: const Color(0xFF8B8793), size: 20),
    filled: true, fillColor: readOnly ? const Color(0xFFF8F6F8) : Colors.white,
    counterText: '', contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    enabledBorder: border(const Color(0xFFE9E2E7)), disabledBorder: border(const Color(0xFFE9E2E7)),
    focusedBorder: border(const Color(0xFFD91C78), 1.5), errorBorder: border(Colors.redAccent), focusedErrorBorder: border(Colors.redAccent, 1.5));
}

Widget _doctorTag(String text, Color background, Color foreground) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
  decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
  child: Text(text, style: TextStyle(color: foreground, fontSize: 11, fontWeight: FontWeight.w600)),
);

InputDecoration _filterInput(String hint) => InputDecoration(
  hintText: hint, filled: true, fillColor: const Color(0xFFFCF9FB),
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE9E2E7))),
  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE9E2E7))),
  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD91C78))),
);
