import 'package:flutter/material.dart';
import '../../../domain/models/wheel_note.dart';
import '../../core/theme.dart';
import '../chat/chat_view_model.dart';

class WheelsView extends StatefulWidget {
  const WheelsView({super.key, required this.vm});
  final ChatViewModel vm;

  @override
  State<WheelsView> createState() => _WheelsViewState();
}

class _WheelsViewState extends State<WheelsView> {
  TopicWheel? _filter;
  String _query = '';

  void _openAddNoteSheet(BuildContext context) {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final tagsCtrl = TextEditingController();
    var wheel = _filter ?? TopicWheel.notes;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VillageColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.viewInsetsOf(ctx).bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Add Private Note to Wheel', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TopicWheel>(
                    initialValue: wheel,
                    decoration: const InputDecoration(labelText: 'Topic Wheel'),
                    items: TopicWheel.values
                        .map((w) => DropdownMenuItem(value: w, child: Text(w.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => wheel = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Wifi password or return rule'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bodyCtrl,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Fact / Note'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: tagsCtrl,
                    decoration: const InputDecoration(labelText: 'Keywords (optional)'),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        if (titleCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) return;
                        await widget.vm.addWheelNote(wheel, titleCtrl.text, bodyCtrl.text, tagsCtrl.text);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Save Locally'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final notes = widget.vm.wheels.allNotes.where((n) {
          if (_filter != null && n.wheel != _filter) return false;
          if (_query.isNotEmpty) {
            final q = _query.toLowerCase();
            return n.title.toLowerCase().contains(q) ||
                n.body.toLowerCase().contains(q) ||
                n.tags.toLowerCase().contains(q);
          }
          return true;
        }).toList();

        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openAddNoteSheet(context),
            backgroundColor: VillageColors.wheel,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Add Note'),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v.trim()),
                      decoration: const InputDecoration(
                        hintText: 'Search your 5 local Topic Wheels…',
                        prefixIcon: Icon(Icons.search, size: 20),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: const Text('All'),
                            selected: _filter == null,
                            onSelected: (_) => setState(() => _filter = null),
                          ),
                        ),
                        for (final w in TopicWheel.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(w.label),
                              selected: _filter == w,
                              onSelected: (_) => setState(() => _filter = w),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: notes.isEmpty
                        ? const Center(
                            child: Text('No notes match yet.', style: TextStyle(color: VillageColors.muted)),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 88),
                            itemCount: notes.length,
                            itemBuilder: (context, index) {
                              final n = notes[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(n.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: VillageColors.wheel.withValues(alpha: 0.16),
                                                borderRadius: BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                n.wheel.label,
                                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: VillageColors.wheel),
                                              ),
                                            ),
                                            if (n.isCustom)
                                              IconButton(
                                                onPressed: () => widget.vm.deleteWheelNote(n.id),
                                                icon: const Icon(Icons.delete_outline, size: 18, color: VillageColors.danger),
                                                visualDensity: VisualDensity.compact,
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(n.body, style: const TextStyle(color: VillageColors.muted, fontSize: 13.5)),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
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
