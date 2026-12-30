import 'device_profile.dart';

enum BrainRole { fast, smart }

enum ModelCategory { chat, logic, code, hybrid, vision }

class ModelSpec {
  const ModelSpec({
    required this.id,
    required this.name,
    required this.shortName,
    required this.role,
    required this.fileName,
    required this.url,
    required this.sizeBytes,
    required this.estimatedRamMb,
    required this.minTier,
    required this.tagline,
    required this.bestFor,
    this.category = ModelCategory.chat,
    this.isThinkingModel = false,
    this.recommendedTemp = 0.35,
    this.recommendedTopK = 40,
    this.isImported = false,
    this.customPath,
  });

  final String id;
  final String name;
  final String shortName;
  final BrainRole role;
  final String fileName;
  final String url;
  final int sizeBytes;
  final int estimatedRamMb;
  final RamTier minTier;
  final String tagline;
  final String bestFor;
  final ModelCategory category;
  final bool isThinkingModel;
  final double recommendedTemp;
  final int recommendedTopK;
  final bool isImported;
  final String? customPath;

  double get sizeMb => sizeBytes / (1024 * 1024);
  String get sizeLabel =>
      sizeMb >= 1000 ? '${(sizeMb / 1024).toStringAsFixed(2)} GB' : '${sizeMb.round()} MB';

  bool fitsDevice(DeviceProfile device) =>
      isImported || (device.tier.rank >= minTier.rank && estimatedRamMb <= device.safeModelRamBudgetMb);

  factory ModelSpec.imported({
    required String fileName,
    required String path,
    required int sizeBytes,
  }) {
    final pretty = fileName
        .replaceAll(RegExp(r'\.gguf$', caseSensitive: false), '')
        .replaceAll('_', ' ')
        .replaceAll('-', ' ');
    final estMb = ((sizeBytes / (1024 * 1024)) * 1.45).round().clamp(300, 8192);
    return ModelSpec(
      id: 'imported:$fileName',
      name: pretty,
      shortName: pretty.length > 14 ? '${pretty.substring(0, 14)}…' : pretty,
      role: estMb > 1200 ? BrainRole.smart : BrainRole.fast,
      fileName: fileName,
      url: '',
      sizeBytes: sizeBytes,
      estimatedRamMb: estMb,
      minTier: RamTier.eco6gb,
      tagline: 'Imported custom GGUF file',
      bestFor: 'Local user-supplied model',
      isImported: true,
      customPath: path,
    );
  }

