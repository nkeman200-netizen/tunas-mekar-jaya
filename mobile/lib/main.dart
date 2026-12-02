import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/app.dart';
import 'package:tunas_mekar_jaya/core/network/dio_client.dart';
import 'package:tunas_mekar_jaya/features/health/data/health_repository_impl.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final dioClient = DioClient();
  final healthRepository = HealthRepositoryImpl(dioClient.dio);

  runApp(TunasMekarJayaApp(healthRepository: healthRepository));
}
