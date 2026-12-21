import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'format_size.dart';
import 'palette.dart';

class Overview extends StatelessWidget {
  const Overview({
    super.key,
    required this.total,
    required this.free,
    required this.projects,
    required this.tools,
    required this.update,
    required this.large,
  });
  final int total, free;
  final VoidCallback projects, tools, update, large;
  @override
  Widget build(BuildContext context) {
    final used = (total - free).clamp(0, total);
    final ratio = total > 0 ? used / total : 0.0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 26, 32, 28),
      children: [
        Row(
          children: [
            const Expanded(child: Text('Обзор диска', style: heading)),
            IconButton(
              onPressed: update,
              tooltip: 'Обновить данные диска',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 18),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xffeff4ff),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 160,
                  child: CustomPaint(
                    painter: _Meter(ratio),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            total > 0 ? '${(ratio * 100).round()}%' : '—',
                            style: const TextStyle(
                              fontSize: 32,
                              letterSpacing: -1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Text('занято', style: TextStyle(color: muted)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 26),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Системный диск',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (total > 0) ...[
                        FittedBox(
                          child: Text(
                            '${size(free)} свободно',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Занято ${size(used)} из ${size(total)}',
                          style: const TextStyle(color: muted),
                        ),
                      ] else
                        const Text('Нет данных. Попробуйте обновить.'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'Что проверить?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
        const SizedBox(height: 8),
        _Action(
          Icons.folder_open_rounded,
          'Проекты',
          'Кэши Flutter, Node.js и отладочные APK. Можно выбрать файлы для переноса в Корзину.',
          projects,
        ),
        const Divider(height: 1),
        _Action(
          Icons.construction_rounded,
          'Инструменты разработки',
          'Узнайте, сколько места занимают Xcode, Gradle, эмуляторы и редакторы. Только просмотр.',
          tools,
        ),
        const Divider(height: 1),
        _Action(
          Icons.insert_drive_file_outlined,
          'Самые большие файлы',
          'Сравните размер файлов с местом на диске и откройте нужную папку в Finder.',
          large,
        ),
        const SizedBox(height: 18),
        const Row(
          children: [
            Icon(Icons.shield_outlined, size: 16, color: muted),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'Проверка проходит локально в выбранной папке.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.title, this.subtitle, this.tap);
  final IconData icon;
  final String title, subtitle;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 6),
      child: Row(
        children: [
          Icon(icon, color: blue, size: 30),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(height: 1.4, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, color: muted),
        ],
      ),
    ),
  );
}

class _Meter extends CustomPainter {
  const _Meter(this.fraction);
  final double fraction;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final paint = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 64; i++) {
      final a = i * math.pi / 32 - math.pi / 2;
      final vector = Offset(math.cos(a), math.sin(a));
      paint.color = i < (fraction * 64).round()
          ? blue
          : const Color(0xff26b59e);
      canvas.drawLine(
        center + vector * (radius - 16),
        center + vector * (radius - 3),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Meter old) => fraction != old.fraction;
}
