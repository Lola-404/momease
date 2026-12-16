import 'package:flutter/foundation.dart';
import '../services/doctor_service.dart';

class DoctorController extends ChangeNotifier {
  final DoctorService service;
  DoctorController({DoctorService? service}) : service = service ?? DoctorService();
  bool loading = false;
  List<DoctorBranch> branches = [];
  List<DoctorRecord> doctors = [];
  String? error;
  Future<T> _run<T>(Future<T> Function() action) async {
    if (loading) throw const DoctorServiceException('Please wait for the current request.');
    loading = true; error = null; notifyListeners();
    try { return await action(); }
    on DoctorServiceException catch (e) { error = e.message; rethrow; }
    finally { loading = false; notifyListeners(); }
  }
  Future<void> load() => _run(() async {
    final results = await Future.wait<dynamic>([service.branches(), service.doctors()]);
    branches = results[0] as List<DoctorBranch>;
    doctors = results[1] as List<DoctorRecord>;
    debugPrint('[DoctorController] Loaded ${doctors.length} doctor records.');
  });
  Future<Map<String, dynamic>> create(Map<String, dynamic> data) => _run(() async {
    final validation = specialisation(data['specialisation']?.toString());
    if (validation != null) throw DoctorServiceException(validation);
    final result = await service.create(data);
    doctors = await service.doctors();
    debugPrint('[DoctorController] Doctor created successfully.');
    return result;
  });
  Future<void> update(Map<String, dynamic> data) => _run(() async {
    final validation = specialisation(data['specialisation']?.toString());
    if (validation != null) throw DoctorServiceException(validation);
    await service.update(data);
    doctors = await service.doctors();
    debugPrint('[DoctorController] Doctor updated.');
  });
  Future<void> status(String id, bool active) => _run(() async {
    await service.setStatus(id, active);
    doctors = await service.doctors();
    debugPrint('[DoctorController] Doctor status updated.');
  });
  static String? name(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 2 || v.length > 100) return 'Enter a name (2–100 characters).';
    return null;
  }
  static String? email(String? value) {
    final v = (value ?? '').trim();
    if (v.length > 254 || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v)) return 'Enter a valid email address.';
    return null;
  }
  static String? phone(String? value) {
    if (!RegExp(r'^\+?[0-9 ()-]{7,20}$').hasMatch((value ?? '').trim())) return 'Enter a valid contact number.';
    return null;
  }
  static const List<String> specialisations = [
    'Obstetrics & Gynaecology (O&G)',
    'Maternal-Fetal Medicine',
    'Endocrinology',
    'Psychiatry',
    'Family Medicine',
  ];
  static String? specialisation(String? value) {
    if (!specialisations.contains(value)) return 'Select a valid specialisation.';
    return null;
  }
}
