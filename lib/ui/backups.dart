import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../storage/backup.dart';
import '../storage/storage.dart';
import 'palette.dart';
import 'format_size.dart';

class Backups extends StatefulWidget {
  const Backups(this.storage, this.onChange, {super.key});
  final Storage storage;
  final VoidCallback onChange;
  @override
  State<Backups> createState() => _BackupsState();
}

class _BackupsState extends State<Backups> {
  late Future<List<Backup>> items = widget.storage.backups();
  bool busy = false;
  void reload() => setState(() {
    items = widget.storage.backups();
  });

  Future<void> perform(Backup item, BackupAction action) async {
    final discard = action == BackupAction.discard;
    final other = action == BackupAction.restoreElsewhere;
    final title = discard
        ? 'Переместить копию в Корзину?'
        : other
        ? 'Сохранить в другую папку?'
        : 'Восстановить на прежнее место?';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 470,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(item.path),
                const SizedBox(height: 16),
                Text(
                  discard
                      ? 'Восстановление через DevSweep станет недоступно. Файлы проекта останутся на месте.'
                      : 'Существующие файлы останутся на месте. Резервная копия сохранится. macOS может попросить выбрать папку.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              discard
                  ? 'В Корзину'
                  : other
                  ? 'Выбрать папку'
                  : 'Восстановить',
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => busy = true);
    String? text;
    try {
      final done = await widget.storage.manage(item, action);
      if (done) {
        text = discard
            ? 'Копия перемещена в Корзину'
            : other
            ? 'Копия сохранена в выбранной папке'
            : 'Восстановлено на прежнее место';
        widget.onChange();
        if (mounted) reload();
      }
    } on PlatformException catch (e) {
      text = switch (e.code) {
        'conflict' => 'Путь уже занят. Выберите «В другую папку» для сохранения без замены.',
        'damaged' => 'Копия повреждена. Восстановление остановлено.',
        'wrongFolder' =>
          'Выберите папку исходного проекта или сохраните в другую папку.',
        'unsafe' =>
          'Путь недоступен или содержит ссылку. Выберите другую папку.',
        _ =>
          'Операция не выполнена. Проверьте права доступа и свободное место.',
      };
    } catch (_) {
      text = 'Не удалось выполнить операцию.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (text != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(26, 22, 26, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Резервные копии', style: heading)),
            IconButton(
              onPressed: busy ? null : reload,
              tooltip: 'Обновить',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Копии хранятся на этом Mac независимо от Корзины. Они сохраняются после восстановления.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 12),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: FutureBuilder<List<Backup>>(
            future: items,
            builder: (_, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text('Не удалось прочитать список копий.'),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = snapshot.data!;
              if (data.isEmpty) {
                return const Center(
                  child: Text(
                    'Копии появятся здесь после очистки с резервированием.',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              final total = data.fold<int>(0, (sum, item) => sum + item.bytes);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Копий — ${data.length}   ·   Суммарный размер ${size(total)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      itemCount: data.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final item = data[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.restore_rounded,
                                    color: blue,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.path.split('/').last,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(size(item.bytes)),
                                  const SizedBox(width: 16),
                                  Text(
                                    item.created.toString().substring(0, 19),
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              SelectableText(
                                item.path,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  FilledButton.tonal(
                                    onPressed: busy
                                        ? null
                                        : () => perform(
                                            item,
                                            BackupAction.restore,
                                          ),
                                    child: const Text('Восстановить'),
                                  ),
                                  TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => perform(
                                            item,
                                            BackupAction.restoreElsewhere,
                                          ),
                                    child: const Text('В другую папку'),
                                  ),
                                  IconButton(
                                    onPressed: busy
                                        ? null
                                        : () => perform(
                                            item,
                                            BackupAction.discard,
                                          ),
                                    tooltip: 'Переместить копию в Корзину',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
