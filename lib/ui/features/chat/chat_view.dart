import 'package:flutter/material.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/models/device_profile.dart';
import '../../../domain/models/model_spec.dart';
import '../../../domain/models/wheel_note.dart';
import '../../core/theme.dart';
import 'chat_view_model.dart';

class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.vm,
    required this.onOpenModels,
  });

  final ChatViewModel vm;
  final VoidCallback onOpenModels;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send([String? overrideText]) {
    final text = overrideText ?? _input.text;
    if (text.trim().isEmpty || widget.vm.isBusy) return;
    if (overrideText == null) _input.clear();
    widget.vm.sendMessage(text);
    _scrollToBottom();
  }

  Color _laneColor(LaneKind lane) => switch (lane) {
        LaneKind.cache => VillageColors.cache,
        LaneKind.tool => VillageColors.tool,
        LaneKind.fast => VillageColors.fast,
        LaneKind.smart => VillageColors.smart,
      };

  void _showXRaySheet(BuildContext context, ChatItem item) {
    final xray = item.xray;
    if (xray == null) return;
    final color = _laneColor(xray.lane);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VillageColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: VillageColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _PillBadge(label: xray.lane.shortLabel, color: color),
                    if (xray.swappedMidChat) ...[
                      const SizedBox(width: 8),
                      const _PillBadge(label: 'Switched Mid-Chat', color: VillageColors.wheel),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  xray.modelName,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  xray.reason,
                  style: const TextStyle(color: VillageColors.muted, height: 1.4),
                ),
                const SizedBox(height: 16),
                _XRayRow(title: '1. Saved Memory', value: xray.cacheNote),
                _XRayRow(title: '2. Free Helper', value: xray.toolNote),
                _XRayRow(
                  title: '3. Topic Wheels',
                  value: xray.steer.hit
                      ? 'Pulled from: ${xray.steer.chosenLabels.join(', ')}'
                      : 'General chat — no wheel notes needed',
                ),
                if (xray.steer.hit) ...[
                  const SizedBox(height: 6),
                  ...xray.steer.scores.where((s) => s.score > 0).map(
                        (s) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 78,
                                child: Text(s.wheel.label, style: const TextStyle(fontSize: 12)),
                              ),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: s.pct / 100.0,
                                    minHeight: 7,
                                    backgroundColor: VillageColors.surfaceAlt,
                                    color: VillageColors.wheel,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('${s.pct}%', style: const TextStyle(fontSize: 12, color: VillageColors.muted)),
                            ],
                          ),
                        ),
                      ),
                ],
                const SizedBox(height: 8),
                _XRayRow(
                  title: '4. Difficulty Gauge',
                  value: '${(xray.complexityScore * 100).round()}% tricky (50% switches to Smart Brain)',
                ),
                _XRayRow(
                  title: '5. Speed & Memory',
                  value:
                      'First word: ${xray.firstWordMs} ms · Total: ${xray.totalMs} ms'
                      '${xray.tokensPerSecond != null ? ' · ${xray.tokensPerSecond} tok/s' : ''}'
                      '${xray.ramSnapshotMb != null ? ' · Free RAM: ${(xray.ramSnapshotMb! / 1024).toStringAsFixed(2)} GB' : ''}',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.vm, widget.vm.downloader]),
      builder: (context, _) {
        final vm = widget.vm;
        final installedCount = vm.downloader.installedIds.length;
        final loadedId = vm.relay.loadedModelId;
        final loadedSpec = loadedId != null
            ? ModelSpec.byId(loadedId, extra: vm.downloader.importedModels)
            : null;

        return Column(
          children: [
            // Compact status strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: const BoxDecoration(
                color: VillageColors.surface,
                border: Border(bottom: BorderSide(color: VillageColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      installedCount == 0
                          ? 'Free helpers active · Download models to chat offline'
                          : loadedSpec != null
                              ? 'Warm in RAM: ${loadedSpec.shortName} · ${vm.settings.autoSwitch ? 'Auto Relay ON' : 'Single Brain'}'
                              : '$installedCount model(s) ready · ${vm.settings.autoSwitch ? 'Auto Relay ON' : 'Single Brain'}',
                      style: const TextStyle(fontSize: 12.5, color: VillageColors.muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (installedCount == 0)
                    TextButton(
                      onPressed: widget.onOpenModels,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Models'),
                    )
                  else if (vm.messages.isNotEmpty)
                    IconButton(
                      onPressed: vm.clearChat,
                      icon: const Icon(Icons.delete_outline, size: 19),
                      tooltip: 'Clear chat',
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),

            // Messages or Welcome
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: vm.messages.isEmpty
                      ? _WelcomeState(
                          vm: vm,
                          onStarterTap: _send,
                          onOpenModels: widget.onOpenModels,
                        )
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                          itemCount: vm.messages.length,
                          itemBuilder: (context, index) {
                            final item = vm.messages[index];
                            return _MessageBubble(
                              item: item,
                              phaseStatus: item.isStreaming ? vm.phaseStatus : '',
                              laneColor: item.xray != null ? _laneColor(item.xray!.lane) : VillageColors.fast,
                              onTapXRay: () => _showXRaySheet(context, item),
                              onFeedback: (needsSmart, label) =>
                                  vm.submitFeedback(item, needsSmart: needsSmart, label: label),
                              onRetrySmart: item.xray != null
                                  ? () => vm.sendMessage(
                                        item.xray!.prompt,
                                        forceRole: BrainRole.smart,
                                        bypassCache: true,
                                      )
                                  : null,
                            );
                          },
                        ),
                ),
              ),
            ),

            // Calm inline switching indicator
            if (vm.isBusy && vm.phaseStatus.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  vm.phaseStatus,
                  style: const TextStyle(fontSize: 12, color: VillageColors.fast),
                ),
              ),

            // Composer
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Ask offline, do math, or test a puzzle…',
                          hintStyle: TextStyle(color: VillageColors.muted),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      width: 48,
                      child: FilledButton(
                        onPressed: vm.isBusy ? vm.stopGeneration : () => _send(),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: vm.isBusy ? VillageColors.danger : VillageColors.fast,
                          foregroundColor: vm.isBusy ? Colors.white : const Color(0xFF04131C),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Icon(vm.isBusy ? Icons.stop_rounded : Icons.arrow_upward_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WelcomeState extends StatelessWidget {
  const _WelcomeState({
    required this.vm,
    required this.onStarterTap,
    required this.onOpenModels,
  });

  final ChatViewModel vm;
  final void Function(String prompt) onStarterTap;
  final VoidCallback onOpenModels;

  @override
  Widget build(BuildContext context) {
    final starters = [
      ('Free Math', VillageColors.tool, 'What is 15% of 4800?'),
      ('Exact Checklist', VillageColors.tool, 'find 1 red afghan apple'),
      ('Wheel + Fast', VillageColors.fast, 'Which bird cannot fly and swims for fish?'),
      ('Smart Puzzle', VillageColors.smart, 'I have 3 boxes labeled apples, oranges, and mixed, and every label is wrong. Which one box should I peek in to fix all three labels?'),
    ];
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const SizedBox(height: 16),
        Text(
          'Private Offline AI · ${vm.device.tier.title}',
          style: const TextStyle(color: VillageColors.tool, fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        const Text(
          'One chat. Right brain for every message.',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2),
        ),
        const SizedBox(height: 8),
        const Text(
          'Village AI runs math and checklists instantly for free, uses a fast cool brain for easy chats, and smoothly switches to a smarter brain mid-conversation when a question gets tricky — even on 6 GB RAM phones.',
          style: TextStyle(color: VillageColors.muted, height: 1.45),
        ),
        const SizedBox(height: 16),
        if (vm.downloader.installedIds.isEmpty)
          Card(
            color: VillageColors.surfaceAlt,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.download_for_offline_outlined, color: VillageColors.fast),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Download the recommended model pair for your phone to unlock full offline chat.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: onOpenModels,
                    child: const Text('Get Models'),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        const Text(
          'TRY ONE NOW',
          style: TextStyle(fontSize: 11.5, letterSpacing: 0.7, fontWeight: FontWeight.w700, color: VillageColors.muted),
        ),
        const SizedBox(height: 10),
        for (final (tag, color, prompt) in starters) ...[
          InkWell(
            onTap: () => onStarterTap(prompt),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: VillageColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: VillageColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PillBadge(label: tag, color: color),
                  const SizedBox(height: 6),
                  Text(prompt, style: const TextStyle(fontSize: 14)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.item,
    required this.phaseStatus,
    required this.laneColor,
    required this.onTapXRay,
    required this.onFeedback,
    this.onRetrySmart,
  });

  final ChatItem item;
  final String phaseStatus;
  final Color laneColor;
  final VoidCallback onTapXRay;
  final void Function(bool needsSmart, String label) onFeedback;
  final VoidCallback? onRetrySmart;

  @override
  Widget build(BuildContext context) {
    if (item.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, left: 42),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: VillageColors.fast.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VillageColors.fast.withValues(alpha: 0.35)),
          ),
          child: Text(item.text, style: const TextStyle(fontSize: 15, height: 1.4)),
        ),
      );
    }

    final xray = item.xray;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16, right: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.thinking.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 10),
                    collapsedBackgroundColor: VillageColors.surfaceAlt,
                    backgroundColor: VillageColors.surfaceAlt,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    title: const Text('Thought process', style: TextStyle(fontSize: 12.5, color: VillageColors.muted)),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Text(item.thinking, style: const TextStyle(fontSize: 12.5, color: VillageColors.muted)),
                      ),
                    ],
                  ),
                ),
              ),
            InkWell(
              onTap: xray != null ? onTapXRay : null,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: VillageColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: VillageColors.border),
                ),
                child: item.text.isEmpty && item.isStreaming
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            phaseStatus.isEmpty ? 'Thinking…' : phaseStatus,
                            style: const TextStyle(color: VillageColors.muted, fontSize: 13.5),
                          ),
                        ],
                      )
                    : _SimpleFormattedText(item.text),
              ),
            ),
            if (xray != null) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  GestureDetector(
                    onTap: onTapXRay,
                    child: _PillBadge(label: xray.lane.shortLabel, color: laneColor),
                  ),
                  if (xray.swappedMidChat)
                    const _PillBadge(label: 'Mid-chat switch', color: VillageColors.wheel),
                  if (xray.steer.hit)
                    _PillBadge(label: 'Wheel: ${xray.steer.chosenLabels.join(', ')}', color: VillageColors.wheel),
                  Text(
                    '${xray.firstWordMs} ms',
                    style: const TextStyle(fontSize: 11.5, color: VillageColors.muted),
                  ),
                  GestureDetector(
                    onTap: onTapXRay,
                    child: const Text(
                      'Why?',
                      style: TextStyle(fontSize: 11.5, color: VillageColors.fast, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              if (xray.lane == LaneKind.fast || xray.lane == LaneKind.smart) ...[
                const SizedBox(height: 6),
                if (item.feedbackGiven != null)
                  Text(
                    'Learned: ${item.feedbackGiven}',
                    style: const TextStyle(fontSize: 11.5, color: VillageColors.tool),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _SmallActionChip(
                        label: 'Right brain',
                        onTap: () => onFeedback(xray.lane == LaneKind.smart, 'Right brain'),
                      ),
                      if (xray.lane == LaneKind.fast) ...[
                        _SmallActionChip(
                          label: 'Need Smart',
                          onTap: () => onFeedback(true, 'Need Smart Brain'),
                        ),
                        if (onRetrySmart != null)
                          _SmallActionChip(label: 'Retry Smart', onTap: onRetrySmart!),
                      ] else
                        _SmallActionChip(
                          label: 'Fast was enough',
                          onTap: () => onFeedback(false, 'Fast was enough'),
                        ),
                    ],
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SimpleFormattedText extends StatelessWidget {
  const _SimpleFormattedText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final parts = text.split('**');
    for (var i = 0; i < parts.length; i++) {
      spans.add(
        TextSpan(
          text: parts[i],
          style: TextStyle(
            fontWeight: i.isOdd ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      );
    }
    return SelectableText.rich(
      TextSpan(
        style: const TextStyle(fontSize: 15, color: VillageColors.text, height: 1.48),
        children: spans,
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

class _SmallActionChip extends StatelessWidget {
  const _SmallActionChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: VillageColors.surfaceAlt,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: VillageColors.border),
        ),
        child: Text(label, style: const TextStyle(fontSize: 11.5, color: VillageColors.muted)),
      ),
    );
  }
}

class _XRayRow extends StatelessWidget {
  const _XRayRow({required this.title, required this.value});
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: VillageColors.muted, letterSpacing: 0.5),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13.5, height: 1.35)),
        ],
      ),
    );
  }
}
