import 'package:flutter_test/flutter_test.dart';
import '../lib/services/iot_trained_model.dart';
import '../lib/services/pregnancy_care_service.dart';
import '../lib/services/education_post_links.dart';

void main() {
  test('UT-01: Normal Risk Prediction', () {
    final flags = IotTrainedModel.predict(80, 480, 6000);
    expect(flags, [false, false, false]);
    expect(IotTrainedModel.level(flags), 'Normal');
  });

  test('UT-02: Moderate Risk Prediction', () {
    final one = IotTrainedModel.predict(120, 480, 6000);
    final two = IotTrainedModel.predict(120, 150, 6000);
    expect(one, [true, false, false]);
    expect(two, [true, true, false]);
    expect(IotTrainedModel.level(one), 'Moderate Risk');
    expect(IotTrainedModel.level(two), 'Moderate Risk');
  });

  test('UT-03: High Risk Prediction', () {
    final flags = IotTrainedModel.predict(120, 150, 300);
    expect(flags, [true, true, true]);
    expect(IotTrainedModel.level(flags), 'High Risk');
  });

  test('UT-04: Heart Rate Boundary Validation', () {
    final values = [30.0, 48.0, 49.0, 110.0, 111.0, 220.0];
    expect(values.map((v) => IotTrainedModel.predict(v, 480, 6000)![0]).toList(),
        [true, true, false, false, true, true]);
  });

  test('UT-05: Sleep Duration Boundary Validation', () {
    final values = [1, 57, 58, 108, 109, 177, 178, 179, 180, 181, 614, 615, 616, 617, 1440];
    expect(values.map((v) => IotTrainedModel.predict(80, v, 6000)![1]).toList(),
        [true, true, false, false, true, true, false, false, true, false, false, true, false, true, true]);
  });

  test('UT-06: Daily Step Count Boundary Validation', () {
    final values = [0, 540, 541, 22043, 22044, 22057, 22058, 22076, 22077, 100000];
    expect(values.map((v) => IotTrainedModel.predict(80, 480, v)![2]).toList(),
        [true, true, false, false, true, true, false, false, true, true]);
  });

  test('UT-07: Invalid and Missing Input Validation', () {
    final inputs = [
      IotTrainedModel.predict(null, 480, 6000),
      IotTrainedModel.predict(double.nan, 480, 6000),
      IotTrainedModel.predict(double.infinity, 480, 6000),
      IotTrainedModel.predict(29, 480, 6000),
      IotTrainedModel.predict(221, 480, 6000),
      IotTrainedModel.predict(80, null, 6000),
      IotTrainedModel.predict(80, 0, 6000),
      IotTrainedModel.predict(80, 1441, 6000),
      IotTrainedModel.predict(80, 480, null),
      IotTrainedModel.predict(80, 480, -1),
      IotTrainedModel.predict(80, 480, 100001),
    ];
    for (final flags in inputs) {
      expect(flags, isNull);
      expect(IotTrainedModel.level(flags), 'Insufficient Data');
    }
  });

  test('UT-08: Pregnancy Stage Calculation', () {
    final today = DateTime.utc(2026, 12, 9);
    PregnancyCareData atWeek(int week) => PregnancyCareData(
        today.add(Duration(days: 280 - week * 7)), today);
    final care = atWeek(20);
    expect(care.week, 20);
    expect(care.stage, 'Second Trimester');
    expect(care.progress, 0.5);
    expect(atWeek(13).stage, 'First Trimester');
    expect(atWeek(14).stage, 'Second Trimester');
    expect(atWeek(27).stage, 'Second Trimester');
    expect(atWeek(28).stage, 'Third Trimester');
    final missing = PregnancyCareData(null, today);
    expect(missing.week, isNull);
    expect(missing.stage, 'Not available');
    expect(missing.progress, isNull);
  });

  test('UT-09: Learning Resource URL Validation', () {
    const id = '00000000-0000-4000-8000-000000000001';
    final internal = EducationPostLinks.internalUri(id);
    expect(EducationPostLinks.resourceIdFromUri(internal), id);
    expect(EducationPostLinks.resourceIdFromText('Read this: $internal'), id);
    expect(EducationPostLinks.resourceIdFromText('io.momease.app://learn/not-an-id'), isNull);
    expect(EducationPostLinks.resourceIdFromUri(Uri.parse('https://example.invalid/learn/$id')), isNull);
    expect(EducationPostLinks.resourceIdFromUri(Uri.parse('$internal?test=1')), isNull);
    final external = EducationPostLinks.externalUri(id);
    if (EducationPostLinks.externalShareReady) {
      expect(external, isNotNull);
      expect(EducationPostLinks.resourceIdFromUri(external!), id);
    } else {
      expect(external, isNull);
    }
  });
}
