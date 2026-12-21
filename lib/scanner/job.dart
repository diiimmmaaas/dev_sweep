import 'dart:async';
import 'dart:isolate';

class ScanCancelled implements Exception {}

class ScanControl {
  ScanControl(this.progress);
  final void Function(String) progress;
  bool _stopped = false;
  Isolate? _worker;
  void cancel() {
    _stopped = true;
    _worker?.kill(priority: Isolate.immediate);
  }
}

typedef _Request<T> = ({SendPort port, FutureOr<T> Function(SendPort) work});

Future<void> _execute<T>(_Request<T> request) async {
  final value = await request.work(request.port);
  Isolate.exit(request.port, (result: value));
}

Future<T> runScan<T>(
  FutureOr<T> Function(SendPort) work,
  ScanControl? control,
) async {
  if (control?._stopped == true) throw ScanCancelled();
  final inbox = ReceivePort();
  try {
    final worker = await Isolate.spawn<_Request<T>>(
      _execute<T>,
      (port: inbox.sendPort, work: work),
      onExit: inbox.sendPort,
      onError: inbox.sendPort,
    );
    control?._worker = worker;
    if (control?._stopped == true) control!.cancel();
    await for (final message in inbox) {
      if (control?._stopped == true) throw ScanCancelled();
      if (message is String) {
        control?.progress(message);
        continue;
      }
      if (message is ({T result})) return message.result;
      throw StateError('Ошибка проверки: $message');
    }
    throw ScanCancelled();
  } finally {
    control?._worker = null;
    inbox.close();
  }
}
