import 'package:flutter/material.dart';

import '../scanner/tools.dart';
import 'format_size.dart';
import 'palette.dart';

const colors = {
  Tool.gradle: Color(0xff226eb6),
  Tool.android: Color(0xff128679),
  Tool.xcode: Color(0xff7455c8),
  Tool.packages: Color(0xffb2541b),
  Tool.editors: Color(0xffb23a72),
};

class ToolsView extends StatefulWidget {
  const ToolsView(this.data, this.reveal, {super.key});
  final Inventory data;
  final ValueChanged<String> reveal;
  @override
  State<ToolsView> createState() => _ToolsViewState();
}

class _ToolsViewState extends State<ToolsView> {
  Tool? active;
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final totals = <Tool, int>{};
    for (final row in data.rows) {
      totals.update(
        row.location.tool,
        (v) => v + row.bytes,
        ifAbsent: () => row.bytes,
      );
    }
    final total = totals.values.fold(0, (a, b) => a + b);
    final visible = data.rows.where(
      (row) => active == null || row.location.tool == active,
    );
    void select(Tool? tool) =>
        setState(() => active = tool == active ? null : tool);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 18),
      children: [
        Text(
          'В найденных папках · ${size(total)}',
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Только просмотр. Показана сумма размеров файлов. На диске они могут занимать меньше места.',
          style: TextStyle(color: muted),
        ),
        if (data.skipped > 0)
          Text(
            'Пропущено при чтении — ${data.skipped}',
            style: const TextStyle(color: Color(0xff944209)),
          ),
        if (data.rows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: Text(
              'Знакомые каталоги не найдены. Проверьте домашнюю папку, Library или .gradle.',
            ),
          ),
        if (total > 0) ...[
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                for (final pair in totals.entries)
                  Expanded(
                    flex: (pair.value / total * 10000).round().clamp(1, 10000),
                    child: Tooltip(
                      message: '${pair.key.label} · ${size(pair.value)}',
                      child: InkWell(
                        onTap: () => select(pair.key),
                        child: Ink(
                          height: 23,
                          color: active == null || active == pair.key
                              ? colors[pair.key]
                              : const Color(0xffdce3ed),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final pair in totals.entries)
                FilterChip(
                  showCheckmark: false,
                  avatar: Icon(Icons.circle, size: 12, color: colors[pair.key]),
                  selected: active == pair.key,
                  onSelected: (_) => select(pair.key),
                  label: Text('${pair.key.label}  ${size(pair.value)}'),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        for (final row in visible) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 10,
                      color: colors[row.location.tool],
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        row.location.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      size(row.bytes),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    IconButton(
                      tooltip: 'Показать в Finder',
                      onPressed: () => widget.reveal(row.path),
                      icon: const Icon(Icons.folder_open, size: 20),
                    ),
                  ],
                ),
                SelectableText(
                  row.path,
                  style: const TextStyle(color: blue, fontSize: 13),
                ),
                const SizedBox(height: 5),
                Text(row.location.effect, style: const TextStyle(color: muted)),
                const SizedBox(height: 6),
                Text(
                  'Файлов — ${row.files}   ·   Последнее изменение ${row.latest.toLocal().toString().split(" ").first}',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
