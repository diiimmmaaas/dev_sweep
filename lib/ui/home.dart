import '../scanner/large.dart';
import 'large_view.dart';
import 'history.dart';
import '../scanner/job.dart';
import '../scanner/tools.dart';
import 'overview.dart';
import 'tools_view.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../scanner/scan.dart';
import '../storage/storage.dart';
import 'palette.dart';
import 'format_size.dart';

enum PageMode {
  overview('Обзор', Icons.dashboard_outlined),
  projects('Очистка проектов', Icons.folder_open_rounded),
  tools('Инструменты', Icons.construction_rounded),
  large('Крупные файлы', Icons.insert_drive_file_outlined),
  history('Журнал', Icons.history_rounded);

  const PageMode(this.label, this.icon);
  final String label;
  final IconData icon;
}

class Home extends StatefulWidget {
  const Home(this.storage, {super.key});
  final Storage storage;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  PageMode page = PageMode.overview;
  final history = <Operation>[];
  Inventory? inventoryData;
  bool get isTools => page == PageMode.tools;
  LargeReport? largeData;
  bool get isLarge => page == PageMode.large;
  bool get hasReport => isLarge
      ? largeData != null
      : isTools
      ? inventoryData != null
      : report != null;
  String status = '';
  ScanControl? current;
  @override
  void dispose() {
    current?.cancel();
    super.dispose();
  }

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
    setState(() {
      busy = true;
      status = isLarge
          ? 'Ищем крупные файлы…'
          : isTools
          ? 'Считаем размер каталогов…'
          : 'Проверяем проекты…';
    });
    try {
      final path = choose
          ? await widget.storage.choose(
              isLarge
                  ? Scope.large
                  : isTools
                  ? Scope.tools
                  : Scope.projects,
            )
          : root;
      if (!mounted || path == null) return;
      setState(() {
        root = path;
        report = null;
        inventoryData = null;
        largeData = null;
        selected.clear();
        filter = null;
      });
      final control = ScanControl((text) {
        if (mounted) setState(() => status = text);
      });
      setState(() => current = control);
      if (isLarge) {
        if (path == '/') {
          message('Выберите отдельную папку, например домашнюю.');
          return;
        }
        final data = await widget.storage.large(path, control);
        if (mounted) setState(() => largeData = data);
      } else if (isTools) {
        final data = await widget.storage.tools(path, control);
        if (mounted) setState(() => inventoryData = data);
      } else {
        final data = await widget.storage.read(path, control);
        if (mounted) setState(() => report = data);
      }
      await disk();
    } on ScanCancelled {
      message('Проверка остановлена');
    } catch (_) {
      message('Не удалось проверить папку. Проверьте права доступа.');
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          current = null;
        });
      }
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
    setState(() {
      busy = true;
      status = 'Проверяем и переносим…';
    });
    var moved = 0;
    for (final row in rows) {
      if (!mounted) break;
      Outcome result;
      try {
        result = await widget.storage.trash(row);
      } catch (_) {
        result = Outcome.denied;
      }
      if (result == Outcome.moved) moved++;
      history.insert(0, (
        path: row.path,
        time: DateTime.now(),
        bytes: row.bytes,
        result: result,
      ));
    }
    if (!mounted) return;
    setState(() => busy = false);
    await refresh();
    message(
      'В Корзине — $moved из ${rows.length}.${moved < rows.length ? ' Подробности в журнале.' : ''}',
    );
  }

  void navigate(PageMode target) {
    if (busy) return;
    setState(() {
      page = target;
      filter = null;
    });
  }

  Widget sidebar() => SizedBox(
    width: 208,
    child: Material(
      color: ink,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 25, 13, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FittedBox(
              child: Row(
                children: [
                  SizedBox(width: 6),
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
            const SizedBox(height: 32),
            for (final mode in PageMode.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  dense: true,
                  selected: page == mode,
                  selectedTileColor: const Color(0xff304468),
                  selectedColor: mint,
                  textColor: Colors.white,
                  iconColor: Colors.white70,
                  leading: Icon(mode.icon, size: 19),
                  horizontalTitleGap: 9,
                  minLeadingWidth: 20,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  title: Text(mode.label, style: const TextStyle(fontSize: 14)),
                  onTap: busy ? null : () => navigate(mode),
                ),
              ),
            const Spacer(),
            if (total > 0) ...[
              Text(
                '${size(free)} свободно',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: free / total,
                color: mint,
                backgroundColor: const Color(0xff495979),
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                'Всего ${size(total)}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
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
            Icon(page.icon, color: blue, size: 55),
          const SizedBox(height: 18),
          Text(
            busy
                ? status
                : hasReport
                ? 'Для этого фильтра находок нет'
                : isLarge
                ? 'Где искать крупные файлы?'
                : isTools
                ? 'Где искать кэши?'
                : 'Где хранятся проекты?',
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 9),
          if (busy && current != null)
            OutlinedButton(
              onPressed: current!.cancel,
              child: const Text('Остановить проверку'),
            ),
          if (!busy)
            Text(
              hasReport
                  ? 'Смените фильтр или повторите проверку.'
                  : isLarge
                  ? 'Проверим все вложенные папки, включая скрытые.\nСсылки пропускаются. Только просмотр.'
                  : isTools
                  ? 'Выберите домашнюю папку (⌘⇧H) или Library.\nДля отдельной проверки можно выбрать .gradle или .android.\nЗдесь доступен только просмотр.'
                  : 'Выберите проект или общую папку. Проверим кэши и debug APK\nна глубине до трёх уровней. Релизы останутся на месте.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, height: 1.55),
            ),
          if (!busy && !hasReport)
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
  Future<void> reveal(String path) async {
    try {
      if (await widget.storage.reveal(path)) return;
    } on PlatformException {
      message('Finder не смог открыть папку');
      return;
    }
    message('Объект недоступен');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Row(
      children: [
        sidebar(),
        Expanded(
          child: page == PageMode.history
              ? History(history)
              : page == PageMode.overview
              ? Overview(
                  total: total,
                  free: free,
                  projects: () => navigate(PageMode.projects),
                  tools: () => navigate(PageMode.tools),
                  update: disk,
                  large: () => navigate(PageMode.large),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(26, 20, 26, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(page.label, style: heading)),
                          if (hasReport) ...[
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
                      if (hasReport)
                        Tooltip(
                          message: root!,
                          child: Text(
                            root!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted),
                          ),
                        ),
                      if (busy || !hasReport)
                        Expanded(child: empty())
                      else if (isLarge)
                        Expanded(child: LargeView(largeData!, reveal))
                      else if (isTools)
                        Expanded(child: ToolsView(inventoryData!, reveal))
                      else
                        ...projects(),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
  List<Widget> projects() {
    final visible = items
        .where((e) => filter == null || e.kind == filter)
        .toList();
    final eligible = visible.where((e) => e.blocked == null);
    return [
      const SizedBox(height: 14),
      Text(
        'Доступно для выбора ${size(sum(eligible))}   ·   Проверено проектов — ${report!.projects}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      if (report!.skipped > 0)
        Text(
          'Пропущено при чтении — ${report!.skipped}',
          style: const TextStyle(color: Color(0xff944209)),
        ),
      Wrap(
        spacing: 6,
        children: [
          for (final k in <Kind?>[null, ...Kind.values])
            ChoiceChip(
              showCheckmark: false,
              selected: filter == k,
              onSelected: (_) => setState(() => filter = k),
              label: Text(k?.label ?? 'Все'),
            ),
        ],
      ),
      Expanded(
        child: visible.isEmpty
            ? empty()
            : ListView.separated(
                itemCount: visible.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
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
                    onTap: e.blocked == null
                        ? () => toggle(!selected.contains(e))
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        children: [
                          Checkbox(
                            value: selected.contains(e),
                            onChanged: e.blocked == null ? toggle : null,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                  e.blocked ?? e.kind.info,
                                  style: TextStyle(
                                    color: e.blocked == null
                                        ? muted
                                        : const Color(0xff944209),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            size(e.bytes),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          IconButton(
                            tooltip: 'Показать в Finder',
                            onPressed: () => reveal(e.path),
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
                  : 'Во всех фильтрах ${selected.length}  ·  ${size(sum(selected))}',
              style: const TextStyle(color: muted),
            ),
          ),
          if (selected.isNotEmpty)
            TextButton(
              onPressed: () => setState(selected.clear),
              child: const Text('Сбросить'),
            ),
          FilledButton.icon(
            onPressed: selected.isEmpty ? null : clean,
            icon: const Icon(Icons.delete_outline),
            label: const Text('В Корзину'),
          ),
        ],
      ),
    ];
  }
}
