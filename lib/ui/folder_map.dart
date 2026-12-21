import 'package:flutter/material.dart';

import '../scanner/folder.dart';
import '../scanner/large.dart';
import 'format_size.dart';
import 'palette.dart';

const _hues = [
  Color(0xff5240c5),
  Color(0xff117970),
  Color(0xff315fbb),
  Color(0xffa14565),
  Color(0xff865026),
  Color(0xff4c587b),
  Color(0xff8438a7),
  Color(0xff186b91),
  Color(0xff476724),
  Color(0xff6a7081),
];

List<Rect> partition(List<int> weights, Rect bounds) {
  if (weights.isEmpty) return [];
  if (weights.length == 1) return [bounds];
  final total = weights.reduce((a, b) => a + b);
  var split = 1, part = weights.first;
  while (split < weights.length - 1 &&
      (total - 2 * (part + weights[split])).abs() < (total - 2 * part).abs()) {
    part += weights[split++];
  }
  final ratio = part / total;
  final x = bounds.width >= bounds.height
      ? bounds.left + bounds.width * ratio
      : bounds.right;
  final y = bounds.width >= bounds.height
      ? bounds.bottom
      : bounds.top + bounds.height * ratio;
  final second = bounds.width >= bounds.height
      ? Offset(x, bounds.top)
      : Offset(bounds.left, y);
  return [
    ...partition(
      weights.sublist(0, split),
      Rect.fromPoints(bounds.topLeft, Offset(x, y)),
    ),
    ...partition(
      weights.sublist(split),
      Rect.fromPoints(second, bounds.bottomRight),
    ),
  ];
}

typedef _Item = ({String label, int bytes, int count, Folder? child});

class FolderMap extends StatefulWidget {
  const FolderMap(this.data, this.root, this.reveal, {super.key});
  final LargeReport data;
  final String root;
  final ValueChanged<String> reveal;
  @override
  State<FolderMap> createState() => _FolderMapState();
}

class _FolderMapState extends State<FolderMap> {
  late final trail = [widget.data.tree];
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void change(VoidCallback action) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(action);
  }

  @override
  Widget build(BuildContext context) {
    final current = trail.last;
    final path = [widget.root, ...trail.skip(1).map((e) => e.name)].join('/');
    final items = <_Item>[
      for (final dir in current.children)
        (label: dir.name, bytes: dir.bytes, count: dir.files, child: dir),
      if (current.directFiles > 0)
        (
          label: 'Файлы в этой папке',
          bytes: current.directBytes,
          count: current.directFiles,
          child: null,
        ),
    ]..sort((a, b) => b.bytes.compareTo(a.bytes));
    final blocks = items.where((e) => e.bytes > 0).take(10).toList();
    final other =
        current.bytes - blocks.take(9).fold<int>(0, (sum, e) => sum + e.bytes);
    if (items.length > 10 && blocks.length == 10) {
      blocks[9] = (label: 'Остальные', bytes: other, count: 0, child: null);
    }
    String full(_Item e) => e.child == null ? path : '$path/${e.label}';
    void open(_Item e) {
      if (e.count == 0) {
        if (scroll.hasClients) {
          scroll.animateTo(
            (9 * 56.0).clamp(0, scroll.position.maxScrollExtent),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      } else if (e.child != null) {
        change(() => trail.add(e.child!));
      } else {
        widget.reveal(path);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Row(
          children: [
            IconButton(
              tooltip: 'На уровень выше',
              onPressed: trail.length == 1
                  ? null
                  : () => change(trail.removeLast),
              icon: const Icon(Icons.arrow_upward_rounded, size: 19),
            ),
            Expanded(
              child: Tooltip(
                message: path,
                child: Text(
                  path,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  textAlign: TextAlign.left,
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Показать папку в Finder',
              onPressed: () => widget.reveal(path),
              icon: const Icon(Icons.folder_open_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              size(current.bytes),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Файлов — ${current.files}   ·   Суммарный размер',
                style: const TextStyle(color: muted, fontSize: 13),
              ),
            ),
          ],
        ),
        if (widget.data.skipped > 0)
          Text(
            'Пропущено при сканировании — ${widget.data.skipped}',
            style: const TextStyle(color: Color(0xff994117)),
          ),
        const SizedBox(height: 12),
        if (blocks.isNotEmpty)
          Expanded(
            flex: 5,
            child: LayoutBuilder(
              builder: (_, c) {
                final areas = partition(
                  blocks.map((e) => e.bytes).toList(),
                  Offset.zero & c.biggest,
                );
                return Stack(
                  children: [
                    for (var i = 0; i < areas.length; i++)
                      if (areas[i].shortestSide > 4)
                        Positioned.fromRect(
                          rect: areas[i].deflate(2),
                          child: Tooltip(
                            message:
                                '${blocks[i].label} · ${size(blocks[i].bytes)}',
                            child: Material(
                              color: _hues[i],
                              borderRadius: BorderRadius.circular(10),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => open(blocks[i]),
                                child: _TileLabel(blocks[i], current.bytes),
                              ),
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
        const SizedBox(height: 10),
        Expanded(
          flex: 6,
          child: items.isEmpty
              ? const Center(child: Text('Нет доступных файлов'))
              : ListView.builder(
                  controller: scroll,
                  itemExtent: 56,
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final item = items[i];
                    return InkWell(
                      onTap: () => open(item),
                      child: Row(
                        children: [
                          Icon(
                            item.child == null
                                ? Icons.description_outlined
                                : Icons.folder_rounded,
                            size: 21,
                            color: _hues[i.clamp(0, 9)],
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            'Файлов — ${item.count}',
                            style: const TextStyle(color: muted, fontSize: 12),
                          ),
                          SizedBox(
                            width: 94,
                            child: Text(
                              size(item.bytes),
                              textAlign: TextAlign.end,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Показать в Finder',
                            icon: const Icon(Icons.open_in_new, size: 17),
                            onPressed: () => widget.reveal(full(item)),
                          ),
                          Icon(
                            item.child != null
                                ? Icons.chevron_right
                                : Icons.remove,
                            size: 16,
                            color: muted,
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

class _TileLabel extends StatelessWidget {
  const _TileLabel(this.item, this.total);
  final _Item item;
  final int total;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      if (box.maxWidth < 42 || box.maxHeight < 24) {
        return const SizedBox.shrink();
      }
      final roomy = box.maxWidth >= 142 && box.maxHeight >= 105;
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: roomy ? 16 : 6,
          vertical: roomy ? 12 : 0,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (roomy) ...[
              Row(
                children: [
                  Icon(
                    item.child != null
                        ? Icons.folder_rounded
                        : Icons.description_outlined,
                    color: Colors.white70,
                    size: 19,
                  ),
                  const Spacer(),
                  Text(
                    '${(item.bytes * 100 / total).toStringAsFixed(1).replaceAll(".", ",")}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const Spacer(),
            ],
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: roomy ? 18 : 13,
              ),
            ),
            if (box.maxHeight >= 46)
              Text(
                size(item.bytes),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: roomy ? 14 : 12,
                ),
              ),
          ],
        ),
      );
    },
  );
}
