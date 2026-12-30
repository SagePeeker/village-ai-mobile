import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/services/complexity_router.dart';
import '../../../data/services/device_service.dart';
import '../../../data/services/model_downloader.dart';
import '../../../data/services/relay_engine.dart';
import '../../../data/services/safe_math_tool.dart';
import '../../../data/services/safe_similar_cache.dart';
import '../../../data/services/telemetry_store.dart';
import '../../../data/services/topic_wheels_store.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/models/device_profile.dart';
import '../../../domain/models/model_spec.dart';
import '../../../domain/models/telemetry_sample.dart';
import '../../../domain/models/wheel_note.dart';

enum BrainMode { auto, fast, smart }

extension BrainModeLabel on BrainMode {
  String get shortLabel => switch (this) {
        BrainMode.auto => 'AUTO',
        BrainMode.fast => 'FAST',
        BrainMode.smart => 'SMART',
      };
}

class ChatViewModel extends ChangeNotifier {
  ChatViewModel({
    required this.deviceService,
    required this.downloader,
    required this.router,
    required this.wheels,
    required this.cache,
    required this.relay,
    required this.telemetry,
  });

  static const _chatPrefsKey = 'village_chat_history_v1';
  static const _maxPersistedMessages = 30;

  final DeviceService deviceService;
  final ModelDownloader downloader;
  final ComplexityRouter router;
  final TopicWheelsStore wheels;
  final SafeSimilarCache cache;
  final RelayEngine relay;
  final TelemetryStore telemetry;

  DeviceProfile _device = DeviceProfile.fallback;
  DeviceProfile get device => _device;

  RelaySettings _settings = const RelaySettings();
  RelaySettings get settings => _settings;

  BrainMode _brainMode = BrainMode.auto;
  BrainMode get brainMode => _brainMode;

  final List<ChatItem> _messages = [];
  List<ChatItem> get messages => List.unmodifiable(_messages);

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String _phaseStatus = '';
  String get phaseStatus => _phaseStatus;

  LaneKind? _activeLane;
  LaneKind? get activeLane => _activeLane;

  bool _isSwitching = false;
  bool get isSwitching => _isSwitching;

  int _activeStartedMs = 0;
  int get activeStartedMs => _activeStartedMs;

  String _lastToast = '';
  String get lastToast => _lastToast;

  int get totalSwaps => telemetry.totalSwaps;
  int get totalFreeHits => telemetry.freeHits;
  int get totalFastTurns => telemetry.fastTurns;
  int get totalSmartTurns => telemetry.smartTurns;

  bool _initialized = false;
  bool get initialized => _initialized;

  Future<void> init() async {
    deviceService.attachListeners();
    await Future.wait([
      router.load(),
      wheels.load(),
      telemetry.load(),
      downloader.refreshInstalled(),
      _loadDeviceAndPrefs(),
      _loadChatHistory(),
    ]);
    _initialized = true;
    notifyListeners();
  }

