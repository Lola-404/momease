import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DoctorBranch {
  final int id;
  final String name;
  DoctorBranch.fromJson(Map<String, dynamic> j)
      : id = (j['id'] as num).toInt(), name = j['hospital_name'] as String? ?? '';
}

class DoctorRecord {
  final String userId, name, email, phone, specialisation, status, hospital;
  final int branchId;
  DoctorRecord.fromJson(Map<String, dynamic> j)
      : userId = j['user_id'] as String,
        name = (j['user_accounts'] as Map)['full_name'] as String? ?? '',
        email = (j['user_accounts'] as Map)['email'] as String? ?? '',
        phone = (j['user_accounts'] as Map)['phone_number'] as String? ?? '',
        specialisation = j['specialisation'] as String? ?? '',
        status = (j['user_accounts'] as Map)['status'] as String? ?? 'inactive',
        hospital = (j['hospital_branches'] as Map?)?['hospital_name'] as String? ?? '',
        branchId = (j['hospital_branch_id'] as num).toInt();
}

class DoctorServiceException implements Exception {
  final String message;
  const DoctorServiceException(this.message);
  @override String toString() => message;
}

class DoctorService {
  final SupabaseClient client;
  DoctorService({SupabaseClient? client}) : client = client ?? Supabase.instance.client;

  Future<Map<String, dynamic>> call(String action, [Map<String, dynamic> values = const {}]) async {
    try {
      if (client.auth.currentSession == null) throw const DoctorServiceException('Please log in again.');
      final response = await client.functions.invoke('doctor-admin', body: {'action': action, ...values});
      final raw = response.data;
      if (raw is! Map) throw const DoctorServiceException('Unexpected server response.');
      final data = Map<String, dynamic>.from(raw);
      if (response.status < 200 || response.status >= 300 || data['error'] != null) {
        throw DoctorServiceException(data['error']?.toString() ?? 'Request failed.');
      }
      return data;
    } on DoctorServiceException { rethrow; }
    on FunctionException catch (e) {
      debugPrint('[DoctorService] Function error: ${e.status}');
      final details = e.details;
      if (details is Map && details['error'] is String) throw DoctorServiceException(details['error'] as String);
      throw const DoctorServiceException('Unable to connect to Doctor service.');
    } catch (e) {
      debugPrint('[DoctorService] Request error type: ${e.runtimeType}');
      throw const DoctorServiceException('Network error. Please try again.');
    }
  }

  Future<List<DoctorBranch>> branches() async {
    final data = await call('branches');
    if (data['branches'] is! List) throw const DoctorServiceException('Invalid hospital branch response.');
    return (data['branches'] as List)
        .map((e) => DoctorBranch.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<DoctorRecord>> doctors() async {
    final data = await call('list');
    if (data['doctors'] is! List) throw const DoctorServiceException('Invalid doctor list response.');
    return (data['doctors'] as List)
        .map((e) => DoctorRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> data) async {
    final result = await call('create', data);
    final password = result['temporary_password'];
    if (result['success'] != true || result['role'] != 'doctor' || result['user_id'] is! String || password is! String || password.length < 12) {
      throw const DoctorServiceException('Account creation could not be confirmed. Check the doctor list before retrying.');
    }
    return result;
  }
  Future<void> update(Map<String, dynamic> data) async {
    final result = await call('update', data);
    if (result['success'] != true) throw const DoctorServiceException('Update could not be confirmed. Refresh the list.');
  }
  Future<void> setStatus(String id, bool active) async {
    final result = await call('set_status', {'user_id': id, 'status': active ? 'active' : 'inactive'});
    if (result['success'] != true) throw const DoctorServiceException('Status could not be confirmed. Refresh the list.');
  }
  /// Read the logged-in doctor's own first-login state directly.
  /// The doctor_profiles SELECT RLS policy must allow user_id = auth.uid().
  Future<bool> mustChangePassword() async {
    final user = client.auth.currentUser;
    if (user == null || client.auth.currentSession == null) {
      throw const DoctorServiceException('Please log in again.');
    }

    try {
      final row = await client
          .from('doctor_profiles')
          .select('must_change_password, status')
          .eq('user_id', user.id)
          .single();

      if (row['status'] != 'active') {
        throw const DoctorServiceException(
          'Your doctor account is inactive. Please contact MomEase support.',
        );
      }
      return row['must_change_password'] == true;
    } on DoctorServiceException {
      rethrow;
    } on PostgrestException catch (error) {
      debugPrint(
        '[DoctorService] Doctor state lookup failed: code=${error.code}',
      );
      throw const DoctorServiceException(
        'Unable to load doctor account details. Please try again.',
      );
    } catch (error) {
      debugPrint(
        '[DoctorService] Doctor state lookup failed: type=${error.runtimeType}',
      );
      throw const DoctorServiceException(
        'Unable to check doctor account. Please try again.',
      );
    }
  }
  /// Call only after client.auth.updateUser(password: ...) succeeds.
  Future<void> finishPasswordChange() async {
    if (client.auth.currentUser == null || client.auth.currentSession == null) {
      throw const DoctorServiceException('Please log in again.');
    }
    try {
      final result = await client.rpc('doctor_complete_first_password_change');
      if (result != true) {
        throw const DoctorServiceException('Unable to complete password setup.');
      }
    } on DoctorServiceException {
      rethrow;
    } on PostgrestException catch (error) {
      debugPrint('[DoctorService] Password state update failed: code=${error.code}');
      throw const DoctorServiceException('Password saved, but account setup could not finish. Please try again.');
    } catch (error) {
      debugPrint('[DoctorService] Password state update failed: type=${error.runtimeType}');
      throw const DoctorServiceException('Password saved, but account setup could not finish. Please try again.');
    }
  }
}
