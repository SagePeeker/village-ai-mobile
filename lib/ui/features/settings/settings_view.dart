import 'package:flutter/material.dart';
import '../../../domain/models/device_profile.dart';
import '../../core/theme.dart';
import '../chat/chat_view_model.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key, required this.vm});
  final ChatViewModel vm;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final s = vm.settings;
        final dev = vm.device;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Session Summary', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 16,
                          runSpacing: 10,
                          children: [
                            _StatTile('Free Hits', '${vm.totalFreeHits}', VillageColors.tool),
                            _StatTile('Fast Turns', '${vm.totalFastTurns}', VillageColors.fast),
                            _StatTile('Smart Turns', '${vm.totalSmartTurns}', VillageColors.smart),
                            _StatTile('Mid-Chat Swaps', '${vm.totalSwaps}', VillageColors.wheel),
                            _StatTile('Router Lessons', '${vm.router.feedbackUpdates}', VillageColors.cache),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Seamless Mid-Chat Switching'),
                        subtitle: const Text('Automatically swap Fast ↔ Smart Brain inside the same chat.'),
                        value: s.autoSwitch,
                        onChanged: (v) => vm.updateSettings(s.copyWith(autoSwitch: v)),
                      ),
                      const Divider(height: 1, color: VillageColors.border),
                      SwitchListTile(
                        title: const Text('6 GB Eco RAM Mode'),
                        subtitle: const Text('Keeps context compact and unloads old weights cleanly before loading new ones.'),
                        value: s.ecoMode,
                        onChanged: (v) => vm.updateSettings(s.copyWith(ecoMode: v)),
                      ),
                      const Divider(height: 1, color: VillageColors.border),
                      SwitchListTile(
                        title: const Text('Thermal Cool Guard'),
                        subtitle: const Text('Lowers CPU threads automatically when your phone feels warm.'),
                        value: s.thermalGuard,
                        onChanged: (v) => vm.updateSettings(s.copyWith(thermalGuard: v)),
                      ),
                      const Divider(height: 1, color: VillageColors.border),
                      SwitchListTile(
                        title: const Text('Use Topic Wheels'),
                        subtitle: const Text('Pull relevant private notes from your 5 local wheels before answering.'),
                        value: s.useWheels,
                        onChanged: (v) => vm.updateSettings(s.copyWith(useWheels: v)),
                      ),
                      const Divider(height: 1, color: VillageColors.border),
                      SwitchListTile(
                        title: const Text('Deep Thinking Mode'),
                        subtitle: const Text('Off by default for fast direct replies (1.4-9.5s) on Bonsai 2, LFM3 & Qwen3. Turn on for slower visible reasoning.'),
                        value: s.deepThinking,
                        onChanged: (v) => vm.updateSettings(s.copyWith(deepThinking: v)),
                      ),
                      const Divider(height: 1, color: VillageColors.border),
                      SwitchListTile(
                        title: const Text('Safe Repeat Memory'),
                        subtitle: const Text('Instant answers for exact/near-identical phrasing (never mixes different numbers).'),
                        value: s.useSimilarCache,
                        onChanged: (v) => vm.updateSettings(s.copyWith(useSimilarCache: v)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Memory Compression (KV Cache)', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        const Text(
                          'Q8 cuts conversation RAM in half and Q4 cuts it to a quarter using Flash Attention.',
                          style: TextStyle(fontSize: 12.5, color: VillageColors.muted),
                        ),
                        const SizedBox(height: 10),
                        SegmentedButton<KvPreset>(
                          segments: KvPreset.values
                              .map((p) => ButtonSegment(value: p, label: Text(p.name.toUpperCase())))
                              .toList(),
                          selected: {s.kvPreset},
                          onSelectionChanged: (sel) => vm.updateSettings(s.copyWith(kvPreset: sel.first)),
                        ),
                        const SizedBox(height: 14),
                        const Text('Context Window', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int>(
                          initialValue: s.manualContextSize,
                          items: [
                            DropdownMenuItem(
                              value: 0,
                              child: Text('Auto (${dev.recommendedContextSize(ecoMode: s.ecoMode)} tokens)'),
                            ),
                            const DropdownMenuItem(value: 1536, child: Text('1536 tokens (Lowest RAM)')),
                            const DropdownMenuItem(value: 2048, child: Text('2048 tokens (6 GB Safe)')),
                            const DropdownMenuItem(value: 3072, child: Text('3072 tokens (8 GB Balanced)')),
                            const DropdownMenuItem(value: 4096, child: Text('4096 tokens (Long Memory)')),
                          ],
                          onChanged: (v) {
                            if (v != null) vm.updateSettings(s.copyWith(manualContextSize: v));
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.cleaning_services_outlined, color: VillageColors.fast),
                        title: const Text('Free RAM Now (Unload Model)'),
                        subtitle: Text(vm.relay.loadedModelId != null ? 'Unloads current model weights immediately.' : 'No model loaded in RAM right now.'),
                        onTap: vm.unloadNow,
                      ),
                      const Divider(height: 1, color: VillageColors.border),
                      ListTile(
                        leading: const Icon(Icons.history_toggle_off, color: VillageColors.cache),
                        title: const Text('Clear Repeat Memory Cache'),
                        onTap: () {
                          vm.cache.clear();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Repeat memory cache cleared')),
                          );
                        },
                      ),
                      const Divider(height: 1, color: VillageColors.border),
                      ListTile(
                        leading: const Icon(Icons.restart_alt, color: VillageColors.danger),
                        title: const Text('Reset Learned Router'),
                        subtitle: const Text('Restores default Fast vs Smart starter calibration.'),
                        onTap: () async {
                          await vm.router.reset();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Router reset to defaults')),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: const TextStyle(fontSize: 11.5, color: VillageColors.muted)),
      ],
    );
  }
}
