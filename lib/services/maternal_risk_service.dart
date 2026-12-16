import 'dart:convert';

import 'package:http/http.dart' as http;

class MaternalRiskResult {
  final String riskLevel;
  final Map<String, double> probabilities;
  final String model;
  final String usage;

  const MaternalRiskResult({
    required this.riskLevel,
    required this.probabilities,
    required this.model,
    required this.usage,
  });

  factory MaternalRiskResult.fromJson(Map<String, dynamic> json) {
    final raw = json['class_probabilities'] as Map<String, dynamic>;

    return MaternalRiskResult(
      riskLevel: json['risk_level'] as String,
      probabilities: raw.map(
        (key, value) => MapEntry(key, (value as num).toDouble()),
      ),
      model: json['model'] as String,
      usage: json['usage'] as String,
    );
  }
}

class MaternalRiskService {
  // Android emulator: http://10.0.2.2:8000
  // Physical Android phone: use your PC's local Wi-Fi IPv4 address.
  final String baseUrl;

  const MaternalRiskService({required this.baseUrl});

  Future<MaternalRiskResult> predict({
    required int age,
    required double systolicBP,
    required double diastolicBP,
    required double bloodSugar,
    required double bodyTemp,
    required double heartRate,
  }) async {
    final uri = Uri.parse('$baseUrl/predict');

    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'Age': age,
            'SystolicBP': systolicBP,
            'DiastolicBP': diastolicBP,
            'BS': bloodSugar,
            'BodyTemp': bodyTemp,
            'HeartRate': heartRate,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Prediction failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return MaternalRiskResult.fromJson(decoded);
  }
}
