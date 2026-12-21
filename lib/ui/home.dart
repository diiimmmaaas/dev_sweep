import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../scanner/scan.dart';
import '../storage/storage.dart';
import 'palette.dart';
import 'format_size.dart';

class Home extends StatefulWidget {
  const Home(this.storage, {super.key});
  final Storage storage;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String? root;
  Report? report;
  int total = 0, free = 0;
  bool busy = false;
  Kind? filter;
  final selected = <Entry>{};
  List<Entry> get items => report?.entries ?? [];
  int sum(Iterable<Entry> rows) => rows.fold(0, (a, e) => a + e.bytes);
  @override
  void initState() {
    super.initState();
    disk();
  }

  Future<void> disk() async {
    try {
      final d = await widget.storage.disk();
      if (mounted) {
        setState(() {
          total = d.first;
          free = d.last;
        });
      }
    } on PlatformException {
      message('Не удалось прочитать объём диска');
    }
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> refresh([bool choose = false]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final path = choose ? await widget.storage.choose() : root;
      if (path == null) return;
      setState(() {
        root = path;
        report = null;
        selected.clear();
        filter = null;
      });
      final data = await widget.storage.read(path);
      if (mounted) setState(() => report = data);
      await disk();
    } catch (_) {
      message('Не удалось проверить папку. Проверьте права доступа.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> clean() async {
    final rows = selected.toList();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('В Корзину · ${size(sum(rows))}'),
        content: SizedBox(
          width: 510,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Завершите сборки в этих проектах. Место освободится после очистки Корзины.',
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          e.path,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Переместить в Корзину'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => busy = true);
    var moved = 0;
    for (final row in rows) {
      try {
        if (await widget.storage.trash(row)) moved++;
      } catch (_) {
        continue;
      }
    }
    if (!mounted) return;
    setState(() => busy = false);
    await refresh();
    message(
      'В Корзине — $moved из ${rows.length}.${moved < rows.length ? ' Изменённые или недоступные объекты пропущены.' : ''}',
    );
  }

  Widget nav(Kind? kind, IconData icon) {
    final active = filter == kind;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        dense: true,
        selected: active,
        selectedTileColor: const Color(0xff304468),
        selectedColor: mint,
        textColor: Colors.white,
        iconColor: Colors.white70,
        leading: Icon(icon, size: 19),
        horizontalTitleGap: 8,
        minLeadingWidth: 20,
        title: Text(
          kind?.label ?? 'Все находки',
          style: const TextStyle(fontSize: 14),
        ),
        trailing: Text(
          '${items.where((e) => kind == null || e.kind == kind).length}',
        ),
        onTap: busy ? null : () => setState(() => filter = kind),
      ),
    );
  }

  Widget sidebar() => SizedBox(
    width: 222,
    child: Material(
      color: ink,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 26, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  SizedBox(width: 7),
                  Icon(Icons.layers_rounded, color: mint, size: 33),
                  SizedBox(width: 10),
                  Text(
                    'DevSweep',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -.8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 38),
            nav(null, Icons.dashboard_outlined),
            nav(Kind.flutter, Icons.flutter_dash),
            nav(Kind.apk, Icons.android),
            nav(Kind.web, Icons.javascript),
            const Spacer(),
            if (total > 0) ...[
              const Text(
                'Системный диск',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Text(
                size(free),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'свободно из ${size(total)}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 15),
              Row(
                children: List.generate(
                  32,
                  (i) => Expanded(
                    child: Container(
                      height: 24,
                      margin: const EdgeInsets.only(right: 2),
                      decoration: BoxDecoration(
                        color: i < 32 * (1 - free / total)
                            ? const Color(0xff667a9c)
                            : mint,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  Widget empty() => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy)
            const CircularProgressIndicator()
          else
            Icon(
              report == null
                  ? Icons.folder_copy_rounded
                  : Icons.task_alt_rounded,
              color: blue,
              size: 65,
            ),
          const SizedBox(height: 18),
          Text(
            busy
                ? 'Проверяем проекты…'
                : report == null
                ? 'Где хранятся проекты?'
                : 'Для этого фильтра находок нет',
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 9),
          Text(
            report == null
                ? 'Выберите проект или общую папку. Проверим кэши и debug APK\nна глубине до трёх уровней. Релизы останутся на месте.'
                : 'Можно выбрать другую папку или повторить проверку.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, height: 1.55),
          ),
          if (!busy && report == null)
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: FilledButton.icon(
                onPressed: () => refresh(true),
                icon: const Icon(Icons.folder_open),
                label: const Text('Выбрать папку'),
              ),
            ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final visible = items
        .where((e) => filter == null || e.kind == filter)
        .toList();
    return Scaffold(
      body: Row(
        children: [
          sidebar(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(30, 26, 30, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          filter?.label ?? 'Очистка проектов',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.7,
                          ),
                        ),
                      ),
                      if (root != null) ...[
                        TextButton.icon(
                          onPressed: busy ? null : () => refresh(true),
                          icon: const Icon(Icons.folder_open),
                          label: const Text('Другая папка'),
                        ),
                        IconButton(
                          tooltip: 'Повторить проверку',
                          onPressed: busy ? null : () => refresh(),
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (root != null)
                    Tooltip(
                      message: root!,
                      child: Text(
                        root!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: muted),
                      ),
                    ),
                  if (report != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Найдено ${size(sum(visible))}   ·   Проектов проверено ${report!.projects}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (report!.skipped > 0)
                      Text(
                        'Недоступных путей — ${report!.skipped}',
                        style: const TextStyle(color: Colors.deepOrange),
                      ),
                    const SizedBox(height: 8),
                  ],
                  if (busy) const LinearProgressIndicator(),
                  Expanded(
                    child: visible.isEmpty || busy
                        ? empty()
                        : ListView.separated(
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final e = visible[i];
                              void toggle(bool? value) => setState(() {
                                if (value == true) {
                                  selected.add(e);
                                } else {
                                  selected.remove(e);
                                }
                              });
                              return InkWell(
                                onTap: () => toggle(!selected.contains(e)),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: selected.contains(e),
                                        onChanged: toggle,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              e.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            Tooltip(
                                              message: e.path,
                                              child: Text(
                                                e.key,
                                                style: const TextStyle(
                                                  color: blue,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              e.kind.info,
                                              style: const TextStyle(
                                                color: muted,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        size(e.bytes),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Показать в Finder',
                                        onPressed: () async {
                                          if (!await widget.storage.reveal(e)) {
                                            message('Объект недоступен');
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.folder_open_outlined,
                                          size: 20,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          selected.isEmpty
                              ? 'Ничего не выбрано'
                              : 'Всего выбрано ${selected.length}  ·  ${size(sum(selected))}',
                          style: const TextStyle(color: muted),
                        ),
                      ),
                      if (selected.isNotEmpty)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(selected.clear),
                          child: const Text('Сбросить'),
                        ),
                      FilledButton.icon(
                        onPressed: busy || selected.isEmpty ? null : clean,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('В Корзину'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
