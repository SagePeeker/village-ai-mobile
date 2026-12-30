import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/models/device_profile.dart';
import '../../../domain/models/model_spec.dart';
import '../../../domain/models/wheel_note.dart';
import '../../core/jarvis_orb.dart';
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
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send([String? overrideText]) {
    final text = overrideText ?? _input.text;
    if (text.trim().isEmpty || widget.vm.isBusy) return;
    HapticFeedback.lightImpact();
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

  Color _modeColor(BrainMode mode) => switch (mode) {
        BrainMode.auto => VillageColors.fast,
        BrainMode.fast => VillageColors.tool,
        BrainMode.smart => VillageColors.smart,
      };

  void _copyText(BuildContext context, String text, {String label = 'Copied'}) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(label), duration: const Duration(milliseconds: 1400)),
    );
  }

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
                      color: VillageColors.borderBright,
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
                              Text('${s.pct}%', style: VillageType.mono.copyWith(fontSize: 11.5, color: VillageColors.muted)),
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
        final modeColor = _modeColor(vm.brainMode);

        return Column(
          children: [
            // Minimalist Jarvis HUD Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: const BoxDecoration(
                color: VillageColors.surface,
                border: Border(bottom: BorderSide(color: VillageColors.border)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: installedCount == 0
                          ? VillageColors.tool
                          : loadedSpec != null
                              ? VillageColors.fast
                              : VillageColors.muted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      installedCount == 0
                          ? 'Free helpers ready · Add models offline'
                          : loadedSpec != null
                              ? 'Warm: ${loadedSpec.shortName}'
                              : '$installedCount ready · Standby',
                      style: VillageType.mono.copyWith(fontSize: 11.5, color: VillageColors.muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // One-tap AUTO / FAST / SMART relay override pill
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      vm.cycleBrainMode();
                    },
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: modeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: modeColor.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            vm.brainMode == BrainMode.auto
                                ? Icons.auto_mode_rounded
                                : vm.brainMode == BrainMode.fast
                                    ? Icons.bolt_rounded
                                    : Icons.psychology_outlined,
                            size: 12,
                            color: modeColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            vm.brainMode.shortLabel,
                            style: VillageType.mono.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: modeColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (loadedSpec != null)
                    IconButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        vm.unloadNow();
                      },
                      icon: const Icon(Icons.cleaning_services_outlined, size: 17, color: VillageColors.muted),
                      tooltip: 'Free RAM',
                      visualDensity: VisualDensity.compact,
                    ),
                  if (installedCount == 0)
                    TextButton(
                      onPressed: widget.onOpenModels,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Models', style: TextStyle(fontSize: 12)),
                    )
                  else if (vm.messages.isNotEmpty)
                    IconButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        vm.clearChat();
                      },
                      icon: const Icon(Icons.delete_outline, size: 18, color: VillageColors.muted),
                      tooltip: 'Clear chat',
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),

            // Messages or Welcome Cockpit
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
                              onCopy: (txt, {String label = 'Copied'}) =>
                                  _copyText(context, txt, label: label),
                              onFeedback: (needsSmart, label) {
                                HapticFeedback.selectionClick();
                                vm.submitFeedback(item, needsSmart: needsSmart, label: label);
                              },
                              onRetrySmart: item.xray != null
                                  ? () {
                                      HapticFeedback.lightImpact();
                                      vm.sendMessage(
                                        item.xray!.prompt,
                                        forceRole: BrainRole.smart,
                                        bypassCache: true,
                                      );
                                    }
                                  : null,
                            );
                          },
                        ),
                ),
              ),
            ),

            // Calm live ticking relay status indicator
            if (vm.isBusy)
              _LivePhaseBar(
                startedMs: vm.activeStartedMs,
                phaseStatus: vm.phaseStatus.isEmpty ? 'Processing…' : vm.phaseStatus,
                accent: vm.isSwitching
                    ? VillageColors.wheel
                    : vm.activeLane != null
                        ? _laneColor(vm.activeLane!)
                        : VillageColors.fast,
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
                          foregroundColor: vm.isBusy ? Colors.white : const Color(0xFF021116),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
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

class _LivePhaseBar extends StatefulWidget {
  const _LivePhaseBar({
    required this.startedMs,
    required this.phaseStatus,
    required this.accent,
  });

  final int startedMs;
  final String phaseStatus;
  final Color accent;

  @override
  State<_LivePhaseBar> createState() => _LivePhaseBarState();
}

class _LivePhaseBarState extends State<_LivePhaseBar> {
  Timer? _timer;
  int _elapsedMs = 0;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      _elapsedMs = (DateTime.now().millisecondsSinceEpoch - widget.startedMs).clamp(0, 1 << 30);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secs = (_elapsedMs / 1000.0).toStringAsFixed(1);
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: widget.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: widget.accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          JarvisOrb(size: 14, color: widget.accent, isActive: true),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.phaseStatus,
              style: TextStyle(fontSize: 11.5, color: widget.accent),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${secs}s',
            style: VillageType.mono.copyWith(fontSize: 11, color: VillageColors.muted),
          ),
        ],
      ),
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
      ('Checklist', VillageColors.tool, 'find 1 red afghan apple'),
      ('Wheel + Fast', VillageColors.fast, 'Which bird cannot fly and swims for fish?'),
      ('Smart Puzzle', VillageColors.smart, 'I have 3 boxes labeled apples, oranges, and mixed, and every label is wrong. Which one box should I peek in to fix all three labels?'),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
      children: [
        Center(
          child: Column(
            children: [
              const JarvisOrb(size: 108, color: VillageColors.fast),
              const SizedBox(height: 14),
              Text(
                'SYSTEMS NOMINAL · ${vm.device.tier.title.toUpperCase()}',
                style: VillageType.hudLabel.copyWith(color: VillageColors.tool, fontSize: 10.5),
              ),
              const SizedBox(height: 8),
              const Text(
                'One chat. Right brain\nfor every message.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2),
              ),
              const SizedBox(height: 8),
              const Text(
                'Math and checklists run free instantly. Easy chats stay fast and cool, while tricky questions switch smoothly to a smarter local brain.',
                textAlign: TextAlign.center,
                style: TextStyle(color: VillageColors.muted, height: 1.45, fontSize: 13.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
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
                      'Download the recommended pair from Hugging Face to unlock offline chat.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: onOpenModels,
                    child: const Text('Models'),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        const Text('QUICK DIAGNOSTICS', style: VillageType.hudLabel),
        const SizedBox(height: 10),
        for (final (tag, color, prompt) in starters) ...[
          InkWell(
            onTap: () => onStarterTap(prompt),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: VillageColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: VillageColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PillBadge(label: tag, color: color),
                        const SizedBox(height: 6),
                        Text(prompt, style: const TextStyle(fontSize: 13.5, height: 1.35)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 17, color: VillageColors.muted),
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
    required this.onCopy,
    required this.onFeedback,
    this.onRetrySmart,
  });

  final ChatItem item;
  final String phaseStatus;
  final Color laneColor;
  final VoidCallback onTapXRay;
  final void Function(String text, {String label}) onCopy;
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
            color: VillageColors.fast.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VillageColors.fast.withValues(alpha: 0.35)),
          ),
          child: Text(item.text, style: const TextStyle(fontSize: 14.5, height: 1.4)),
        ),
      );
    }

    final xray = item.xray;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16, right: 16),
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
                    title: const Text('Thought process', style: TextStyle(fontSize: 12, color: VillageColors.muted)),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Text(item.thinking, style: const TextStyle(fontSize: 12.2, color: VillageColors.muted)),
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
                          const JarvisOrb(size: 16, color: VillageColors.fast, isActive: true),
                          const SizedBox(width: 10),
                          Text(
                            phaseStatus.isEmpty ? 'Thinking…' : phaseStatus,
                            style: const TextStyle(color: VillageColors.muted, fontSize: 13.5),
                          ),
                        ],
                      )
                    : _RichMarkdownText(
                        text: item.text,
                        onCopyCode: (code) => onCopy(code, label: 'Code copied'),
                      ),
              ),
            ),
            if (xray != null || (!item.isStreaming && item.text.isNotEmpty)) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (xray != null) ...[
                    GestureDetector(
                      onTap: onTapXRay,
                      child: _PillBadge(label: xray.lane.shortLabel, color: laneColor),
                    ),
                    if (xray.swappedMidChat)
                      const _PillBadge(label: 'Mid-chat switch', color: VillageColors.wheel),
                    if (xray.steer.hit)
                      _PillBadge(label: 'Wheel: ${xray.steer.chosenLabels.join(', ')}', color: VillageColors.wheel),
                    Text(
                      '${xray.firstWordMs} ms${xray.tokensPerSecond != null ? ' · ${xray.tokensPerSecond} tok/s' : ''}',
                      style: VillageType.mono.copyWith(fontSize: 11, color: VillageColors.muted),
                    ),
                    GestureDetector(
                      onTap: onTapXRay,
                      child: const Text(
                        'Why?',
                        style: TextStyle(fontSize: 11.5, color: VillageColors.fast, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  if (!item.isStreaming && item.text.isNotEmpty)
                    InkWell(
                      onTap: () => onCopy(item.text, label: 'Reply copied'),
                      borderRadius: BorderRadius.circular(99),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.copy_rounded, size: 12, color: VillageColors.muted),
                            SizedBox(width: 3),
                            Text('Copy', style: TextStyle(fontSize: 11, color: VillageColors.muted)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              if (xray != null && (xray.lane == LaneKind.fast || xray.lane == LaneKind.smart)) ...[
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

/// Zero-dependency lightweight Markdown renderer supporting bold, inline code,
/// fenced code blocks (with copy button), and bullet lists.
class _RichMarkdownText extends StatelessWidget {
  const _RichMarkdownText({required this.text, required this.onCopyCode});
  final String text;
  final void Function(String code) onCopyCode;

  @override
  Widget build(BuildContext context) {
    final blocks = <_MdBlock>[];
    final fenceRe = RegExp(r'```([A-Za-z0-9_+-]*)\n?([\s\S]*?)```');
    var cursor = 0;
    for (final m in fenceRe.allMatches(text)) {
      if (m.start > cursor) {
        final prose = text.substring(cursor, m.start).trim();
        if (prose.isNotEmpty) blocks.add(_MdBlock(isCode: false, text: prose));
      }
      blocks.add(_MdBlock(isCode: true, lang: m.group(1) ?? '', text: (m.group(2) ?? '').trimRight()));
      cursor = m.end;
    }
    if (cursor < text.length) {
      final tail = text.substring(cursor).trim();
      if (tail.isNotEmpty) blocks.add(_MdBlock(isCode: false, text: tail));
    }
    if (blocks.isEmpty) {
      return SelectableText(text, style: const TextStyle(fontSize: 14.5, color: VillageColors.text, height: 1.48));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks.asMap().entries.map((entry) {
        final i = entry.key;
        final b = entry.value;
        final pad = i == blocks.length - 1 ? 0.0 : 10.0;
        if (b.isCode) {
          return Container(
            width: double.infinity,
            margin: EdgeInsets.only(bottom: pad),
            decoration: BoxDecoration(
              color: VillageColors.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: VillageColors.borderBright),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: const BoxDecoration(
                    color: VillageColors.surfaceAlt,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(9)),
                    border: Border(bottom: BorderSide(color: VillageColors.border)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        b.lang.isEmpty ? 'CODE' : b.lang.toUpperCase(),
                        style: VillageType.hudLabel.copyWith(fontSize: 9.5),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => onCopyCode(b.text),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.copy_rounded, size: 12, color: VillageColors.fast),
                            SizedBox(width: 4),
                            Text('Copy', style: TextStyle(fontSize: 10.5, color: VillageColors.fast)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(10),
                  child: SelectableText(
                    b.text,
                    style: VillageType.mono.copyWith(fontSize: 12.2, height: 1.45),
                  ),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: EdgeInsets.only(bottom: pad),
          child: SelectableText.rich(
            TextSpan(
              style: const TextStyle(fontSize: 14.5, color: VillageColors.text, height: 1.48),
              children: _parseInline(b.text),
            ),
          ),
        );
      }).toList(),
    );
  }

  List<InlineSpan> _parseInline(String raw) {
    final normalized = raw.replaceAllMapped(
      RegExp(r'^[-*]\s+', multiLine: true),
      (_) => '• ',
    );
    final out = <InlineSpan>[];
    final tokenRe = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');
    var idx = 0;
    for (final m in tokenRe.allMatches(normalized)) {
      if (m.start > idx) {
        out.add(TextSpan(text: normalized.substring(idx, m.start)));
      }
      if (m.group(1) != null) {
        out.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w700)));
      } else if (m.group(2) != null) {
        out.add(
          TextSpan(
            text: m.group(2),
            style: VillageType.mono.copyWith(
              fontSize: 12.8,
              color: VillageColors.fast,
              backgroundColor: VillageColors.surfaceAlt,
            ),
          ),
        );
      }
      idx = m.end;
    }
    if (idx < normalized.length) {
      out.add(TextSpan(text: normalized.substring(idx)));
    }
    return out;
  }
}

class _MdBlock {
  const _MdBlock({required this.isCode, required this.text, this.lang = ''});
  final bool isCode;
  final String text;
  final String lang;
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
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.2),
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
        child: Text(label, style: const TextStyle(fontSize: 11.2, color: VillageColors.muted)),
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
          Text(title.toUpperCase(), style: VillageType.hudLabel.copyWith(fontSize: 10.5)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13.5, height: 1.35)),
        ],
      ),
    );
  }
}
