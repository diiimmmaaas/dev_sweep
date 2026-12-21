import 'package:flutter/material.dart';

import '../scanner/large.dart';
import 'palette.dart';
import 'format_size.dart';

class LargeView extends StatefulWidget {
  const LargeView(this.data, this.reveal, {super.key});
  final LargeReport data;
  final ValueChanged<String> reveal;
  @override
  State<LargeView> createState() => _LargeViewState();
}

class _LargeViewState extends State<LargeView> {
  bool disk = false;
  String query = '';
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final list = data.rows
        .where((row) => row.path.toLowerCase().contains(query))
        .toList();
    if (disk) {
      list.sort(
        (a, b) => (data.allocated[b.path] ?? -1).compareTo(
          data.allocated[a.path] ?? -1,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text(
          'Проверено файлов — ${data.checked}   ·   Пропущено при чтении — ${data.skipped}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        const Text(
          'До 100 крупнейших файлов по длине. Блоки APFS могут быть общими. Только просмотр.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (value) =>
                    setState(() => query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  isDense: true,
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Поиск по пути',
                ),
              ),
            ),
            const SizedBox(width: 12),
            ChoiceChip(
              label: const Text('Размер'),
              showCheckmark: false,
              selected: !disk,
              onSelected: (_) => setState(() => disk = false),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('На диске'),
              showCheckmark: false,
              selected: disk,
              onSelected: data.allocated.isEmpty
                  ? null
                  : (_) => setState(() => disk = true),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('Подходящих файлов нет'))
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final row = list[i];
                    final allocated = data.allocated[row.path];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row.path.split('/').last,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Tooltip(
                                  message: row.path,
                                  child: Text(
                                    row.path,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                size(row.bytes),
                                style: TextStyle(
                                  fontWeight: disk
                                      ? FontWeight.normal
                                      : FontWeight.bold,
                                ),
                              ),
                              Text(
                                'На диске ${allocated == null ? '—' : size(allocated)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: disk ? blue : muted,
                                  fontWeight: disk
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Показать в Finder',
                            onPressed: () => widget.reveal(row.path),
                            icon: const Icon(
                              Icons.folder_open_outlined,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
