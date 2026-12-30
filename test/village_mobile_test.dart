import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:village_ai_mobile/data/services/complexity_router.dart';
import 'package:village_ai_mobile/data/services/safe_math_tool.dart';
import 'package:village_ai_mobile/data/services/safe_similar_cache.dart';
import 'package:village_ai_mobile/data/services/telemetry_store.dart';
import 'package:village_ai_mobile/data/services/topic_wheels_store.dart';
import 'package:village_ai_mobile/domain/models/chat_message.dart';
import 'package:village_ai_mobile/domain/models/device_profile.dart';
import 'package:village_ai_mobile/domain/models/model_spec.dart';
import 'package:village_ai_mobile/domain/models/telemetry_sample.dart';
import 'package:village_ai_mobile/domain/models/wheel_note.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('FreeHelperTool solves math, percentages, and exact apple checklist safely', () {
    final pct = FreeHelperTool.match('What is 15% of 4800?');
    expect(pct, isNotNull);
    expect(pct!.answer, contains('720'));

    final calc = FreeHelperTool.match('calculate 1,000,000 + max(3, 7)');
    expect(calc, isNotNull);
    expect(calc!.answer, contains('1,000,007'));

    expect(FreeHelperTool.evalSafe('sqrt(144) * 3'), 36.0);
    expect(FreeHelperTool.evalSafe('10 / 0'), isNull);
    expect(FreeHelperTool.evalSafe('import("dart:io")'), isNull);

    final apples = FreeHelperTool.match('find 1 red afghan apple');
    expect(apples, isNotNull);
    expect(apples!.answer, contains('A01'));
    expect(apples.answer, contains('red: 3'));
  });

  test('DeviceProfile classifies RAM tiers and ModelSpec gates 20-model catalog safely', () {
    expect(ModelSpec.catalog.length, 20);

    const phone6gb = DeviceProfile(
      totalRamMb: 5720,
      availableRamMb: 2600,
      lowMemory: false,
      freeStorageMb: 14000,
      totalStorageMb: 128000,
      cpuCores: 8,
      abi: 'arm64-v8a',
      deviceModel: 'Test 6GB',
      androidVersion: '14',
      thermalStatus: 0,
    );
    expect(phone6gb.tier, RamTier.eco6gb);
    expect(phone6gb.recommendedKvPreset(ecoMode: true), KvPreset.q8);
    expect(phone6gb.recommendedContextSize(ecoMode: true), 2048);

    final pair6 = ModelSpec.recommendedPair(phone6gb);
    expect(pair6.fast.id, 'bonsai2_2b');
    expect(pair6.smart.id, 'bonsai2_4b');
    expect(pair6.fast.fitsDevice(phone6gb), isTrue);
    expect(pair6.smart.fitsDevice(phone6gb), isTrue);
    expect(ModelSpec.byId('lfm3_1_7b')!.fitsDevice(phone6gb), isTrue);
    expect(ModelSpec.byId('gemma4_e2b')!.fitsDevice(phone6gb), isFalse);
    expect(ModelSpec.byId('phi4_mini')!.fitsDevice(phone6gb), isFalse);
    expect(ModelSpec.byId('qwen25_3b')!.fitsDevice(phone6gb), isFalse);
    expect(ModelSpec.byId('qwen35_4b')!.fitsDevice(phone6gb), isFalse);

    const phone8gb = DeviceProfile(
      totalRamMb: 7800,
      availableRamMb: 4100,
      lowMemory: false,
      freeStorageMb: 32000,
      totalStorageMb: 256000,
      cpuCores: 8,
      abi: 'arm64-v8a',
      deviceModel: 'Test 8GB',
      androidVersion: '15',
      thermalStatus: 2,
    );
    expect(phone8gb.tier, RamTier.balanced8gb);
    expect(ModelSpec.recommendedPair(phone8gb).smart.id, 'phi4_mini');
    expect(ModelSpec.byId('qwen25_3b')!.fitsDevice(phone8gb), isTrue);
    expect(ModelSpec.byId('gemma4_e2b')!.fitsDevice(phone8gb), isTrue);
    expect(ModelSpec.byId('phi4_mini')!.fitsDevice(phone8gb), isTrue);
    expect(ModelSpec.byId('qwen35_4b')!.fitsDevice(phone8gb), isFalse);
    expect(ModelSpec.byId('gemma4_e4b')!.fitsDevice(phone8gb), isFalse);
    expect(phone8gb.recommendedThreads(), lessThanOrEqualTo(3));

    const phone12gb = DeviceProfile(
      totalRamMb: 11800,
      availableRamMb: 7200,
      lowMemory: false,
      freeStorageMb: 64000,
      totalStorageMb: 512000,
      cpuCores: 8,
      abi: 'arm64-v8a',
      deviceModel: 'Test 12GB',
      androidVersion: '16',
      thermalStatus: 0,
    );
    expect(phone12gb.tier, RamTier.pro12gb);
    expect(ModelSpec.recommendedPair(phone12gb).smart.id, 'qwen35_4b');
    expect(ModelSpec.byId('qwen35_4b')!.fitsDevice(phone12gb), isTrue);
    expect(ModelSpec.byId('gemma4_e4b')!.fitsDevice(phone12gb), isTrue);

    final custom = ModelSpec.imported(
      fileName: 'My-Custom-Model-Q4_K_M.gguf',
      path: '/data/user/0/dev.villageai.village_ai_mobile/files/models/imported/My-Custom-Model-Q4_K_M.gguf',
      sizeBytes: 900 * 1024 * 1024,
    );
    expect(custom.isImported, isTrue);
    expect(custom.fitsDevice(phone6gb), isTrue);
    expect(ModelSpec.byId(custom.id, extra: [custom]), same(custom));
  });

  test('ComplexityRouter routes easy vs tricky prompts and learns from feedback', () async {
    SharedPreferences.setMockInitialValues({});
    final router = ComplexityRouter();
    expect(router.needsSmartBrain('hi there'), isFalse);
    expect(
      router.needsSmartBrain(
        'I have 3 boxes labeled apples, oranges, and mixed, and every label is wrong. Which one box should I peek in?',
      ),
      isTrue,
    );

    const custom = 'summarize my grocery checklist quickly';
    final res = await router.update(custom, needsSmart: true, repeat: 4);
    expect(res.after, greaterThan(res.before));
    expect(router.feedbackUpdates, 1);
  });

  test('TopicWheelsStore steers penguins to Birds and stays quiet on unrelated puzzles', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TopicWheelsStore();
    final bird = store.steer('Which bird cannot fly and swims for fish?');
    expect(bird.hit, isTrue);
    expect(bird.chosenLabels, contains('Birds'));

    final puzzle = store.steer(
      'I have 3 boxes labeled apples, oranges, and mixed, and every label is wrong.',
    );
    expect(puzzle.hit, isFalse);

    final added = await store.addNote(
      wheel: TopicWheel.notes,
      title: 'Garage Code',
      body: 'The spare key hangs beside the blue bicycle.',
      tags: 'garage key bike',
    );
    final hit = store.steer('Where is the spare key in the garage?');
    expect(hit.hit, isTrue);
    expect(hit.chosenLabels, contains('My Notes'));
    expect(await store.deleteNote(added.id), isTrue);
  });

  test('SafeSimilarCache matches singular/plural and blocks number or negation collisions', () {
    final cache = SafeSimilarCache(threshold: 0.75);
    cache.put(
      prompt: 'How do penguins swim underwater safely',
      answer: 'With flipper wings.',
      modelName: 'Fast 0.5B',
      roleKey: 'fast',
    );
    expect(
      cache.get('How does penguin swim underwater safely?', roleKey: 'fast'),
      isNotNull,
    );
    expect(
      cache.get('How do penguins not swim underwater safely', roleKey: 'fast'),
      isNull,
    );
    cache.put(
      prompt: 'Show total price for 10 shoes today',
      answer: '10 shoes cost 500.',
      modelName: 'Fast 0.5B',
      roleKey: 'fast',
    );
    expect(
      cache.get('Show total price for 20 shoes today', roleKey: 'fast'),
      isNull,
    );
  });

  test('TelemetryStore persists real turns and computes accurate HUD metrics', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TelemetryStore(maxSamples: 10);
    await store.record(const TelemetrySample(
      timestampMs: 1000,
      lane: LaneKind.tool,
      modelShortName: 'Free Helper',
      firstWordMs: 4,
      totalMs: 4,
      swappedMidChat: false,
    ));
    await store.record(const TelemetrySample(
      timestampMs: 2000,
      lane: LaneKind.fast,
      modelShortName: 'Bonsai 2B',
      firstWordMs: 900,
      totalMs: 1900,
      swappedMidChat: false,
      tokensPerSecond: 15.0,
    ));
    await store.record(const TelemetrySample(
      timestampMs: 3000,
      lane: LaneKind.smart,
      modelShortName: 'Bonsai 4B',
      firstWordMs: 1400,
      totalMs: 4500,
      swappedMidChat: true,
      tokensPerSecond: 7.0,
    ));

    final reloaded = TelemetryStore(maxSamples: 10);
    await reloaded.load();
    expect(reloaded.samples.length, 3);
    expect(reloaded.freeHits, 1);
    expect(reloaded.fastTurns, 1);
    expect(reloaded.smartTurns, 1);
    expect(reloaded.totalSwaps, 1);
    expect(reloaded.avgTokPerSec, 11.0);
    expect(reloaded.peakTokPerSec, 15.0);
    expect(reloaded.medianFirstWordMs, 900);
    expect(reloaded.modelSummaries.first.label, 'Bonsai 2B');
    expect(reloaded.modelSummaries.last.label, 'Bonsai 4B');

    await reloaded.clear();
    expect(reloaded.samples, isEmpty);
  });

  test('ChatItem and XRayTrace round-trip cleanly through JSON', () {
    const item = ChatItem(
      id: 'a_123',
      isUser: false,
      text: 'Penguin',
      xray: XRayTrace(
        prompt: 'Which bird swims?',
        lane: LaneKind.fast,
        modelName: 'Bonsai 2 2B',
        reason: 'Fast lane',
        complexityScore: 0.25,
        swappedMidChat: true,
        cacheNote: 'Miss',
        toolNote: 'None',
        steer: WheelSteerResult(
          hit: true,
          notes: [
            WheelNote(
              id: 'n1',
              wheel: TopicWheel.birds,
              title: 'Penguin',
              body: 'Cannot fly and swims for fish.',
            ),
          ],
          scores: [WheelScore(wheel: TopicWheel.birds, score: 2.5, pct: 100)],
        ),
        firstWordMs: 850,
        totalMs: 1870,
        tokensPerSecond: 15.2,
        ramSnapshotMb: 2100,
      ),
      feedbackGiven: 'Right brain',
      createdAtMs: 5555,
    );
    final decoded = ChatItem.fromJson(item.toJson());
    expect(decoded.id, 'a_123');
    expect(decoded.text, 'Penguin');
    expect(decoded.feedbackGiven, 'Right brain');
    expect(decoded.xray?.swappedMidChat, isTrue);
    expect(decoded.xray?.tokensPerSecond, 15.2);
    expect(decoded.xray?.steer.chosenLabels, contains('Birds'));
  });
}
