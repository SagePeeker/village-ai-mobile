import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:llamadart/llamadart.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/device_profile.dart';
import '../../domain/models/model_spec.dart';
import '../../domain/models/wheel_note.dart';
import 'device_service.dart';
import 'model_downloader.dart';

class RelayChunk {
  const RelayChunk({this.textDelta = '', this.thinkingDelta = ''});
  final String textDelta;
  final String thinkingDelta;
}

class RelaySettings {
  const RelaySettings({
    this.autoSwitch = true,
    this.ecoMode = true,
    this.useWheels = true,
    this.useSimilarCache = true,
    this.thermalGuard = true,
    this.deepThinking = false, // Fast direct replies by default (Bonsai 2 / LFM3 / Qwen3!)
    this.kvPreset = KvPreset.q8,
    this.preferredFastId = 'bonsai2_2b',
    this.preferredSmartId = 'bonsai2_4b',
    this.manualContextSize = 0,
  });

  final bool autoSwitch;
  final bool ecoMode;
  final bool useWheels;
  final bool useSimilarCache;
  final bool thermalGuard;
  final bool deepThinking;
  final KvPreset kvPreset;
  final String preferredFastId;
  final String preferredSmartId;
  final int manualContextSize;

  RelaySettings copyWith({
    bool? autoSwitch,
    bool? ecoMode,
    bool? useWheels,
    bool? useSimilarCache,
    bool? thermalGuard,
    bool? deepThinking,
    KvPreset? kvPreset,
    String? preferredFastId,
    String? preferredSmartId,
    int? manualContextSize,
  }) =>
      RelaySettings(
        autoSwitch: autoSwitch ?? this.autoSwitch,
        ecoMode: ecoMode ?? this.ecoMode,
        useWheels: useWheels ?? this.useWheels,
        useSimilarCache: useSimilarCache ?? this.useSimilarCache,
        thermalGuard: thermalGuard ?? this.thermalGuard,
        deepThinking: deepThinking ?? this.deepThinking,
        kvPreset: kvPreset ?? this.kvPreset,
        preferredFastId: preferredFastId ?? this.preferredFastId,
        preferredSmartId: preferredSmartId ?? this.preferredSmartId,
        manualContextSize: manualContextSize ?? this.manualContextSize,
      );
}

/// Low-RAM "Relay Switch" engine for 6 GB+ Android phones.
class RelayEngine {
  RelayEngine({
    required this.downloader,
    required this.deviceService,
  }) {
    _memSub = deviceService.memoryPressureEvents.listen((level) {
      if (!_isGenerating && _loadedModelId != null) {
        debugPrint('Village AI: Android memory trim ($level) — unloading idle model.');
        unawaited(unload());
      }
    });
  }

  final ModelDownloader downloader;
  final DeviceService deviceService;

  LlamaEngine? _engine;
  String? _loadedModelId;
  int _loadedCtx = 0;
  KvPreset? _loadedKv;
  bool _isGenerating = false;
  bool _cancelled = false;
  StreamSubscription<int>? _memSub;

  String? get loadedModelId => _loadedModelId;
  bool get isGenerating => _isGenerating;

  ({ModelSpec? spec, bool fellBack}) resolveInstalledModel({
    required BrainRole desiredRole,
    required RelaySettings settings,
    required DeviceProfile device,
  }) {
    final all = downloader.allModels;
    final fastPref = ModelSpec.byId(settings.preferredFastId, extra: downloader.importedModels);
    final smartPref = ModelSpec.byId(settings.preferredSmartId, extra: downloader.importedModels);

    if (desiredRole == BrainRole.fast) {
      if (fastPref != null && downloader.isInstalled(fastPref.id)) {
        return (spec: fastPref, fellBack: false);
      }
      final anyFast = all
          .where((m) => m.role == BrainRole.fast && downloader.isInstalled(m.id))
          .toList();
      if (anyFast.isNotEmpty) return (spec: anyFast.first, fellBack: false);
      if (smartPref != null && downloader.isInstalled(smartPref.id)) {
        return (spec: smartPref, fellBack: true);
      }
    } else {
      if (smartPref != null && downloader.isInstalled(smartPref.id)) {
        return (spec: smartPref, fellBack: false);
      }
      final anySmart = all
          .where((m) => m.role == BrainRole.smart && downloader.isInstalled(m.id))
          .toList()
        ..sort((a, b) => b.estimatedRamMb.compareTo(a.estimatedRamMb));
      if (anySmart.isNotEmpty) return (spec: anySmart.first, fellBack: false);
      if (fastPref != null && downloader.isInstalled(fastPref.id)) {
        return (spec: fastPref, fellBack: true);
      }
    }

    for (final m in all) {
      if (downloader.isInstalled(m.id)) return (spec: m, fellBack: true);
    }
    return (spec: null, fellBack: true);
  }

