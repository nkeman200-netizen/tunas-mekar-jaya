import 'package:equatable/equatable.dart';

class HealthStatus extends Equatable {
  const HealthStatus({
    required this.service,
    required this.version,
    required this.timestamp,
  });

  final String service;
  final String version;
  final String timestamp;

  @override
  List<Object?> get props => [service, version, timestamp];
}
