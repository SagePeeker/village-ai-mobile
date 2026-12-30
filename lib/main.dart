import 'package:flutter/material.dart';
import 'data/services/complexity_router.dart';
import 'data/services/device_service.dart';
import 'data/services/model_downloader.dart';
import 'data/services/relay_engine.dart';
import 'data/services/safe_similar_cache.dart';
import 'data/services/topic_wheels_store.dart';
import 'ui/core/theme.dart';
import 'ui/features/chat/chat_view.dart';
import 'ui/features/chat/chat_view_model.dart';
import 'ui/features/models/models_view.dart';
import 'ui/features/settings/settings_view.dart';
import 'ui/features/wheels/wheels_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final deviceService = DeviceService();
  final downloader = ModelDownloader();
  final router = ComplexityRouter();
  final wheels = TopicWheelsStore();
  final cache = SafeSimilarCache();
  final relay = RelayEngine(downloader: downloader, deviceService: deviceService);
  final vm = ChatViewModel(
    deviceService: deviceService,
    downloader: downloader,
    router: router,
    wheels: wheels,
    cache: cache,
    relay: relay,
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

  @override
  Widget build(BuildContext context) {
    const titles = ['Village AI', 'Models', 'Topic Wheels', 'Eco Settings'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index], style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ListenableBuilder(
              listenable: widget.vm,
              builder: (_, _) => Chip(
                visualDensity: VisualDensity.compact,
                side: const BorderSide(color: VillageColors.border),
                backgroundColor: VillageColors.surfaceAlt,
                label: Text(
                  '${widget.vm.device.totalRamGb.toStringAsFixed(0)} GB',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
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
          SettingsView(vm: widget.vm),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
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
            icon: Icon(Icons.tune_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
