import 'dart:math' as math;

/// Phone memory tier calibrated against real Android reported total RAM.
/// (A "6 GB" phone typically reports 5,400-5,900 MB after kernel/GPU carve-outs.)
enum RamTier {
  eco6gb,
  balanced8gb,
  pro12gb,
}

extension RamTierLabel on RamTier {
  int get rank => switch (this) {
        RamTier.eco6gb => 0,
        RamTier.balanced8gb => 1,
        RamTier.pro12gb => 2,
      };

  String get title => switch (this) {
        RamTier.eco6gb => '6 GB Eco Safe',
        RamTier.balanced8gb => '8 GB Balanced',
        RamTier.pro12gb => '12 GB+ Pro',
      };

  String get minMemoryLabel => switch (this) {
        RamTier.eco6gb => 'Fits 6 GB+ RAM',
        RamTier.balanced8gb => 'Needs 8 GB+ memory',
        RamTier.pro12gb => 'Needs 12 GB+ memory',
      };

  String get subtitle => switch (this) {
        RamTier.eco6gb =>
          'Runs 4B-class Bonsai 2 & LFM3 with strict one-model-at-a-time memory safety so your phone stays cool.',
        RamTier.balanced8gb =>
          'Unlocks Gemma 4 E2B, Phi-4 Mini, Nemotron 3 Nano, NeoHorse-1 & Qwen3.8 4B.',
        RamTier.pro12gb =>
          'Unlocks Qwen3.5 4B, Gemma 4 E4B, Nemotron 3.5 Bolt E4B & longer memory.',
      };
}

enum KvPreset { q8, q4, f16 }

extension KvPresetInfo on KvPreset {
  String get label => switch (this) {
        KvPreset.q8 => 'Q8 (Half RAM)',
        KvPreset.q4 => 'Q4 (Quarter RAM)',
        KvPreset.f16 => 'F16 (Default)',
      };
}

class DeviceProfile {
  const DeviceProfile({
    required this.totalRamMb,
    required this.availableRamMb,
    required this.lowMemory,
    required this.freeStorageMb,
    this.totalStorageMb = 128000,
    required this.cpuCores,
    required this.abi,
    required this.deviceModel,
    required this.androidVersion,
    required this.thermalStatus,
  });

  final int totalRamMb;
  final int availableRamMb;
  final bool lowMemory;
  final int freeStorageMb;
  final int totalStorageMb;
  final int cpuCores;
  final String abi;
  final String deviceModel;
  final String androidVersion;
  final int thermalStatus; // 0=none, 1=light, 2=moderate, 3=severe+

  double get totalRamGb => totalRamMb / 1024.0;
  double get freeStorageGb => freeStorageMb / 1024.0;
  double get totalStorageGb => totalStorageMb / 1024.0;

  /// Safe budget left for model weights + KV cache + compute buffer.
  int get safeModelRamBudgetMb {
    if (totalRamMb <= 6400) return 1950;
    if (totalRamMb <= 9200) return 3200;
    return 4900;
  }

  RamTier get tier {
    if (totalRamMb <= 6400) return RamTier.eco6gb;
    if (totalRamMb <= 9200) return RamTier.balanced8gb;
    return RamTier.pro12gb;
  }

  int recommendedThreads({bool throttleForHeat = false}) {
    final base = math.min(4, math.max(2, cpuCores - 2));
    if (throttleForHeat || thermalStatus >= 2) {
      return math.max(2, base - 1);
    }
    return base;
  }

  int recommendedContextSize({required bool ecoMode}) {
    if (ecoMode || tier == RamTier.eco6gb) return 2048;
    if (tier == RamTier.balanced8gb) return 3072;
    return 4096;
  }

  KvPreset recommendedKvPreset({required bool ecoMode}) {
    if (tier == RamTier.eco6gb || ecoMode) return KvPreset.q8;
    if (tier == RamTier.balanced8gb) return KvPreset.q8;
    return KvPreset.f16;
  }

  String get thermalLabel => switch (thermalStatus) {
        0 => 'Cool',
        1 => 'Warm',
        2 => 'Hot (Auto-slowing)',
        _ => 'Very Hot (Throttled)',
      };

  static const fallback = DeviceProfile(
    totalRamMb: 5760,
    availableRamMb: 2800,
    lowMemory: false,
    freeStorageMb: 12000,
    totalStorageMb: 128000,
    cpuCores: 8,
    abi: 'arm64-v8a',
    deviceModel: 'Android Device',
    androidVersion: '14',
    thermalStatus: 0,
  );
}
