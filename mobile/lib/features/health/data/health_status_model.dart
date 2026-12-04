import 'package:tunas_mekar_jaya/features/health/domain/health_status.dart';

/// DTO parsing respons `HealthResponse` sesuai `docs/api/openapi.json`.
class HealthStatusModel extends HealthStatus {
  const HealthStatusModel({
    required super.service,
    required super.version,
    required super.timestamp,
  });

  factory HealthStatusModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Payload health tidak memiliki objek data.');
    }

    final service = data['service'];
    final version = data['version'];
    final timestamp = data['timestamp'];

    if (service is! String || version is! String || timestamp is! String) {
      throw const FormatException('Struktur data health tidak sesuai kontrak OpenAPI.');
    }

    return HealthStatusModel(
      service: service,
      version: version,
      timestamp: timestamp,
    );
  }
}
