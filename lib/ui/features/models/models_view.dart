import 'package:flutter/material.dart';
import '../../../domain/models/device_profile.dart';
import '../../../domain/models/model_spec.dart';
import '../../core/theme.dart';
import '../chat/chat_view_model.dart';

class ModelsView extends StatefulWidget {
  const ModelsView({super.key, required this.vm});
  final ChatViewModel vm;

  @override
  State<ModelsView> createState() => _ModelsViewState();
}

class _ModelsViewState extends State<ModelsView> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _importing = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  IconData _catIcon(ModelCategory cat) => switch (cat) {
        ModelCategory.chat => Icons.chat_bubble_outline_rounded,
        ModelCategory.logic => Icons.psychology_outlined,
        ModelCategory.code => Icons.code_rounded,
        ModelCategory.hybrid => Icons.bolt_rounded,
        ModelCategory.vision => Icons.auto_awesome_outlined,
      };

  Color _catColor(ModelCategory cat) => switch (cat) {
        ModelCategory.chat => VillageColors.fast,
        ModelCategory.logic => VillageColors.wheel,
        ModelCategory.code => VillageColors.tool,
        ModelCategory.hybrid => VillageColors.smart,
        ModelCategory.vision => VillageColors.cache,
      };

  bool _matchesQuery(ModelSpec m) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return m.name.toLowerCase().contains(q) ||
        m.tagline.toLowerCase().contains(q) ||
        m.bestFor.toLowerCase().contains(q);
  }

  Future<void> _handleImport() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final msg = await widget.vm.importCustomGguf();
      if (mounted && msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _showFreeUpSheet(BuildContext context, List<ModelSpec> installed) {
    final sorted = [...installed]..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VillageColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Free up phone storage', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text(
                'Remove downloaded models you do not use right now. Your chats and Topic Wheels stay safe.',
                style: TextStyle(color: VillageColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              if (sorted.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No models downloaded yet.', style: TextStyle(color: VillageColors.muted)),
                )
              else
                ...sorted.map(
                  (m) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.name),
                    subtitle: Text(m.sizeLabel),
                    trailing: TextButton(
                      onPressed: () async {
                        await widget.vm.downloader.delete(m);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      style: TextButton.styleFrom(foregroundColor: VillageColors.danger),
                      child: const Text('Remove'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    return ListenableBuilder(
      listenable: Listenable.merge([vm, vm.downloader]),
      builder: (context, _) {
        final dev = vm.device;
        final pair = ModelSpec.recommendedPair(dev);
        final all = vm.downloader.allModels;
        final installed = vm.downloader.installedSpecs.where(_matchesQuery).toList();
        final availableNotInstalled = ModelSpec.catalog
            .where((m) => !vm.downloader.isInstalled(m.id) && m.fitsDevice(dev) && _matchesQuery(m))
            .toList();
        final advancedTooLarge = ModelSpec.catalog
            .where((m) => !vm.downloader.isInstalled(m.id) && !m.fitsDevice(dev) && _matchesQuery(m))
            .toList();

        return RefreshIndicator(
          onRefresh: vm.refreshDevice,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                children: [
                  // Device RAM banner
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.memory_rounded, color: VillageColors.fast, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(dev.deviceModel, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: VillageColors.tool.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: VillageColors.tool.withValues(alpha: 0.35)),
                                ),
                                child: Text(
                                  dev.tier.title,
                                  style: const TextStyle(color: VillageColors.tool, fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(dev.tier.subtitle, style: const TextStyle(color: VillageColors.muted, fontSize: 12.5)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              _DeviceStat('RAM', '${dev.totalRamGb.toStringAsFixed(1)} GB'),
                              _DeviceStat('Free RAM', '${(dev.availableRamMb / 1024).toStringAsFixed(1)} GB'),
                              _DeviceStat('Safe Cap', '${(dev.safeModelRamBudgetMb / 1024).toStringAsFixed(2)} GB'),
                              _DeviceStat('Temp', dev.thermalLabel),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // One-tap Recommended Relay Pair
                  Card(
                    color: VillageColors.surfaceAlt,
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'RECOMMENDED RELAY PAIR',
                            style: TextStyle(fontSize: 11, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: VillageColors.fast),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${pair.fast.name} + ${pair.smart.name}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Smoothly swaps Fast (${pair.fast.sizeLabel}) ↔ Smart (${pair.smart.sizeLabel}) mid-chat, loading only one in RAM at a time.',
                            style: const TextStyle(color: VillageColors.muted, fontSize: 12.5),
                          ),
                          const SizedBox(height: 10),
                          Builder(builder: (_) {
                            final bothInstalled = vm.downloader.isInstalled(pair.fast.id) &&
                                vm.downloader.isInstalled(pair.smart.id);
                            final busy = vm.downloader.progressFor(pair.fast.id)?.isDownloading == true ||
                                vm.downloader.progressFor(pair.smart.id)?.isDownloading == true;
                            return SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: (bothInstalled || busy)
                                    ? null
                                    : () async {
                                        await vm.updateSettings(
                                          vm.settings.copyWith(
                                            preferredFastId: pair.fast.id,
                                            preferredSmartId: pair.smart.id,
                                          ),
                                        );
                                        if (!vm.downloader.isInstalled(pair.fast.id)) {
                                          await vm.downloader.download(pair.fast);
                                        }
                                        if (!vm.downloader.isInstalled(pair.smart.id)) {
                                          await vm.downloader.download(pair.smart);
                                        }
                                      },
                                icon: Icon(bothInstalled ? Icons.check_circle_outline : Icons.download_rounded, size: 18),
                                label: Text(
                                  bothInstalled
                                      ? 'Recommended Pair Ready'
                                      : busy
                                          ? 'Downloading…'
                                          : 'Download Both (${((pair.fast.sizeMb + pair.smart.sizeMb) / 1024).toStringAsFixed(2)} GB)',
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),

                  // YOUR MODELS (installed)
                  if (installed.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const _SectionLabel('YOUR MODELS'),
                    const SizedBox(height: 8),
                    Card(
                      child: Column(
                        children: [
                          for (var i = 0; i < installed.length; i++) ...[
                            if (i > 0) const Divider(height: 1, color: VillageColors.border),
                            _InstalledRow(
                              spec: installed[i],
                              vm: vm,
                              icon: _catIcon(installed[i].category),
                              color: _catColor(installed[i].category),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  // GET MORE MODELS + Search bar
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const _SectionLabel('GET MORE MODELS'),
                      const Spacer(),
                      Text(
                        '${all.length} total',
                        style: const TextStyle(fontSize: 11.5, color: VillageColors.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _query = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search Bonsai, LFM3, Gemma 4, Phi-4, Qwen…',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 10),

                  if (availableNotInstalled.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          _query.isNotEmpty
                              ? 'No matching models fit this device right now.'
                              : 'Everything that fits this device is already installed.',
                          style: const TextStyle(color: VillageColors.muted, fontSize: 13),
                        ),
                      ),
                    )
                  else
                    for (final m in availableNotInstalled) ...[
                      _DownloadCard(
                        spec: m,
                        vm: vm,
                        icon: _catIcon(m.category),
                        color: _catColor(m.category),
                        fits: true,
                      ),
                      const SizedBox(height: 8),
                    ],

                  // Collapsible Advanced / Not available on this device
                  if (advancedTooLarge.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                        title: const Text(
                          'Advanced',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: VillageColors.muted),
                        ),
                        children: [
                          Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(14, 12, 14, 6),
                                  child: Text(
                                    'Not recommended on this device',
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: VillageColors.muted),
                                  ),
                                ),
                                for (var i = 0; i < advancedTooLarge.length; i++) ...[
                                  if (i > 0) const Divider(height: 1, color: VillageColors.border),
                                  _AdvancedRow(
                                    spec: advancedTooLarge[i],
                                    vm: vm,
                                    icon: _catIcon(advancedTooLarge[i].category),
                                    color: _catColor(advancedTooLarge[i].category),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Import custom GGUF
                  const SizedBox(height: 14),
                  Card(
                    child: ListTile(
                      leading: _importing
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.file_open_outlined, color: VillageColors.fast),
                      title: const Text(
                        'Import model file (GGUF)',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                      ),
                      subtitle: const Text(
                        'Add any .gguf model you already saved. Village AI checks compatibility before loading.',
                        style: TextStyle(fontSize: 12, color: VillageColors.muted),
                      ),
                      onTap: _importing ? null : _handleImport,
                    ),
                  ),

                  // Phone storage segmented bar
                  const SizedBox(height: 14),
                  _StorageCard(
                    device: dev,
                    modelsBytes: vm.downloader.totalModelsBytes,
                    onFreeUp: () => _showFreeUpSheet(context, vm.downloader.installedSpecs),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: VillageColors.muted,
      ),
    );
  }
}

class _DeviceStat extends StatelessWidget {
  const _DeviceStat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: VillageColors.muted)),
        Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _InstalledRow extends StatelessWidget {
  const _InstalledRow({
    required this.spec,
    required this.vm,
    required this.icon,
    required this.color,
  });

  final ModelSpec spec;
  final ChatViewModel vm;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isFast = vm.settings.preferredFastId == spec.id;
    final isSmart = vm.settings.preferredSmartId == spec.id;
    final inUse = isFast || isSmart;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(spec.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                    if (inUse)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: VillageColors.tool.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          isFast && isSmart
                              ? '✓ Fast + Smart'
                              : isFast
                                  ? '✓ Fast Brain'
                                  : '✓ Smart Brain',
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: VillageColors.tool),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(spec.tagline, style: const TextStyle(fontSize: 12, color: VillageColors.muted)),
                const SizedBox(height: 5),
                Text(
                  '${spec.sizeLabel} · ~${(spec.estimatedRamMb / 1024).toStringAsFixed(1)} GB RAM',
                  style: const TextStyle(fontSize: 11.5, color: VillageColors.muted),
                ),
              ],
            ),
          ),
          if (!inUse)
            TextButton(
              onPressed: () {
                if (spec.role == BrainRole.fast) {
                  vm.updateSettings(vm.settings.copyWith(preferredFastId: spec.id));
                } else {
                  vm.updateSettings(vm.settings.copyWith(preferredSmartId: spec.id));
                }
              },
              child: const Text('Use'),
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, size: 19, color: VillageColors.muted),
            onSelected: (val) async {
              if (val == 'fast') {
                await vm.updateSettings(vm.settings.copyWith(preferredFastId: spec.id));
              } else if (val == 'smart') {
                await vm.updateSettings(vm.settings.copyWith(preferredSmartId: spec.id));
              } else if (val == 'delete') {
                await vm.downloader.delete(spec);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'fast', child: Text('Use as Fast Brain')),
              PopupMenuItem(value: 'smart', child: Text('Use as Smart Brain')),
              PopupMenuItem(value: 'delete', child: Text('Delete model')),
            ],
          ),
        ],
      ),
    );
  }
}

class _DownloadCard extends StatelessWidget {
  const _DownloadCard({
    required this.spec,
    required this.vm,
    required this.icon,
    required this.color,
    required this.fits,
  });

  final ModelSpec spec;
  final ChatViewModel vm;
  final IconData icon;
  final Color color;
  final bool fits;

  @override
  Widget build(BuildContext context) {
    final prog = vm.downloader.progressFor(spec.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(spec.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                      Text(spec.tagline, style: const TextStyle(fontSize: 12, color: VillageColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${spec.sizeLabel} · ~${(spec.estimatedRamMb / 1024).toStringAsFixed(1)} GB RAM · ${spec.role == BrainRole.fast ? 'Fast' : 'Smart'}',
                  style: const TextStyle(fontSize: 11.5, color: VillageColors.muted),
                ),
                const Spacer(),
                if (prog?.isDownloading == true)
                  OutlinedButton(
                    onPressed: () => vm.downloader.cancel(spec.id),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    child: const Text('Pause'),
                  )
                else
                  FilledButton(
                    onPressed: () => vm.downloader.download(spec),
                    style: FilledButton.styleFrom(
                      backgroundColor: fits ? color : VillageColors.surfaceAlt,
                      foregroundColor: fits ? const Color(0xFF04131C) : VillageColors.text,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    child: Text(prog != null && prog.downloadedBytes > 0 ? 'Resume' : 'Get'),
                  ),
              ],
            ),
            if (prog != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: prog.fraction,
                  minHeight: 6,
                  backgroundColor: VillageColors.surfaceAlt,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                prog.error ?? '${(prog.fraction * 100).round()}% · ${prog.speedLabel} ${prog.etaLabel}',
                style: TextStyle(fontSize: 11, color: prog.error != null ? VillageColors.smart : VillageColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AdvancedRow extends StatelessWidget {
  const _AdvancedRow({
    required this.spec,
    required this.vm,
    required this.icon,
    required this.color,
  });

  final ModelSpec spec;
  final ChatViewModel vm;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final prog = vm.downloader.progressFor(spec.id);
    return ListTile(
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(spec.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${spec.minTier.minMemoryLabel} · ${spec.sizeLabel}',
        style: const TextStyle(fontSize: 12, color: VillageColors.muted),
      ),
      trailing: prog?.isDownloading == true
          ? TextButton(
              onPressed: () => vm.downloader.cancel(spec.id),
              child: Text('${(prog!.fraction * 100).round()}%'),
            )
          : TextButton(
              onPressed: () => vm.downloader.download(spec),
              child: const Text('Try'),
            ),
    );
  }
}

class _StorageCard extends StatelessWidget {
  const _StorageCard({
    required this.device,
    required this.modelsBytes,
    required this.onFreeUp,
  });

  final DeviceProfile device;
  final int modelsBytes;
  final VoidCallback onFreeUp;

  @override
  Widget build(BuildContext context) {
    final totalGb = device.totalStorageGb > 0 ? device.totalStorageGb : 128.0;
    final freeGb = device.freeStorageGb.clamp(0.0, totalGb);
    final modelsGb = (modelsBytes / (1024 * 1024 * 1024)).clamp(0.0, totalGb);
    final systemGb = (totalGb - freeGb - modelsGb).clamp(0.0, totalGb);
    final sysFlex = ((systemGb / totalGb) * 1000).round().clamp(1, 1000);
    final modFlex = ((modelsGb / totalGb) * 1000).round().clamp(modelsGb > 0.05 ? 12 : 0, 1000);
    final freeFlex = ((freeGb / totalGb) * 1000).round().clamp(1, 1000);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Phone storage', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${freeGb.toStringAsFixed(1)} GB free · ', style: const TextStyle(fontSize: 12, color: VillageColors.muted)),
                GestureDetector(
                  onTap: onFreeUp,
                  child: const Text('Free up…', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: VillageColors.fast)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: [
                    Expanded(flex: sysFlex, child: Container(color: VillageColors.border)),
                    if (modFlex > 0)
                      Expanded(flex: modFlex, child: Container(color: VillageColors.text)),
                    Expanded(flex: freeFlex, child: Container(color: VillageColors.surfaceAlt)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Apps & system (${systemGb.toStringAsFixed(1)} GB)   ·   Village AI models (${modelsGb.toStringAsFixed(2)} GB)',
              style: const TextStyle(fontSize: 11.5, color: VillageColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
