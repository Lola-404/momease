import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/confinement_models.dart';
import 'confinement_logger.dart';

class ConfinementController {
  final SupabaseClient _db = Supabase.instance.client;

  Future<T> _logged<T>(String action, Future<T> Function() operation) async {
    ConfinementLogger.info(action, 'Started');
    try {
      final result = await operation();
      ConfinementLogger.success(action, 'Completed');
      return result;
    } catch (error, stack) {
      ConfinementLogger.error(action, error, stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> dashboard() =>
      _logged('DASHBOARD.LOAD', () async {
        final value = await _db.rpc('conf_provider_dashboard');
        return Map<String, dynamic>.from(value as Map);
      });

  Future<List<ConfinementPackage>> packages() => _logged(
    'PACKAGE.LIST',
    () async {
      final response = await _db.rpc('conf_provider_packages');
      final rows = response as List<dynamic>;
      final result = rows
          .map(
            (row) => ConfinementPackage.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
      ConfinementLogger.info(
        'PACKAGE.LIST',
        'Loaded ${result.length} record(s)',
      );
      return result;
    },
  );

  Future<List<ConfinementBooking>> bookings() =>
      _logged('BOOKING.LIST', () async {
        final rows = await _db.rpc('conf_provider_bookings') as List;
        final result = rows
            .map(
              (e) => ConfinementBooking.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList();
        ConfinementLogger.info(
          'BOOKING.LIST',
          'Loaded ${result.length} record(s)',
        );
        return result;
      });

  Future<void> savePackage({
    String? id,
    required String name,
    required String description,
    required double price,
    required int duration,
    required int capacity,
    required DateTime from,
    required DateTime until,
    required String services,
    required String availability,
    required String status,
  }) => _logged(id == null ? 'PACKAGE.CREATE' : 'PACKAGE.UPDATE', () async {
    await _db.rpc(
      'conf_package_save',
      params: {
        'p_id': id,
        'p_name': name,
        'p_description': description,
        'p_price': price,
        'p_duration': duration,
        'p_capacity': capacity,
        'p_from': _date(from),
        'p_until': _date(until),
        'p_services': services,
        'p_availability': availability,
        'p_status': status,
      },
    );
  });

  Future<void> removePackage(String id, {bool permanent = false}) =>
      _logged(permanent ? 'PACKAGE.DELETE' : 'PACKAGE.ARCHIVE', () async {
        await _db.rpc(
          'conf_package_archive',
          params: {'p_id': id, 'p_permanent': permanent},
        );
      });

  Future<void> updateBooking(String id, String status, {String? reason}) =>
      _logged('BOOKING.STATUS_UPDATE', () async {
        ConfinementLogger.info(
          'BOOKING.STATUS_UPDATE',
          'Requested transition to $status',
        );
        await _db.rpc(
          'conf_provider_update_booking',
          params: {'p_booking': id, 'p_status': status, 'p_reason': reason},
        );
      });

  // Called only from future pregnant-woman booking flow.
  Future<String> createPregnantBooking(String packageId, DateTime start) =>
      _logged('BOOKING.CREATE', () async {
        final id = await _db.rpc(
          'conf_booking_create',
          params: {'p_package': packageId, 'p_start': _date(start)},
        );
        return id.toString();
      });

  // DEMO SIMULATION ONLY: not proof of real payment.
  Future<void> confirmDemoPayment(String bookingId) =>
      _logged('PAYMENT.DEMO_CONFIRM', () async {
        ConfinementLogger.info(
          'PAYMENT.DEMO_CONFIRM',
          'Demo simulation only; no real funds transferred',
        );
        await _db.rpc(
          'conf_demo_confirm_payment',
          params: {'p_booking': bookingId},
        );
      });

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
