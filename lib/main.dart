import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/services/complexity_router.dart';
import 'data/services/device_service.dart';
import 'data/services/model_downloader.dart';
import 'data/services/relay_engine.dart';
import 'data/services/safe_similar_cache.dart';
import 'data/services/telemetry_store.dart';
import 'data/services/topic_wheels_store.dart';
import 'domain/models/chat_message.dart';
import 'ui/core/jarvis_orb.dart';
import 'ui/core/theme.dart';
import 'ui/features/chat/chat_view.dart';
import 'ui/features/chat/chat_view_model.dart';
import 'ui/features/models/models_view.dart';
import 'ui/features/settings/settings_view.dart';
import 'ui/features/telemetry/telemetry_view.dart';
import 'ui/features/wheels/wheels_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: VillageColors.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  final deviceService = DeviceService();
  final downloader = ModelDownloader();
  final router = ComplexityRouter();
  final wheels = TopicWheelsStore();
  final cache = SafeSimilarCache();
  final telemetry = TelemetryStore();
  final relay = RelayEngine(downloader: downloader, deviceService: deviceService);
  final vm = ChatViewModel(
    deviceService: deviceService,
    downloader: downloader,
    router: router,
    wheels: wheels,
    cache: cache,
    relay: relay,
    telemetry: telemetry,
  );
  vm.init();
  runApp(VillageAiApp(vm: vm));
}

class VillageAiApp extends StatelessWidget {
  const VillageAiApp({super.key, required this.vm});
  final ChatViewModel vm;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Village AI',
      debugShowCheckedModeBanner: false,
      theme: buildVillageDarkTheme(),
      home: _AppShell(vm: vm),
    );
  }
}

class _AppShell extends StatefulWidget {
  const _AppShell({required this.vm});
  final ChatViewModel vm;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    widget.vm.addListener(_handleToast);
  }

  void _handleToast() {
    final msg = widget.vm.lastToast;
    if (msg.isNotEmpty && mounted) {
      widget.vm.clearToast();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.vm.removeListener(_handleToast);
    super.dispose();
  }

  Color _orbColor(ChatViewModel vm) {
    if (vm.isSwitching) return VillageColors.wheel;
    return switch (vm.activeLane) {
      LaneKind.tool => VillageColors.tool,
      LaneKind.cache => VillageColors.cache,
      LaneKind.smart => VillageColors.smart,
      LaneKind.fast => VillageColors.fast,
      null => VillageColors.fast,
    };
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['VILLAGE AI', 'MODELS', 'TOPIC WHEELS', 'PULSE HUD', 'SETTINGS'];
    return Scaffold(
      appBar: AppBar(
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: VillageColors.border),
        ),
        title: ListenableBuilder(
          listenable: widget.vm,
          builder: (_, _) => Row(
            children: [
              JarvisOrb(
                size: 20,
                color: _orbColor(widget.vm),
                isActive: widget.vm.isBusy,
                isSwitching: widget.vm.isSwitching,
              ),
              const SizedBox(width: 10),
              Text(
                titles[_index],
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ListenableBuilder(
              listenable: widget.vm,
              builder: (_, _) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: VillageColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: VillageColors.border),
                ),
                child: Text(
                  '${widget.vm.device.totalRamGb.toStringAsFixed(0)} GB',
                  style: VillageType.mono.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: VillageColors.fast,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          ChatView(vm: widget.vm, onOpenModels: () => setState(() => _index = 1)),
          ModelsView(vm: widget.vm),
          WheelsView(vm: widget.vm),
          TelemetryView(vm: widget.vm),
          SettingsView(vm: widget.vm),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: VillageColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            setState(() => _index = i);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.download_for_offline_outlined),
              selectedIcon: Icon(Icons.download_for_offline_rounded),
              label: 'Models',
            ),
            NavigationDestination(
              icon: Icon(Icons.donut_large_outlined),
              selectedIcon: Icon(Icons.donut_large_rounded),
              label: 'Wheels',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart_rounded),
              selectedIcon: Icon(Icons.area_chart_rounded),
              label: 'Pulse',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
