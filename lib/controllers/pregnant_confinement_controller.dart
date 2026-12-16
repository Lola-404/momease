import 'package:material_ui/material_ui.dart';
import '../services/pregnant_confinement_service.dart';

class PregnantConfinementController {
  final _service = PregnantConfinementService();
  Future<T> _run<T>(String action, Future<T> Function() operation) async {
    try { final value = await operation(); debugPrint('[Confinement] event=$action result=success'); return value; }
    catch (e) { debugPrint('[Confinement] event=$action result=error type=${e.runtimeType}'); rethrow; }
  }
  Future<List<Map<String, dynamic>>> centres() => _run('browse', _service.centres);
  Future<List<Map<String, dynamic>>> bookings() => _run('bookings', _service.bookings);
  Future<String> create(String package, DateTime start) => _run('create', () => _service.create(package, date(start)));
  Future<void> cancel(String id) => _run('cancel_unpaid', () => _service.cancel(id));
  Future<Map<String, dynamic>> paypal(String id, String action) => _run('payment_$action', () => _service.paypal(id, action));
  static String date(DateTime value) => '${value.year.toString().padLeft(4,'0')}-${value.month.toString().padLeft(2,'0')}-${value.day.toString().padLeft(2,'0')}';
}
