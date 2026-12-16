
import 'package:health/health.dart';

/// MomEase IoT - Health Connect Service
///
/// Reads Samsung Galaxy Watch health records through:
/// Samsung Health -> Health Connect -> MomEase.
///
/// Read-only integration. Does not modify health records.
class HealthService {
  final Health _health = Health();

  static const List<HealthDataType> _types = [
    HealthDataType.HEART_RATE,
    HealthDataType.STEPS,
    HealthDataType.SLEEP_ASLEEP,
  ];

  static const List<HealthDataAccess> _permissions = [
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
  ];

  /// Configure the Android Health Connect backend.
  Future<void> initialize() async {
    await _health.configure();
  }

  /// Request user permission to read health records.
  Future<bool> requestPermissions() async {
    return await _health.requestAuthorization(
      _types,
      permissions: _permissions,
    );
  }

  /// Read heart rate samples from the last 24 hours.
  Future<List<HealthDataPoint>> getHeartRate() async {
    final end = DateTime.now();
    final start = end.subtract(const Duration(hours: 24));

    final records = await _health.getHealthDataFromTypes(
      startTime: start,
      endTime: end,
      types: [HealthDataType.HEART_RATE],
    );

    records.sort((a, b) => b.dateFrom.compareTo(a.dateFrom));
    return records;
  }

  /// Read today's step count.
  Future<int?> getTodaySteps() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);

    return await _health.getTotalStepsInInterval(start, now);
  }

  /// Read sleep records from the last 7 days.
  Future<List<HealthDataPoint>> getSleepData() async {
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: 7));

    return await _health.getHealthDataFromTypes(
      startTime: start,
      endTime: end,
      types: [HealthDataType.SLEEP_ASLEEP],
    );
  }
}