  Future<void> _loadChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_chatPrefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        _messages
          ..clear()
          ..addAll(
            list
                .whereType<Map>()
                .map((m) => ChatItem.fromJson(Map<String, dynamic>.from(m))),
          );
      }
    } catch (_) {
      _messages.clear();
    }
  }

  Future<void> _saveChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final completed = _messages.where((m) => !m.isStreaming).toList();
    final slice = completed.length > _maxPersistedMessages
        ? completed.sublist(completed.length - _maxPersistedMessages)
        : completed;
    await prefs.setString(
      _chatPrefsKey,
      jsonEncode(slice.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> _loadDeviceAndPrefs() async {
    _device = await deviceService.getDeviceProfile();
    final recPair = ModelSpec.recommendedPair(_device);
    final prefs = await SharedPreferences.getInstance();
    final kvIdx = prefs.getInt('village_kv_preset');
    _settings = RelaySettings(
      autoSwitch: prefs.getBool('village_auto_switch') ?? true,
      ecoMode: prefs.getBool('village_eco_mode') ?? (_device.tier == RamTier.eco6gb),
      useWheels: prefs.getBool('village_use_wheels') ?? true,
      useSimilarCache: prefs.getBool('village_use_sim_cache') ?? true,
      thermalGuard: prefs.getBool('village_thermal_guard') ?? true,
      deepThinking: prefs.getBool('village_deep_thinking') ?? false,
      kvPreset: (kvIdx != null && kvIdx >= 0 && kvIdx < KvPreset.values.length)
          ? KvPreset.values[kvIdx]
          : _device.recommendedKvPreset(ecoMode: _device.tier == RamTier.eco6gb),
      preferredFastId: prefs.getString('village_fast_id') ?? recPair.fast.id,
      preferredSmartId: prefs.getString('village_smart_id') ?? recPair.smart.id,
      manualContextSize: prefs.getInt('village_manual_ctx') ?? 0,
    );
  }

  Future<void> updateSettings(RelaySettings next) async {
    _settings = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('village_auto_switch', next.autoSwitch);
    await prefs.setBool('village_eco_mode', next.ecoMode);
    await prefs.setBool('village_use_wheels', next.useWheels);
    await prefs.setBool('village_use_sim_cache', next.useSimilarCache);
    await prefs.setBool('village_thermal_guard', next.thermalGuard);
    await prefs.setBool('village_deep_thinking', next.deepThinking);
    await prefs.setInt('village_kv_preset', next.kvPreset.index);
    await prefs.setString('village_fast_id', next.preferredFastId);
    await prefs.setString('village_smart_id', next.preferredSmartId);
    await prefs.setInt('village_manual_ctx', next.manualContextSize);
  }

  void cycleBrainMode() {
    _brainMode = switch (_brainMode) {
      BrainMode.auto => BrainMode.fast,
      BrainMode.fast => BrainMode.smart,
      BrainMode.smart => BrainMode.auto,
    };
    _lastToast = switch (_brainMode) {
      BrainMode.auto => 'Relay mode: Auto (Fast ↔ Smart mid-chat)',
      BrainMode.fast => 'Pinned to Fast Brain for next replies',
      BrainMode.smart => 'Pinned to Smart Brain for next replies',
    };
    notifyListeners();
  }

  Future<String?> importCustomGguf() async {
    try {
      final res = await deviceService.pickAndImportGguf();
      if (res == null) return null;
      await downloader.refreshInstalled();
      final name = (res['fileName'] as String?) ?? 'model.gguf';
      notifyListeners();
      return 'Imported $name! Find it under YOUR MODELS.';
    } catch (e) {
      return 'Could not import file: $e';
    }
  }

  Future<void> refreshDevice() async {
    _device = await deviceService.getDeviceProfile();
    await downloader.refreshInstalled();
    notifyListeners();
  }

  Future<void> sendMessage(
    String rawPrompt, {
    BrainRole? forceRole,
    bool bypassCache = false,
  }) async {
    final prompt = rawPrompt.trim();
    if (prompt.isEmpty || _isBusy) return;

    _isBusy = true;
    _isSwitching = false;
    _activeLane = null;
    _activeStartedMs = DateTime.now().millisecondsSinceEpoch;
    _phaseStatus = 'Checking fast helpers…';
    final sw = Stopwatch()..start();
    int? firstWordMs;

    final userItem = ChatItem(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: prompt,
      createdAtMs: _activeStartedMs,
    );
    final priorHistory = List<ChatItem>.from(_messages);
    _messages.add(userItem);

    final assistantId = 'a_${DateTime.now().microsecondsSinceEpoch}';
    _messages.add(
      ChatItem(
        id: assistantId,
        isUser: false,
        text: '',
        isStreaming: true,
        createdAtMs: _activeStartedMs,
      ),
    );
    notifyListeners();

    void updateAssistant(ChatItem Function(ChatItem cur) fn) {
      final idx = _messages.indexWhere((m) => m.id == assistantId);
      if (idx >= 0) {
        _messages[idx] = fn(_messages[idx]);
        notifyListeners();
      }
    }

    try {
      final complexity = router.score(prompt);

      // 1) Free Zero-RAM Helpers (exact math + apple checklist).
      final toolHit = FreeHelperTool.match(prompt);
      if (toolHit != null) {
        sw.stop();
        _activeLane = LaneKind.tool;
        final freeRam = (await deviceService.getDeviceProfile()).availableRamMb;
        final xray = XRayTrace(
          prompt: prompt,
          lane: LaneKind.tool,
          modelName: toolHit.toolName,
          reason: 'Handled directly by a free built-in helper — zero AI mistakes and zero battery drain.',
          complexityScore: complexity,
          swappedMidChat: false,
          cacheNote: 'Skipped (exact helper)',
          toolNote: 'Answered instantly by ${toolHit.toolName}',
          steer: WheelSteerResult.empty,
          firstWordMs: sw.elapsedMilliseconds,
          totalMs: sw.elapsedMilliseconds,
          ramSnapshotMb: freeRam,
        );
        updateAssistant((cur) => cur.copyWith(text: toolHit.answer, isStreaming: false, xray: xray));
        await telemetry.record(
          TelemetrySample(
            timestampMs: DateTime.now().millisecondsSinceEpoch,
            lane: LaneKind.tool,
            modelShortName: 'Free Helper',
            firstWordMs: sw.elapsedMilliseconds,
            totalMs: sw.elapsedMilliseconds,
            swappedMidChat: false,
            ramFreeMb: freeRam,
          ),
        );
        unawaited(_saveChatHistory());
        return;
      }

      // 2) Topic Wheels Steering Wheel (BM25 across 5 local wheels).
      final steer = _settings.useWheels ? wheels.steer(prompt, topK: 3) : WheelSteerResult.empty;

      // 3) Smart Complexity Router picks Fast vs Smart Brain (respecting manual pin).
      final BrainRole desiredRole;
      final bool pinnedMode = forceRole != null || _brainMode != BrainMode.auto;
      if (forceRole != null) {
        desiredRole = forceRole;
      } else if (_brainMode == BrainMode.fast) {
        desiredRole = BrainRole.fast;
      } else if (_brainMode == BrainMode.smart) {
        desiredRole = BrainRole.smart;
      } else if (!_settings.autoSwitch) {
        desiredRole = BrainRole.fast;
      } else {
        desiredRole = complexity >= router.threshold ? BrainRole.smart : BrainRole.fast;
      }
      final roleKey = desiredRole.name;

      // 4) Safe exact/similar repeat cache (never conflates numbers or negations).
      if (!bypassCache && _settings.useSimilarCache && priorHistory.isEmpty) {
        final hit = cache.get(prompt, roleKey: roleKey);
        if (hit != null) {
          sw.stop();
          _activeLane = LaneKind.cache;
          final xray = XRayTrace(
            prompt: prompt,
            lane: LaneKind.cache,
            modelName: hit.isExact ? 'Exact Memory' : 'Similar Memory',
            reason: hit.isExact
                ? 'You asked this exact question before, so it answered instantly from saved memory.'
                : 'Closely matched a past question (${(hit.similarity * 100).round()}% match) and reused it safely.',
            complexityScore: complexity,
            swappedMidChat: false,
            cacheNote: hit.isExact
                ? 'Exact repeat match'
                : 'Matched "${hit.matchedPrompt}" (${(hit.similarity * 100).round()}%)',
            toolNote: 'No helper matched',
            steer: steer,
            firstWordMs: sw.elapsedMilliseconds,
            totalMs: sw.elapsedMilliseconds,
          );
          updateAssistant((cur) => cur.copyWith(text: hit.answer, isStreaming: false, xray: xray));
          await telemetry.record(
            TelemetrySample(
              timestampMs: DateTime.now().millisecondsSinceEpoch,
              lane: LaneKind.cache,
              modelShortName: 'Memory',
              firstWordMs: sw.elapsedMilliseconds,
              totalMs: sw.elapsedMilliseconds,
              swappedMidChat: false,
            ),
          );
          unawaited(_saveChatHistory());
          return;
        }
      }

      // 5) Resolve best downloaded model for this turn & seamlessly relay-switch mid-chat!
      final resolved = relay.resolveInstalledModel(
        desiredRole: desiredRole,
        settings: _settings,
        device: _device,
      );
      if (resolved.spec == null) {
        sw.stop();
        final wheelHint = steer.hit
            ? '\n\n**From your ${steer.chosenLabels.join(', ')} wheel:**\n${steer.notes.map((n) => '• **${n.title}:** ${n.body}').join('\n')}'
            : '';
        final msg =
            'No offline AI model is downloaded yet! Open the **Models** tab to grab the recommended pair for your ${_device.totalRamGb.toStringAsFixed(1)} GB phone.'
            '$wheelHint\n\n*(Free Math & Checklists already work right now — try "15% of 4800" or "find 1 red afghan apple"!)*';
        updateAssistant(
          (cur) => cur.copyWith(
            text: msg,
            isStreaming: false,
            xray: XRayTrace(
              prompt: prompt,
              lane: steer.hit ? LaneKind.tool : LaneKind.fast,
              modelName: steer.hit ? 'Topic Wheels' : 'No model yet',
              reason: steer.hit
                  ? 'Showed exact notes from your local Topic Wheels while no AI model is installed.'
                  : 'Download a model from the Models tab for full offline chat.',
              complexityScore: complexity,
              swappedMidChat: false,
              cacheNote: 'Miss',
              toolNote: steer.hit ? 'Pulled from local wheel' : 'No helper matched',
              steer: steer,
              firstWordMs: sw.elapsedMilliseconds,
              totalMs: sw.elapsedMilliseconds,
            ),
          ),
        );
        unawaited(_saveChatHistory());
        return;
      }

      final spec = resolved.spec!;
      final prevModelId = relay.loadedModelId;
      final swappedMidChat = prevModelId != null && prevModelId != spec.id;
      _isSwitching = swappedMidChat;
      _activeLane = spec.role == BrainRole.smart ? LaneKind.smart : LaneKind.fast;
      notifyListeners();

      final relayMessages = relay.buildRelayMessages(
        history: priorHistory,
        latestPrompt: prompt,
        steer: steer,
      );

      final textBuf = StringBuffer();
      final thinkBuf = StringBuffer();
      final maxTok = spec.role == BrainRole.smart ? 448 : 256;
      var genChunks = 0;

      await for (final chunk in relay.streamReply(
        spec: spec,
        messages: relayMessages,
        settings: _settings,
        device: _device,
        maxTokens: maxTok,
        onPhase: (status) {
          _phaseStatus = status;
          notifyListeners();
        },
      )) {
        if (chunk.textDelta.isNotEmpty) {
          firstWordMs ??= sw.elapsedMilliseconds;
          _isSwitching = false;
          genChunks++;
          textBuf.write(chunk.textDelta);
        }
        if (chunk.thinkingDelta.isNotEmpty) {
          _isSwitching = false;
          genChunks++;
          thinkBuf.write(chunk.thinkingDelta);
        }
        updateAssistant(
          (cur) => cur.copyWith(
            text: textBuf.toString(),
            thinking: thinkBuf.toString(),
          ),
        );
      }

      sw.stop();
      final genMs = (sw.elapsedMilliseconds - (firstWordMs ?? 0)).clamp(1, 1 << 30);
      final estTokens = genChunks >= 2
          ? genChunks
          : ((textBuf.length + thinkBuf.length) / 4).round();
      final double? tps = (textBuf.isNotEmpty && genMs >= 150 && estTokens >= 2)
          ? double.parse(((estTokens * 1000.0) / genMs).clamp(0.1, 250.0).toStringAsFixed(1))
          : null;
      final fullText = textBuf.toString().trim();
      final lane = spec.role == BrainRole.smart ? LaneKind.smart : LaneKind.fast;

      final freshDev = await deviceService.getDeviceProfile();
      _device = freshDev;

      final reasonParts = <String>[
        if (pinnedMode)
          'Pinned to ${spec.shortName} for this reply.'
        else if (!_settings.autoSwitch)
          'Auto-switching is off, so it used ${spec.shortName}.'
        else if (resolved.fellBack)
          'Only ${spec.shortName} is downloaded right now — add a ${desiredRole == BrainRole.smart ? 'Smart' : 'Fast'} Brain in Models for seamless switching!'
        else if (desiredRole == BrainRole.smart)
          'Router saw a trickier question (${(complexity * 100).round()}% tricky) and chose ${spec.shortName}.'
        else
          'Router saw a straightforward chat (${(complexity * 100).round()}% tricky) and stayed fast & cool on ${spec.shortName}.',
        if (swappedMidChat)
          'Smoothly unloaded the previous brain first so RAM stayed safe on your phone.',
      ];

      final xray = XRayTrace(
        prompt: prompt,
        lane: lane,
        modelName: spec.name,
        reason: reasonParts.join(' '),
        complexityScore: complexity,
        swappedMidChat: swappedMidChat,
        cacheNote: 'New question (saved for next time)',
        toolNote: 'No helper matched — ran local AI',
        steer: steer,
        firstWordMs: firstWordMs ?? sw.elapsedMilliseconds,
        totalMs: sw.elapsedMilliseconds,
        tokensPerSecond: tps,
        ramSnapshotMb: freshDev.availableRamMb,
      );

      updateAssistant(
        (cur) => cur.copyWith(
          text: fullText.isEmpty ? '(Stopped)' : fullText,
          thinking: thinkBuf.toString().trim(),
          isStreaming: false,
          xray: xray,
        ),
      );

      if (fullText.isNotEmpty) {
        await telemetry.record(
          TelemetrySample(
            timestampMs: DateTime.now().millisecondsSinceEpoch,
            lane: lane,
            modelShortName: spec.shortName,
            firstWordMs: firstWordMs ?? sw.elapsedMilliseconds,
            totalMs: sw.elapsedMilliseconds,
            swappedMidChat: swappedMidChat,
            tokensPerSecond: tps,
            ramFreeMb: freshDev.availableRamMb,
          ),
        );
      }

      if (!bypassCache && _settings.useSimilarCache && priorHistory.isEmpty && fullText.isNotEmpty) {
        cache.put(
          prompt: prompt,
          answer: fullText,
          modelName: spec.name,
          roleKey: roleKey,
        );
      }
      unawaited(_saveChatHistory());
    } catch (e) {
      sw.stop();
      updateAssistant(
        (cur) => cur.copyWith(
          text: 'Could not run local brain: $e\n\nTip: Check free RAM or try the smaller model in the Models tab.',
          isStreaming: false,
        ),
      );
      unawaited(_saveChatHistory());
    } finally {
      _isBusy = false;
      _isSwitching = false;
      _activeLane = null;
      _phaseStatus = '';
      notifyListeners();
    }
  }

  void stopGeneration() {
    relay.stop();
    _phaseStatus = 'Stopping…';
    notifyListeners();
  }

  Future<void> submitFeedback(ChatItem item, {required bool needsSmart, required String label}) async {
    final prompt = item.xray?.prompt;
    if (prompt == null || prompt.isEmpty) return;
    final res = await router.update(prompt, needsSmart: needsSmart, repeat: 3);
    final idx = _messages.indexWhere((m) => m.id == item.id);
    if (idx >= 0) {
      _messages[idx] = _messages[idx].copyWith(feedbackGiven: label);
    }
    _lastToast = 'Router learned! Tricky score ${(res.before * 100).round()}% → ${(res.after * 100).round()}%';
    unawaited(_saveChatHistory());
    notifyListeners();
  }

  void clearToast() {
    _lastToast = '';
  }

  Future<void> clearChat() async {
    if (_isBusy) stopGeneration();
    _messages.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chatPrefsKey);
  }

  Future<void> clearTelemetry() async {
    await telemetry.clear();
    _lastToast = 'Pulse telemetry cleared';
    notifyListeners();
  }

  Future<void> addWheelNote(TopicWheel wheel, String title, String body, String tags) async {
    await wheels.addNote(wheel: wheel, title: title, body: body, tags: tags);
    notifyListeners();
  }

  Future<void> deleteWheelNote(String id) async {
    await wheels.deleteNote(id);
    notifyListeners();
  }

  Future<void> unloadNow() async {
    await relay.unload();
    _device = await deviceService.getDeviceProfile();
    _lastToast = 'Model unloaded — RAM freed!';
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(relay.dispose());
    deviceService.dispose();
    super.dispose();
  }
}