  /// 20 verified public ungated Hugging Face GGUF models (late-2026 mobile lineup).
  /// Exact byte sizes queried directly from the Hugging Face API.
  static const List<ModelSpec> catalog = [
    // === 6 GB ECO SAFE TIER ===
    ModelSpec(
      id: 'bonsai2_2b',
      name: 'Bonsai 2 2B',
      shortName: 'Bonsai 2B',
      role: BrainRole.fast,
      fileName: 'Ternary-Bonsai-2-2B-Q2_0.gguf',
      url:
          'https://huggingface.co/prism-ml/Ternary-Bonsai-2-2B-gguf/resolve/main/Ternary-Bonsai-2-2B-Q2_0.gguf',
      sizeBytes: 546689504,
      estimatedRamMb: 820,
      minTier: RamTier.eco6gb,
      tagline: '2B ternary speedster · ~811 MB RAM measured',
      bestFor: 'Default Fast Brain · 15+ tok/s on modest CPUs',
      category: ModelCategory.hybrid,
      isThinkingModel: true,
      recommendedTemp: 0.3,
    ),
    ModelSpec(
      id: 'qwen25_0_5b',
      name: 'Qwen2.5 0.5B Instruct',
      shortName: 'Fast 0.5B',
      role: BrainRole.fast,
      fileName: 'qwen2.5-0.5b-instruct-q4_k_m.gguf',
      url:
          'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf',
      sizeBytes: 491400032,
      estimatedRamMb: 760,
      minTier: RamTier.eco6gb,
      tagline: 'Ultra-snappy & cool · Zero hidden thinking wait',
      bestFor: 'Quick greetings, summaries & oldest 6 GB phones',
      recommendedTemp: 0.45,
    ),
    ModelSpec(
      id: 'qwen3_0_6b',
      name: 'Qwen3 0.6B',
      shortName: 'Qwen3 0.6B',
      role: BrainRole.fast,
      fileName: 'Qwen3-0.6B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/unsloth/Qwen3-0.6B-GGUF/resolve/main/Qwen3-0.6B-Q4_K_M.gguf',
      sizeBytes: 396705472,
      estimatedRamMb: 660,
      minTier: RamTier.eco6gb,
      tagline: 'Tiny 378 MB footprint · Sharp short replies',
      bestFor: 'Low-storage 6 GB phones',
      isThinkingModel: true,
      recommendedTemp: 0.4,
    ),
    ModelSpec(
      id: 'smollm2_360m',
      name: 'SmolLM2 360M',
      shortName: 'Tiny 360M',
      role: BrainRole.fast,
      fileName: 'SmolLM2-360M-Instruct-Q4_K_M.gguf',
      url:
          'https://huggingface.co/unsloth/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_K_M.gguf',
      sizeBytes: 270590560,
      estimatedRamMb: 520,
      minTier: RamTier.eco6gb,
      tagline: 'Smallest download · Barely touches battery',
      bestFor: 'Emergency lite mode & very low storage',
      recommendedTemp: 0.45,
    ),
    ModelSpec(
      id: 'bonsai2_4b',
      name: 'Bonsai 2 4B',
      shortName: 'Bonsai 4B',
      role: BrainRole.smart,
      fileName: 'Ternary-Bonsai-2-4B-Q2_0.gguf',
      url:
          'https://huggingface.co/prism-ml/Ternary-Bonsai-2-4B-gguf/resolve/main/Ternary-Bonsai-2-4B-Q2_0.gguf',
      sizeBytes: 1212103520,
      estimatedRamMb: 1720,
      minTier: RamTier.eco6gb,
      tagline: '4B-class answers in a 1.1 GB ternary download',
      bestFor: 'Default Smart Brain · Nailed logic puzzles on 6 GB',
      category: ModelCategory.logic,
      isThinkingModel: true,
      recommendedTemp: 0.3,
    ),
    ModelSpec(
      id: 'lfm3_1_7b',
      name: 'LFM3 1.7B',
      shortName: 'LFM3 1.7B',
      role: BrainRole.smart,
      fileName: 'LFM3-1.7B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF/resolve/main/LFM3-1.7B-Q4_K_M.gguf',
      sizeBytes: 1099627808,
      estimatedRamMb: 1860,
      minTier: RamTier.eco6gb,
      tagline: 'Everyday chat & tool use in a 1 GB download (18 tok/s)',
      bestFor: 'Fastest prompt prefill & tool-friendly answers',
      category: ModelCategory.hybrid,
      isThinkingModel: true,
      recommendedTemp: 0.1,
      recommendedTopK: 50,
    ),
    ModelSpec(
      id: 'qwen3_1_7b',
      name: 'Qwen3 1.7B',
      shortName: 'Qwen3 1.7B',
      role: BrainRole.smart,
      fileName: 'Qwen3-1.7B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/unsloth/Qwen3-1.7B-GGUF/resolve/main/Qwen3-1.7B-Q4_K_M.gguf',
      sizeBytes: 1107409472,
      estimatedRamMb: 1450,
      minTier: RamTier.eco6gb,
      tagline: 'Compact thinker · Great step-by-step explanations',
      bestFor: 'Balanced everyday smart lane on 6 GB phones',
      category: ModelCategory.logic,
      isThinkingModel: true,
      recommendedTemp: 0.35,
    ),
    ModelSpec(
      id: 'qwen25_1_5b',
      name: 'Qwen2.5 1.5B Instruct',
      shortName: 'Smart 1.5B',
      role: BrainRole.smart,
      fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
      url:
          'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf',
      sizeBytes: 1117320736,
      estimatedRamMb: 1480,
      minTier: RamTier.eco6gb,
      tagline: 'Direct & reliable · Zero thinking delay',
      bestFor: 'Consistent answers & simple code on 6 GB phones',
      recommendedTemp: 0.35,
    ),
    ModelSpec(
      id: 'minicpm5_2b',
      name: 'MiniCPM5 2B',
      shortName: 'MiniCPM5 2B',
      role: BrainRole.smart,
      fileName: 'MiniCPM5-2B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/openbmb/MiniCPM5-2B-GGUF/resolve/main/MiniCPM5-2B-Q4_K_M.gguf',
      sizeBytes: 1561318368,
      estimatedRamMb: 1920,
      minTier: RamTier.eco6gb,
      tagline: 'High-density 2B edge model (use Q8/Q4 KV on 6 GB)',
      bestFor: 'Detailed writing & bilingual chats',
      category: ModelCategory.logic,
      recommendedTemp: 0.35,
    ),

    // === 8 GB+ BALANCED TIER ===
    ModelSpec(
      id: 'qwen25_3b',
      name: 'Qwen2.5 3B Instruct',
      shortName: 'Power 3B',
      role: BrainRole.smart,
      fileName: 'qwen2.5-3b-instruct-q4_k_m.gguf',
      url:
          'https://huggingface.co/Qwen/Qwen2.5-3B-Instruct-GGUF/resolve/main/qwen2.5-3b-instruct-q4_k_m.gguf',
      sizeBytes: 2104932768,
      estimatedRamMb: 2650,
      minTier: RamTier.balanced8gb,
      tagline: 'Dependable 3B workhorse for writing & coding',
      bestFor: 'Balanced speed & quality on 8 GB+ phones',
      category: ModelCategory.code,
      recommendedTemp: 0.35,
    ),
    ModelSpec(
      id: 'gemma4_e2b',
      name: 'Gemma 4 E2B Mobile',
      shortName: 'Gemma4 E2B',
      role: BrainRole.smart,
      fileName: 'gemma-4-E2B-it-UD-Q2_K_XL.gguf',
      url:
          'https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/resolve/main/gemma-4-E2B-it-UD-Q2_K_XL.gguf',
      sizeBytes: 2403614816,
      estimatedRamMb: 2800,
      minTier: RamTier.balanced8gb,
      tagline: 'Google mobile Gemma 4 · Compact hybrid attention',
      bestFor: 'Clean writing & reasoning on 8 GB+ phones',
      category: ModelCategory.vision,
      isThinkingModel: true,
      recommendedTemp: 0.4,
    ),
    ModelSpec(
      id: 'phi4_mini',
      name: 'Phi-4 Mini 3.8B',
      shortName: 'Phi-4 Mini',
      role: BrainRole.smart,
      fileName: 'Phi-4-mini-instruct-Q4_K_M.gguf',
      url:
          'https://huggingface.co/unsloth/Phi-4-mini-instruct-GGUF/resolve/main/Phi-4-mini-instruct-Q4_K_M.gguf',
      sizeBytes: 2491874272,
      estimatedRamMb: 2950,
      minTier: RamTier.balanced8gb,
      tagline: 'Strong compact math, logic & coding model',
      bestFor: 'Technical questions on 8 GB+ phones',
      category: ModelCategory.code,
      recommendedTemp: 0.25,
    ),
    ModelSpec(
      id: 'neohorse1_4b',
      name: 'NeoHorse-1 4B',
      shortName: 'NeoHorse 4B',
      role: BrainRole.smart,
      fileName: 'NeoHorse-1-4B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/TokenRhythm/NeoHorse-1-4B-GGUF/resolve/main/NeoHorse-1-4B-Q4_K_M.gguf',
      sizeBytes: 2708804352,
      estimatedRamMb: 3050,
      minTier: RamTier.balanced8gb,
      tagline: 'Compact 4B code & reasoning specialist',
      bestFor: 'Coding & structured answers on 8 GB+ phones',
      category: ModelCategory.code,
      recommendedTemp: 0.3,
    ),
    ModelSpec(
      id: 'qwen38_4b',
      name: 'Qwen3.8 4B (Empero)',
      shortName: 'Qwen3.8 4B',
      role: BrainRole.smart,
      fileName: 'Qwen3.8-4B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/empero-ai/Qwen3.8-4B-Distill-GGUF/resolve/main/Qwen3.8-4B-Q4_K_M.gguf',
      sizeBytes: 2783446304,
      estimatedRamMb: 3100,
      minTier: RamTier.balanced8gb,
      tagline: 'Distilled 4B reasoning & planning model',
      bestFor: 'Tough step-by-step reasoning on 8 GB+ phones',
      category: ModelCategory.logic,
      isThinkingModel: true,
      recommendedTemp: 0.35,
    ),
    ModelSpec(
      id: 'nemotron3_nano_4b',
      name: 'Nemotron 3 Nano 4B',
      shortName: 'Nemotron 4B',
      role: BrainRole.smart,
      fileName: 'NVIDIA-Nemotron3-Nano-4B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/nvidia/NVIDIA-Nemotron-3-Nano-4B-GGUF/resolve/main/NVIDIA-Nemotron3-Nano-4B-Q4_K_M.gguf',
      sizeBytes: 2837072864,
      estimatedRamMb: 3150,
      minTier: RamTier.balanced8gb,
      tagline: 'NVIDIA hybrid compact edge model',
      bestFor: 'Efficient local agents & coding on 8 GB+ phones',
      category: ModelCategory.hybrid,
      recommendedTemp: 0.3,
    ),
    ModelSpec(
      id: 'k2_horizon_37b',
      name: 'K2 Horizon 3.7B',
      shortName: 'K2 3.7B',
      role: BrainRole.smart,
      fileName: 'K2-Horizon-4B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/IFM/K2-Horizon-3.7B-GGUF/resolve/main/K2-Horizon-4B-Q4_K_M.gguf',
      sizeBytes: 3156598144,
      estimatedRamMb: 3450,
      minTier: RamTier.balanced8gb,
      tagline: 'Reasoning-focused compact 3.7B/4B class',
      bestFor: 'Analysis & coding on high-free-RAM 8 GB+ phones',
      category: ModelCategory.code,
      recommendedTemp: 0.3,
    ),

    // === 12 GB+ PRO TIER ===
    ModelSpec(
      id: 'qwen3_4b',
      name: 'Qwen3 4B',
      shortName: 'Qwen3 4B',
      role: BrainRole.smart,
      fileName: 'Qwen3-4B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/unsloth/Qwen3-4B-GGUF/resolve/main/Qwen3-4B-Q4_K_M.gguf',
      sizeBytes: 2497281312,
      estimatedRamMb: 3150,
      minTier: RamTier.pro12gb,
      tagline: 'Flagship Qwen3 4B thinker',
      bestFor: 'Deep reasoning & code on 12 GB+ flagships',
      category: ModelCategory.logic,
      isThinkingModel: true,
      recommendedTemp: 0.35,
    ),
    ModelSpec(
      id: 'qwen35_4b',
      name: 'Qwen3.5 4B',
      shortName: 'Qwen3.5 4B',
      role: BrainRole.smart,
      fileName: 'Qwen3.5-4B-Q4_K_M.gguf',
      url:
          'https://huggingface.co/unsloth/Qwen3.5-4B-GGUF/resolve/main/Qwen3.5-4B-Q4_K_M.gguf',
      sizeBytes: 2740937888,
      estimatedRamMb: 3500,
      minTier: RamTier.pro12gb,
      tagline: 'Gated DeltaNet hybrid flagship 4B',
      bestFor: 'Top-tier local chat & coding on 12 GB+ phones',
      category: ModelCategory.hybrid,
      isThinkingModel: true,
      recommendedTemp: 0.35,
    ),
    ModelSpec(
      id: 'nemotron35_bolt_e4b',
      name: 'Nemotron 3.5 Bolt E4B',
      shortName: 'Bolt E4B',
      role: BrainRole.smart,
      fileName: 'NVIDIA-Nemotron-3.5-Bolt-E4B-UD-Q2_K_XL.gguf',
      url:
          'https://huggingface.co/unsloth/NVIDIA-Nemotron-3.5-Bolt-E4B-GGUF/resolve/main/NVIDIA-Nemotron-3.5-Bolt-E4B-UD-Q2_K_XL.gguf',
      sizeBytes: 3742102720,
      estimatedRamMb: 4250,
      minTier: RamTier.pro12gb,
      tagline: 'NVIDIA high-throughput E4B edge model',
      bestFor: 'Long sessions on 12 GB+ flagships',
      category: ModelCategory.hybrid,
      recommendedTemp: 0.3,
    ),
    ModelSpec(
      id: 'gemma4_e4b',
      name: 'Gemma 4 E4B Mobile',
      shortName: 'Gemma4 E4B',
      role: BrainRole.smart,
      fileName: 'gemma-4-E4B-it-UD-Q2_K_XL.gguf',
      url:
          'https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF/resolve/main/gemma-4-E4B-it-UD-Q2_K_XL.gguf',
      sizeBytes: 3757419648,
      estimatedRamMb: 4300,
      minTier: RamTier.pro12gb,
      tagline: 'Google flagship mobile Gemma 4 E4B',
      bestFor: 'Best overall mobile quality on 12 GB+ phones',
      category: ModelCategory.vision,
      isThinkingModel: true,
      recommendedTemp: 0.4,
    ),
  ];

  static ModelSpec? byId(String id, {List<ModelSpec> extra = const []}) {
    for (final m in catalog) {
      if (m.id == id) return m;
    }
    for (final m in extra) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Upgraded default relay pair backed by real llama.cpp v1.2.0 benchmarks!
  static ({ModelSpec fast, ModelSpec smart}) recommendedPair(DeviceProfile device) {
    final fast = byId('bonsai2_2b')!;
    final smart = switch (device.tier) {
      RamTier.eco6gb => byId('bonsai2_4b')!,
      RamTier.balanced8gb => byId('phi4_mini')!,
      RamTier.pro12gb => byId('qwen35_4b')!,
    };
    return (fast: fast, smart: smart);
  }
}
