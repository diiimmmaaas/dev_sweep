import 'package:flutter/material.dart';

import 'palette.dart';

enum PageMode {
  overview('Обзор', Icons.space_dashboard_outlined),
  map('Карта папок', Icons.grid_view_rounded),
  large('Крупные файлы', Icons.file_copy_outlined),
  projects('Очистка проектов', Icons.folder_open_rounded),
  tools('Инструменты', Icons.tune_rounded),
  backups('Копии', Icons.restore_rounded),
  history('Журнал', Icons.history_rounded);

  const PageMode(this.label, this.icon);
  final String label;
  final IconData icon;
}

class Sidebar extends StatelessWidget {
  const Sidebar(this.active, this.navigate, {super.key});
  final PageMode active;
  final ValueChanged<PageMode>? navigate;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 210,
    child: Material(
      color: cloud,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 25, 13, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 7),
              child: FittedBox(
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        gradient: const LinearGradient(
                          colors: [Color(0xff8277fc), blue],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: const Icon(
                        Icons.layers_rounded,
                        size: 24,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'DevSweep',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.8,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (final mode in PageMode.values) ...[
                    if (mode == PageMode.map || mode == PageMode.projects)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(11, 13, 0, 6),
                        child: Text(
                          mode == PageMode.map ? 'Анализ' : 'Управление',
                          style: const TextStyle(
                            color: muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Material(
                        color: active == mode
                            ? const Color(0xffe1e0fc)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        child: Semantics(
                          selected: active == mode,
                          button: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: navigate == null
                                ? null
                                : () => navigate!(mode),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    mode.icon,
                                    size: 19,
                                    color: active == mode ? blue : muted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      mode.label,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: active == mode
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: active == mode ? blue : ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 24),
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, color: muted, size: 16),
                  SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Проверка на Mac',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
