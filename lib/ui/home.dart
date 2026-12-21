import 'backups.dart';
import 'sidebar.dart';
import 'folder_map.dart';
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
  bool get isMap => page == PageMode.map;
  bool get isLarge => isMap || page == PageMode.large;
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

  bool smartActive = false, remembered = false;
  Future<void> checkAccess() async {
    try {
      final value = await widget.storage.hasAccess();
      if (mounted) setState(() => remembered = value);
    } on PlatformException {
      message('Не удалось проверить сохранённый доступ');
    }
  }

  void clearReports() {
    smartActive = false;
    report = null;
    inventoryData = null;
    largeData = null;
    selected.clear();
    filter = null;
  }

  Future<void> forget() async {
    if (busy) return;
    try {
      await widget.storage.forgetAccess();
      if (!mounted) return;
      setState(() {
        remembered = false;
        if (smartActive) {
          clearReports();
          root = null;
        }
      });
      message(
        'Сохранённое разрешение удалено. Для завершения текущего доступа закройте приложение.',
      );
    } on PlatformException {
      message('Не удалось удалить разрешение');
    }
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
    checkAccess();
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

  Future<void> refresh([bool choose = false, bool analyze = false]) async {
    final smart = analyze || (!choose && smartActive);
    if (busy) return;
    setState(() {
      busy = true;
      status = smart
          ? "Готовим умный анализ…"
          : isMap
          ? 'Строим карту папок…'
          : isLarge
          ? 'Ищем крупные файлы…'
          : isTools
          ? 'Считаем размер каталогов…'
          : 'Проверяем проекты…';
    });
    try {
      final path = smart
          ? await widget.storage.smartHome()
          : choose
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
        clearReports();
      });
      final control = ScanControl((text) {
        if (mounted) setState(() => status = text);
      });
      setState(() => current = control);
      if (smart) {
        checkAccess();
        final result = await widget.storage.smart(path, control);
        if (mounted) {
          setState(() {
            smartActive = true;
            report = result.projects;
            inventoryData = result.tools;
            largeData = result.large;
          });
        }
      } else if (isLarge) {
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
    } on PlatformException catch (e) {
      message(
        e.code == 'wrongHome'
            ? 'Подтвердите домашнюю папку, открытую по умолчанию.'
            : 'Не удалось получить доступ к папке.',
      );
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
    var protect = true;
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
              const Text('Завершите сборки и проверьте пути перед переносом.'),
              StatefulBuilder(
                builder: (_, update) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Создать резервную копию'),
                  subtitle: Text(
                    protect
                        ? 'На этом Mac сохранится ещё ${size(sum(rows))} данных. При ошибке копирования объект останется на месте.'
                        : 'После очистки Корзины восстановить эти данные через DevSweep не получится.',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  value: protect,
                  onChanged: (value) => update(() => protect = value ?? true),
                ),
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
    if (smartActive) {
      try {
        for (final project in rows.map((e) => e.project).toSet()) {
          if (!await widget.storage.allowCleanup(project)) {
            throw StateError('cancelled');
          }
        }
      } catch (_) {
        if (mounted) setState(() => busy = false);
        message('Доступ к проекту не подтверждён. Очистка отменена.');
        return;
      }
    }
    var moved = 0;
    for (final row in rows) {
      if (!mounted) break;
      setState(
        () => status = protect
            ? 'Копирование и проверка · ${row.name}'
            : 'Проверяем и переносим…',
      );
      final result = await cleanEntry(widget.storage, row, protect: protect);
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
                : smartActive && items.isEmpty
                ? 'Кэши проектов не найдены'
                : hasReport
                ? 'Для этого фильтра находок нет'
                : isMap
                ? 'Какую папку разобрать?'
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
              smartActive && items.isEmpty
                  ? 'Если проекты лежат в другом месте, нажмите «Другая папка».'
                  : hasReport
                  ? 'Смените фильтр или повторите проверку.'
                  : isMap
                  ? 'Площадь блока покажет размер папки вместе с вложениями.\nФайлы останутся на месте.'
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
        Sidebar(page, busy ? null : navigate),
        Expanded(
          child: page == PageMode.backups
              ? Backups(widget.storage, () {
                  if (!mounted) return;
                  setState(clearReports);
                  disk();
                })
              : page == PageMode.history
              ? History(history, () => navigate(PageMode.backups))
              : page == PageMode.overview
              ? busy
                    ? empty()
                    : Overview(
                        analyze: () => refresh(false, true),
                        forget: remembered ? forget : null,
                        summary: smartActive
                            ? (
                                eligible: sum(
                                  items.where((e) => e.blocked == null),
                                ),
                                projects: report!.projects,
                                tools: inventoryData!.rows.fold<int>(
                                  0,
                                  (n, e) => n + e.bytes,
                                ),
                                checked: largeData!.checked,
                                skipped:
                                    report!.skipped +
                                    inventoryData!.skipped +
                                    largeData!.skipped,
                              )
                            : null,
                        total: total,
                        free: free,
                        projects: () => navigate(PageMode.projects),
                        tools: () => navigate(PageMode.tools),
                        update: disk,
                        large: () => navigate(PageMode.large),
                        map: () {
                          navigate(PageMode.map);
                          if (largeData == null) {
                            refresh(true);
                          }
                        },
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
                      if (hasReport && !isMap)
                        Tooltip(
                          message: root!,
                          child: Text(
                            smartActive
                                ? (isTools
                                      ? 'Умный анализ · среда разработки'
                                      : 'Умный анализ · рабочие папки')
                                : root!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted),
                          ),
                        ),
                      if (busy || !hasReport)
                        Expanded(child: empty())
                      else if (isMap)
                        Expanded(child: FolderMap(largeData!, root!, reveal))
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
