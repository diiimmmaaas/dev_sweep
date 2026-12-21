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
    required this.map,
    required this.analyze,
    this.forget,
    this.summary,
  });
  final VoidCallback analyze;
  final VoidCallback? forget;
  final ({int eligible, int projects, int tools, int checked, int skipped})?
  summary;
  final int total, free;
  final VoidCallback projects, tools, update, large, map;
  @override
  Widget build(BuildContext context) {
    final used = (total - free).clamp(0, total);
    final ratio = total > 0 ? used / total : 0.0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 22, 30, 22),
      children: [
        Row(
          children: [
            const Expanded(child: Text('Обзор диска', style: heading)),
            TextButton.icon(
              onPressed: map,
              icon: const Icon(Icons.grid_view_rounded, size: 17),
              label: const Text('Построить карту'),
            ),
            if (forget != null)
              IconButton(
                tooltip: 'Забыть доступ к домашней папке',
                onPressed: forget,
                icon: const Icon(Icons.lock_open_rounded, size: 19),
              ),
            IconButton.filledTonal(
              style: IconButton.styleFrom(
                backgroundColor: cloud,
                foregroundColor: ink,
              ),
              tooltip: 'Обновить данные диска',
              onPressed: update,
              icon: const Icon(Icons.refresh_rounded, size: 19),
            ),
          ],
        ),
        const SizedBox(height: 18),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xff212342), Color(0xff302964), Color(0xff3f3794)],
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(26, 20, 20, 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.storage_rounded,
                            size: 18,
                            color: Color(0xffccc9fa),
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Системный диск',
                              style: TextStyle(
                                color: Color(0xffe1e2ff),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FittedBox(
                        child: Text(
                          total > 0 ? '${size(free)} свободно' : 'Нет данных',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Занято ${size(used)} из ${size(total)}',
                        style: const TextStyle(color: Color(0xffdadcf3)),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: mint,
                          foregroundColor: const Color(0xff112f37),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        onPressed: analyze,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: const Text(
                          'Умный анализ',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 196,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 182,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: ratio, begin: 0),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 620),
                        curve: Curves.easeOutCubic,
                        builder: (_, value, child) =>
                            CustomPaint(painter: _Dial(value), child: child),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                total > 0 ? '${(ratio * 100).round()}%' : '—',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 32,
                                  letterSpacing: -1,
                                ),
                              ),
                              const Text(
                                'занято',
                                style: TextStyle(
                                  color: Color(0xffd0d1ef),
                                  fontSize: 13,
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
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          summary == null
              ? (forget == null
                    ? 'При первом запуске подтвердите домашнюю папку. Анализ ничего не удаляет.'
                    : 'Проверим рабочие папки и среду разработки. Анализ ничего не удаляет.')
              : 'Проверено файлов в рабочих папках — ${summary!.checked}  ·  Пропущено при чтении — ${summary!.skipped}',
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        const SizedBox(height: 18),
        Text(
          summary == null ? 'Быстрый доступ' : 'Результаты анализа',
          style: const TextStyle(
            fontSize: 18,
            letterSpacing: -.3,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        _Action(
          Icons.folder_open_rounded,
          'Кэши проектов',
          summary == null
              ? 'Flutter, Node.js и отладочные APK'
              : summary!.projects == 0
              ? 'Проекты не найдены · Указать папку вручную'
              : 'Доступно для выбора — ${size(summary!.eligible)} · Проектов — ${summary!.projects}',
          blue,
          projects,
        ),
        const Divider(height: 1, indent: 62),
        _Action(
          Icons.tune_rounded,
          'Среда разработки',
          summary == null
              ? 'Gradle, Xcode, Android SDK и редакторы'
              : '${size(summary!.tools)} · Только просмотр',
          const Color(0xff087c77),
          tools,
        ),
        const Divider(height: 1, indent: 62),
        _Action(
          Icons.file_copy_outlined,
          'Самые большие файлы',
          summary == null
              ? 'Размер файлов и занятое место на диске'
              : 'В рабочих папках · Только просмотр',
          const Color(0xffb0542e),
          large,
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.title, this.subtitle, this.color, this.tap);
  final IconData icon;
  final String title, subtitle;
  final Color color;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: muted, size: 20),
        ],
      ),
    ),
  );
}

class _Dial extends CustomPainter {
  const _Dial(this.ratio);
  final double ratio;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), r = size.shortestSide / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 80; i++) {
      final a = i * math.pi / 40;
      final vec = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        center + vec * (r - (i % 10 == 0 ? 8 : 4)),
        center + vec * (r - 1),
        paint
          ..color = Colors.white38
          ..strokeWidth = 1.2,
      );
    }
    final rect = Rect.fromCircle(center: center, radius: r - 23);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      paint
        ..strokeWidth = 16
        ..color = Colors.white12,
    );
    if (ratio <= 0) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-math.pi / 2);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi * ratio,
      false,
      paint
        ..color = Colors.white
        ..shader = const SweepGradient(
          colors: [
            Color(0xffa493ff),
            Color(0xff71bcff),
            mint,
            Color(0xffa493ff),
          ],
          stops: [0, .38, .72, 1],
        ).createShader(rect),
    );
    final end = Offset(
      math.cos(ratio * math.pi * 2),
      math.sin(ratio * math.pi * 2),
    );
    canvas.drawCircle(
      center + end * (r - 23),
      4,
      Paint()..color = Colors.white,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dial old) => old.ratio != ratio;
}
