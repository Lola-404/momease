// Generated from fitted IsolationForest models. PMData wearable screening prototype; not clinically validated.
// Integer-domain predictions exported exactly; no Python runtime needed.
class IotTrainedModel {
  static const List<List<int>> _heart = [[30, 48], [111, 220]];
  static const List<List<int>> _sleep = [[1, 57], [109, 177], [180, 180], [615, 615], [617, 1440]];
  static const List<List<int>> _steps = [[0, 540], [22044, 22057], [22077, 100000]];
  static bool _flag(int v, List<List<int>> runs) => runs.any((r) => v >= r[0] && v <= r[1]);
  static List<bool>? predict(double? heart, int? sleep, int? steps) {
    if (heart == null || !heart.isFinite || heart < 30 || heart > 220 ||
        sleep == null || sleep < 1 || sleep > 1440 || steps == null || steps < 0 || steps > 100000) {
      return null;
    }
    return [_flag(heart.round(), _heart), _flag(sleep, _sleep), _flag(steps, _steps)];
  }
  static String level(List<bool>? flags) {
    if (flags == null) return 'Insufficient Data';
    final score = flags.where((v) => v).length;
    return score == 0 ? 'Normal' : score == 3 ? 'High Risk' : 'Moderate Risk';
  }
}
