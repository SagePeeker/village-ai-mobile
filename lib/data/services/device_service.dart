import 'dart:async';
import 'package:flutter/services.dart';
import '../../domain/models/device_profile.dart';

class DeviceService {
  DeviceService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('dev.villageai/device');

  final MethodChannel _channel;
  final StreamController<int> _pressureController =
      StreamController<int>.broadcast();

  Stream<int> get memoryPressureEvents => _pressureController.stream;

  void attachListeners() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onMemoryPressure') {
        final args = call.arguments as Map?;
        final level = (args?['level'] as int?) ?? 10;
        _pressureController.add(level);
      }
    });
  }

  Future<DeviceProfile> getDeviceProfile() async {
    try {
      final raw =
          await _channel.invokeMapMethod<String, dynamic>('getDeviceProfile');
      if (raw == null) return DeviceProfile.fallback;
      return DeviceProfile(
        totalRamMb: (raw['totalRamMb'] as num?)?.toInt() ?? 5760,
        availableRamMb: (raw['availableRamMb'] as num?)?.toInt() ?? 2800,
        lowMemory: (raw['lowMemory'] as bool?) ?? false,
        freeStorageMb: (raw['freeStorageMb'] as num?)?.toInt() ?? 12000,
        totalStorageMb: (raw['totalStorageMb'] as num?)?.toInt() ?? 128000,
        cpuCores: (raw['cpuCores'] as num?)?.toInt() ?? 8,
        abi: (raw['abi'] as String?) ?? 'arm64-v8a',
        deviceModel: (raw['deviceModel'] as String?) ?? 'Android Device',
        androidVersion: (raw['androidVersion'] as String?) ?? '14',
        thermalStatus: (raw['thermalStatus'] as num?)?.toInt() ?? 0,
      );
    } on MissingPluginException {
      return DeviceProfile.fallback;
    } catch (_) {
      return DeviceProfile.fallback;
    }
  }

  Future<Map<String, dynamic>?> pickAndImportGguf() async {
    final raw =
        await _channel.invokeMapMethod<String, dynamic>('pickAndImportGguf');
    return raw;
  }

  Future<int> getThermalStatus() async {
    try {
      return await _channel.invokeMethod<int>('getThermalStatus') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  void dispose() {
    _pressureController.close();
  }
}