  List<LlamaChatMessage> buildRelayMessages({
    required List<ChatItem> history,
    required String latestPrompt,
    required WheelSteerResult steer,
  }) {
    final sys = StringBuffer(
      'You are Village AI, a helpful, concise, honest private assistant running offline on the user\'s phone. '
      'Give clear answers in plain everyday English.',
    );

    if (steer.hit) {
      sys.writeln('\n\nRelevant notes from the user\'s Topic Wheels:');
      for (final n in steer.notes) {
        sys.writeln('- [${n.wheel.label} / ${n.title}] ${n.body}');
      }
      sys.writeln('Use these facts directly when relevant.');
    }

    final prior = history.where((m) => !m.isStreaming && m.text.trim().isNotEmpty).toList();
    if (prior.length > 6) {
      final older = prior.sublist(0, prior.length - 6);
      sys.writeln('\nEarlier conversation recap (compact):');
      for (final item in older.take(6)) {
        final role = item.isUser ? 'User' : 'Assistant';
        final snippet = item.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final trimmed = snippet.length > 120 ? '${snippet.substring(0, 120)}…' : snippet;
        sys.writeln('- $role: $trimmed');
      }
    }

    final recent = prior.length > 6 ? prior.sublist(prior.length - 6) : prior;
    final out = <LlamaChatMessage>[
      LlamaChatMessage.fromText(role: LlamaChatRole.system, text: sys.toString()),
    ];
    for (final m in recent) {
      out.add(
        LlamaChatMessage.fromText(
          role: m.isUser ? LlamaChatRole.user : LlamaChatRole.assistant,
          text: m.text,
        ),
      );
    }
    out.add(LlamaChatMessage.fromText(role: LlamaChatRole.user, text: latestPrompt));
    return out;
  }

  KvCacheType _toKvType(KvPreset preset) => switch (preset) {
        KvPreset.q8 => KvCacheType.q8_0,
        KvPreset.q4 => KvCacheType.q4_0,
        KvPreset.f16 => KvCacheType.f16,
      };

  Future<bool> ensureLoaded(
    ModelSpec spec, {
    required RelaySettings settings,
    required DeviceProfile device,
    required void Function(String status) onPhase,
  }) async {
    final targetCtx = settings.manualContextSize > 0
        ? settings.manualContextSize
        : device.recommendedContextSize(ecoMode: settings.ecoMode);
    final targetKv = settings.kvPreset;

    if (_engine != null &&
        _loadedModelId == spec.id &&
        _loadedCtx == targetCtx &&
        _loadedKv == targetKv) {
      return false;
    }

    final swapped = _loadedModelId != null && _loadedModelId != spec.id;
    onPhase(
      swapped
          ? 'Switching smoothly to ${spec.shortName}…'
          : 'Waking ${spec.shortName}…',
    );

    if (_engine != null) {
      await _engine!.unloadModel();
    } else {
      _engine = LlamaEngine(LlamaBackend());
    }

    final thermal = settings.thermalGuard ? await deviceService.getThermalStatus() : 0;
    final threads = device.recommendedThreads(throttleForHeat: thermal >= 2);
    final kvType = _toKvType(targetKv);
    final modelPath = await downloader.pathFor(spec);

    await _engine!.setModel(
      LlamaModel(ModelSource.path(modelPath)),
      params: ModelParams(
        contextSize: targetCtx,
        device: ComputeDevice.cpu,
        gpuLayers: 0,
        numberOfThreads: threads,
        numberOfThreadsBatch: threads,
        useMmap: true,
        useMlock: false,
        flashAttention: kvType == KvCacheType.f16 ? FlashAttention.auto : FlashAttention.enabled,
        cacheTypeK: kvType,
        cacheTypeV: kvType,
      ),
    );

    _loadedModelId = spec.id;
    _loadedCtx = targetCtx;
    _loadedKv = targetKv;
    return swapped;
  }

  Stream<RelayChunk> streamReply({
    required ModelSpec spec,
    required List<LlamaChatMessage> messages,
    required RelaySettings settings,
    required DeviceProfile device,
    required void Function(String status) onPhase,
    int maxTokens = 384,
  }) async* {
    _isGenerating = true;
    _cancelled = false;
    try {
      await ensureLoaded(spec, settings: settings, device: device, onPhase: onPhase);
      if (_cancelled) return;
      onPhase('Writing with ${spec.shortName}…');

      // Benchmarked win: disable hidden thinking by default on mobile so Bonsai 2 / LFM3 / Qwen3
      // answer cleanly in 1.4s-9.5s instead of burning 160 tokens on a blank screen!
      final useThinking = settings.deepThinking && spec.isThinkingModel;
      final tokenCap = useThinking ? (maxTokens + 256) : maxTokens;

      final rawStream = _engine!.create(
        messages,
        params: GenerationParams(
          maxTokens: tokenCap,
          temp: spec.recommendedTemp,
          topK: spec.recommendedTopK,
          topP: 0.9,
          penalty: 1.08,
        ),
        enableThinking: useThinking,
      );

      await for (final chunk in rawStream) {
        if (_cancelled) break;
        final choices = chunk.choices;
        if (choices.isEmpty) continue;
        final delta = choices.first.delta;
        final content = delta.content ?? '';
        final thinking = delta.thinking ?? '';
        if (content.isNotEmpty || thinking.isNotEmpty) {
          yield RelayChunk(textDelta: content, thinkingDelta: thinking);
        }
      }
    } finally {
      _isGenerating = false;
    }
  }

  void stop() {
    _cancelled = true;
    try {
      _engine?.cancelGeneration();
    } catch (_) {}
  }

  Future<void> unload() async {
    if (_engine != null && _loadedModelId != null) {
      await _engine!.unloadModel();
      _loadedModelId = null;
    }
  }

  Future<void> dispose() async {
    await _memSub?.cancel();
    if (_engine != null) {
      await _engine!.dispose();
      _engine = null;
      _loadedModelId = null;
    }
  }
}
