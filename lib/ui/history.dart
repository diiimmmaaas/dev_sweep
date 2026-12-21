import 'package:flutter/material.dart';

import '../storage/storage.dart';
import 'format_size.dart';
import 'palette.dart';

typedef Operation = ({DateTime time, String path, int bytes, Outcome result});

class History extends StatelessWidget {
  final VoidCallback openBackups;
  const History(this.log, this.openBackups, {super.key});
  final List<Operation> log;
  @override
  Widget build(BuildContext context) {
    final moved = log.where((op) => op.result == Outcome.moved);
    final total = moved.fold<int>(0, (sum, op) => sum + op.bytes);
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Журнал операций', style: heading)),
              TextButton.icon(
                onPressed: openBackups,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Открыть копии'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'История хранится в памяти до закрытия приложения.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 24),
          if (log.isEmpty)
            const Expanded(
              child: Center(
                child: Text('В этом сеансе переносов ещё не было.'),
              ),
            )
          else ...[
            Text(
              'Перенесено ${size(total)}   ·   Пропущено объектов — ${log.length - moved.length}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text(
              'Оригиналы можно вернуть через Finder до очистки Корзины. Сохранённые копии доступны в разделе «Копии».',
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: log.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, index) {
                  final op = log[index];
                  final ok = op.result == Outcome.moved;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              ok
                                  ? Icons.check_circle_outline
                                  : Icons.info_outline,
                              size: 18,
                              color: ok
                                  ? const Color(0xff087763)
                                  : const Color(0xff904d10),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                op.result.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(size(op.bytes)),
                            const SizedBox(width: 16),
                            Text(
                              op.time.toLocal().toString().substring(11, 19),
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          op.path,
                          style: const TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
