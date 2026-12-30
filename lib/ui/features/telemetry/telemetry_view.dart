import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/models/device_profile.dart';
import '../../../domain/models/model_spec.dart';
import '../../../domain/models/telemetry_sample.dart';
import '../../core/jarvis_orb.dart';
import '../../core/theme.dart';
import '../chat/chat_view_model.dart';

class TelemetryView extends StatefulWidget {
  const TelemetryView({super.key, required this.vm});
  final ChatViewModel vm;

  @override
  State<TelemetryView> createState() => _TelemetryViewState();
}

class _TelemetryViewState extends State<TelemetryView> {
  bool _showLabRef = false;

  Color _laneColor(LaneKind lane) => switch (lane) {
        LaneKind.cache => VillageColors.cache,
        LaneKind.tool => VillageColors.tool,
        LaneKind.fast => VillageColors.fast,
        LaneKind.smart => VillageColors.smart,
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.vm, widget.vm.downloader]),
      builder: (context, _) {
        final vm = widget.vm;
        final dev = vm.device;
        final tel = vm.telemetry;
        final samples = tel.samples;
        final aiSamples = tel.aiSamples;
        final loadedId = vm.relay.loadedModelId;
        final loadedSpec = loadedId != null
            ? ModelSpec.byId(loadedId, extra: vm.downloader.importedModels)
            : null;

        final freeFrac = dev.totalRamMb > 0
            ? (dev.availableRamMb / dev.totalRamMb).clamp(0.0, 1.0)
            : 0.0;
        final ramColor = dev.lowMemory || freeFrac < 0.18
            ? VillageColors.danger
            : freeFrac < 0.30
                ? VillageColors.smart
                : VillageColors.fast;

        final modelRows = _showLabRef || tel.modelSummaries.isEmpty
            ? kLabReferenceBenchmarks
            : tel.modelSummaries;
        final showingLab = _showLabRef || tel.modelSummaries.isEmpty;

        return RefreshIndicator(
          onRefresh: vm.refreshDevice,
          color: VillageColors.fast,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
                children: [
                  // 1. Live System Readiness Strip
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          _ArcGauge(
                            fraction: freeFrac,
                            color: ramColor,
                            centerTop: (dev.availableRamMb / 1024).toStringAsFixed(1),
                            centerBottom: 'GB FREE',
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    JarvisOrb(
                                      size: 16,
                                      color: vm.isBusy ? VillageColors.smart : VillageColors.tool,
                                      isActive: vm.isBusy,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        dev.deviceModel.toUpperCase(),
                                        style: VillageType.hudLabel.copyWith(color: VillageColors.text),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _HudKV('TOTAL RAM', '${dev.totalRamGb.toStringAsFixed(1)} GB · ${dev.tier.title}'),
                                _HudKV('SAFE CAP', '${(dev.safeModelRamBudgetMb / 1024).toStringAsFixed(2)} GB single model'),
                                _HudKV('THERMAL', dev.thermalLabel),
                                _HudKV(
                                  'WARM CORE',
                                  loadedSpec != null ? loadedSpec.shortName : 'Standby (0 MB)',
                                  valueColor: loadedSpec != null ? VillageColors.fast : VillageColors.muted,
                                ),
                                if (loadedSpec != null) ...[
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      vm.unloadNow();
                                    },
                                    icon: const Icon(Icons.cleaning_services_outlined, size: 14),
                                    label: const Text('Release RAM', style: TextStyle(fontSize: 12)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: VillageColors.fast,
                                      side: BorderSide(color: VillageColors.fast.withValues(alpha: 0.4)),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. 2x2 Minimalist KPI Tiles
                  Row(
                    children: [
                      Expanded(
                        child: _KpiTile(
                          label: 'AVG SPEED',
                          value: tel.avgTokPerSec != null
                              ? tel.avgTokPerSec!.toStringAsFixed(1)
                              : '—',
                          unit: 'tok/s',
                          accent: VillageColors.fast,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiTile(
                          label: 'MEDIAN START',
                          value: tel.medianFirstWordMs != null
                              ? '${tel.medianFirstWordMs}'
                              : '—',
                          unit: 'ms',
                          accent: VillageColors.tool,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _KpiTile(
                          label: 'MID-CHAT SWAPS',
                          value: '${tel.totalSwaps}',
                          unit: 'relay',
                          accent: VillageColors.wheel,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiTile(
                          label: 'FREE HITS',
                          value: '${tel.freeHits}',
                          unit: 'zero-RAM',
                          accent: VillageColors.cache,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 3. Speed Trend Chart (tok/s)
                  _ChartCard(
                    title: 'SPEED TREND',
                    subtitle: 'Tokens per second across recent local AI turns (violet halo = mid-chat switch)',
                    badge: tel.peakTokPerSec != null
                        ? 'PEAK ${tel.peakTokPerSec!.toStringAsFixed(1)}'
                        : 'LIVE',
                    badgeColor: VillageColors.fast,
                    child: aiSamples.isEmpty
                        ? const _EmptyChartHint(
                            icon: Icons.show_chart_rounded,
                            text: 'Run a chat with a downloaded model to plot real speed on this phone.',
                          )
                        : SizedBox(
                            height: 150,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _SpeedLinePainter(
                                samples: aiSamples.length > 20
                                    ? aiSamples.sublist(aiSamples.length - 20)
                                    : aiSamples,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),

                  // 4. First-Word Latency Bars
                  _ChartCard(
                    title: 'FIRST-WORD WAIT',
                    subtitle: 'Milliseconds until the first answer appears (shorter is snappier)',
                    badge: '${samples.length} TURNS',
                    badgeColor: VillageColors.tool,
                    child: samples.isEmpty
                        ? const _EmptyChartHint(
                            icon: Icons.bar_chart_rounded,
                            text: 'Try a Free Math prompt ("15% of 4800") to see instant vs AI latency.',
                          )
                        : Column(
                            children: [
                              SizedBox(
                                height: 128,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: _LatencyBarPainter(
                                    samples: samples.length > 18
                                        ? samples.sublist(samples.length - 18)
                                        : samples,
                                    colorFor: _laneColor,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _LegendDot(label: 'Free / Cache', color: VillageColors.tool),
                                  SizedBox(width: 14),
                                  _LegendDot(label: 'Fast Brain', color: VillageColors.fast),
                                  SizedBox(width: 14),
                                  _LegendDot(label: 'Smart Brain', color: VillageColors.smart),
                                ],
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),

                  // 5. Lane Distribution Donut Ring
                  _ChartCard(
                    title: 'ENERGY & ROUTING SPLIT',
                    subtitle: 'How often Village AI avoided loading a heavier brain',
                    badge: samples.isNotEmpty
                        ? '${((tel.freeHits / samples.length) * 100).round()}% FREE'
                        : 'IDLE',
                    badgeColor: VillageColors.cache,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 108,
                          height: 108,
                          child: CustomPaint(
                            painter: _DonutPainter(
                              freeCount: tel.freeHits,
                              fastCount: tel.fastTurns,
                              smartCount: tel.smartTurns,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${samples.length}',
                                    style: VillageType.mono.copyWith(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Text('TURNS', style: TextStyle(fontSize: 9.5, color: VillageColors.muted, letterSpacing: 1)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            children: [
                              _SplitRow('Free / Saved', tel.freeHits, samples.length, VillageColors.tool),
                              const SizedBox(height: 8),
                              _SplitRow('Fast Brain', tel.fastTurns, samples.length, VillageColors.fast),
                              const SizedBox(height: 8),
                              _SplitRow('Smart Brain', tel.smartTurns, samples.length, VillageColors.smart),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 6. Model Speed Comparison (This Phone vs Lab Reference)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text('MODEL SPEED COMPARISON', style: VillageType.hudLabel),
                              ),
                              SegmentedButton<bool>(
                                showSelectedIcon: false,
                                style: ButtonStyle(
                                  visualDensity: VisualDensity.compact,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  textStyle: WidgetStateProperty.all(
                                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                segments: const [
                                  ButtonSegment(value: false, label: Text('Phone')),
                                  ButtonSegment(value: true, label: Text('Lab')),
                                ],
                                selected: {showingLab},
                                onSelectionChanged: (sel) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _showLabRef = sel.first);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            showingLab
                                ? (tel.modelSummaries.isEmpty
                                    ? 'No phone runs yet — showing exact Linux lab baseline (llama-server v1.2.0).'
                                    : 'Exact Linux lab baseline (llama-server v1.2.0, thinking off).')
                                : 'Real measured average speed across models run on this device.',
                            style: const TextStyle(fontSize: 12, color: VillageColors.muted),
                          ),
                          const SizedBox(height: 14),
                          Builder(
                            builder: (_) {
                              final maxTps = modelRows
                                  .map((m) => m.avgTokPerSec)
                                  .fold<double>(1.0, (a, b) => b > a ? b : a);
                              return Column(
                                children: modelRows.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final m = entry.value;
                                  final barColor = idx == 0
                                      ? VillageColors.fast
                                      : idx == 1
                                          ? VillageColors.tool
                                          : VillageColors.smart;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                m.label,
                                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                                              ),
                                            ),
                                            Text(
                                              '${m.avgTokPerSec.toStringAsFixed(1)} tok/s',
                                              style: VillageType.mono.copyWith(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: barColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(99),
                                          child: LinearProgressIndicator(
                                            value: (m.avgTokPerSec / maxTps).clamp(0.05, 1.0),
                                            minHeight: 7,
                                            backgroundColor: VillageColors.surfaceAlt,
                                            color: barColor,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          showingLab && m.note != null
                                              ? '${m.note} · ~${m.ramHintMb ?? 0} MB RAM'
                                              : '${m.turns} turn(s) · avg first word ${m.avgFirstWordMs} ms',
                                          style: const TextStyle(fontSize: 11, color: VillageColors.muted),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (samples.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          vm.clearTelemetry();
                        },
                        icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                        label: const Text('Clear pulse history'),
                        style: TextButton.styleFrom(foregroundColor: VillageColors.muted),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ArcGauge extends StatelessWidget {
  const _ArcGauge({
    required this.fraction,
    required this.color,
    required this.centerTop,
    required this.centerBottom,
  });

  final double fraction;
  final Color color;
  final String centerTop;
  final String centerBottom;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: CustomPaint(
        painter: _ArcGaugePainter(fraction: fraction, color: color),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerTop,
                style: VillageType.mono.copyWith(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                centerBottom,
                style: const TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w700,
                  color: VillageColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  const _ArcGaugePainter({required this.fraction, required this.color});
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 - 6;
    final rect = Rect.fromCircle(center: center, radius: r);
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;

    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = VillageColors.surfaceAlt,
    );

    canvas.drawArc(
      rect,
      start,
      sweep * fraction.clamp(0.03, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = color,
    );

    // Inner hairline accent
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r - 11),
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(covariant _ArcGaugePainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.color != color;
}

class _HudKV extends StatelessWidget {
  const _HudKV(this.label, this.value, {this.valueColor = VillageColors.text});
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: const TextStyle(fontSize: 10, color: VillageColors.muted, letterSpacing: 0.7),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: VillageType.mono.copyWith(fontSize: 11.5, color: valueColor, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VillageColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VillageColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(label, style: VillageType.hudLabel.copyWith(fontSize: 10)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: VillageType.mono.copyWith(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: VillageColors.text,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                unit,
                style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.badgeColor,
    required this.child,
  });

  final String title;
  final String subtitle;
  final String badge;
  final Color badgeColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: VillageType.hudLabel)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    badge,
                    style: VillageType.mono.copyWith(
                      fontSize: 10,
                      color: badgeColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 11.8, color: VillageColors.muted)),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _EmptyChartHint extends StatelessWidget {
  const _EmptyChartHint({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
      decoration: BoxDecoration(
        color: VillageColors.surfaceAlt.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: VillageColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: VillageColors.muted, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 12.5, color: VillageColors.muted, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

class _SpeedLinePainter extends CustomPainter {
  const _SpeedLinePainter({required this.samples});
  final List<TelemetrySample> samples;

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 34.0;
    const padR = 10.0;
    const padT = 10.0;
    const padB = 18.0;
    final w = size.width - padL - padR;
    final h = size.height - padT - padB;
    if (w <= 0 || h <= 0 || samples.isEmpty) return;

    final maxVal = math.max(
      10.0,
      samples.map((s) => s.tokensPerSecond ?? 0).reduce(math.max) * 1.18,
    );

    // Subtle grid hairlines + labels
    final gridPaint = Paint()
      ..color = VillageColors.border
      ..strokeWidth = 0.8;
    for (var i = 0; i <= 2; i++) {
      final y = padT + (h * i / 2);
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), gridPaint);
      final labelVal = (maxVal * (1 - i / 2)).round().toString();
      final tp = TextPainter(
        text: TextSpan(
          text: labelVal,
          style: const TextStyle(fontSize: 9.5, color: VillageColors.muted, fontFamily: 'monospace'),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 6, y - tp.height / 2));
    }

    final points = <Offset>[];
    final step = samples.length > 1 ? w / (samples.length - 1) : 0.0;
    for (var i = 0; i < samples.length; i++) {
      final x = samples.length == 1 ? padL + w / 2 : padL + i * step;
      final v = (samples[i].tokensPerSecond ?? 0).clamp(0.0, maxVal);
      final y = padT + h - (v / maxVal) * h;
      points.add(Offset(x, y));
    }

    if (points.length >= 2) {
      final linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].dx, points[i].dy);
      }

      final areaPath = Path.from(linePath)
        ..lineTo(points.last.dx, padT + h)
        ..lineTo(points.first.dx, padT + h)
        ..close();

      canvas.drawPath(
        areaPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              VillageColors.fast.withValues(alpha: 0.28),
              VillageColors.fast.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(padL, padT, w, h)),
      );

      canvas.drawPath(
        linePath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeJoin = StrokeJoin.round
          ..color = VillageColors.fast,
      );
    }

    for (var i = 0; i < points.length; i++) {
      final s = samples[i];
      final dotColor = s.lane == LaneKind.smart ? VillageColors.smart : VillageColors.fast;
      if (s.swappedMidChat) {
        canvas.drawCircle(
          points[i],
          6.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = VillageColors.wheel,
        );
      }
      canvas.drawCircle(points[i], 3.5, Paint()..color = dotColor);
      canvas.drawCircle(points[i], 1.4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedLinePainter oldDelegate) =>
      oldDelegate.samples != samples;
}

class _LatencyBarPainter extends CustomPainter {
  const _LatencyBarPainter({required this.samples, required this.colorFor});
  final List<TelemetrySample> samples;
  final Color Function(LaneKind lane) colorFor;

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 40.0;
    const padR = 8.0;
    const padT = 8.0;
    const padB = 12.0;
    final w = size.width - padL - padR;
    final h = size.height - padT - padB;
    if (w <= 0 || h <= 0 || samples.isEmpty) return;

    final maxMs = math.max(
      500.0,
      samples.map((s) => s.firstWordMs.toDouble()).reduce(math.max) * 1.15,
    );

    final gridPaint = Paint()
      ..color = VillageColors.border
      ..strokeWidth = 0.8;
    for (var i = 0; i <= 2; i++) {
      final y = padT + (h * i / 2);
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), gridPaint);
      final msVal = (maxMs * (1 - i / 2)).round();
      final text = msVal >= 1000 ? '${(msVal / 1000).toStringAsFixed(1)}s' : '${msVal}ms';
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(fontSize: 9.0, color: VillageColors.muted, fontFamily: 'monospace'),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 5, y - tp.height / 2));
    }

    final slot = w / samples.length;
    final barW = math.min(18.0, math.max(5.0, slot * 0.62));
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final frac = (s.firstWordMs / maxMs).clamp(0.05, 1.0);
      final barH = h * frac;
      final left = padL + i * slot + (slot - barW) / 2;
      final top = padT + h - barH;
      final rrect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top, barW, barH),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(rrect, Paint()..color = colorFor(s.lane).withValues(alpha: 0.88));
    }
  }

  @override
  bool shouldRepaint(covariant _LatencyBarPainter oldDelegate) =>
      oldDelegate.samples != samples;
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.freeCount,
    required this.fastCount,
    required this.smartCount,
  });

  final int freeCount;
  final int fastCount;
  final int smartCount;

  @override
  void paint(Canvas canvas, Size size) {
    final total = freeCount + fastCount + smartCount;
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: r);
    const stroke = 10.0;

    if (total == 0) {
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = VillageColors.surfaceAlt,
      );
      return;
    }

    var start = -math.pi / 2;
    const gap = 0.06;
    final segs = [
      (freeCount, VillageColors.tool),
      (fastCount, VillageColors.fast),
      (smartCount, VillageColors.smart),
    ];
    final nonZero = segs.where((e) => e.$1 > 0).length;
    for (final (count, color) in segs) {
      if (count <= 0) continue;
      final rawSweep = (count / total) * math.pi * 2;
      final sweep = nonZero > 1 ? math.max(0.08, rawSweep - gap) : rawSweep;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
      start += rawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.freeCount != freeCount ||
      oldDelegate.fastCount != fastCount ||
      oldDelegate.smartCount != smartCount;
}

class _SplitRow extends StatelessWidget {
  const _SplitRow(this.label, this.count, this.total, this.color);
  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? ((count / total) * 100).round() : 0;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5))),
        Text(
          '$count ($pct%)',
          style: VillageType.mono.copyWith(fontSize: 12, color: VillageColors.muted),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 10.5, color: VillageColors.muted)),
      ],
    );
  }
}
