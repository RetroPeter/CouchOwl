import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'downloads.dart';

/// In den Apps: Downloads über die Dienste des Systems (iOS: Hintergrund-URLSession,
/// Android: WorkManager). Sie laufen weiter, wenn die App im Hintergrund oder beendet ist.
Downloads createDownloads() => _SystemDownloads();

const _group = 'couchowl';
const _folder = 'downloads';

/// Downloads, die wegen der Speichergrenze warten: noch nicht beim System angemeldet
const _waitingKey = 'downloads_waiting';
const _storage = MethodChannel('couchowl/storage');

class _SystemDownloads extends Downloads {
  final _items = <int, DownloadItem>{};

  /// Wartende Downloads mit ihrem Link, in der Reihenfolge des Hinzufügens
  final _waiting = <({DownloadItem item, String url})>[];
  int _limitGb = 0;
  bool _started = false;
  StreamSubscription<TaskUpdate>? _updates;
  AppLifecycleListener? _lifecycle;
  Timer? _watchdog;
  bool _kicking = false;

  /// Wann ein laufender Download zuletzt vorankam
  final _lastProgress = <int, DateTime>{};

  /// Wartet der Wächter auf die Bestätigung einer Pause
  final _paused = <int, Completer<void>>{};

  /// So lange ohne Fortschritt gilt ein Download als hängend
  static const _stallAfter = Duration(seconds: 30);

  FileDownloader get _system => FileDownloader();

  @override
  bool get supported => true;

  @override
  List<DownloadItem> get items => [
    for (final w in _waiting.reversed) w.item,
    ..._items.values.toList().reversed,
  ];

  static String _taskId(int fileId) => 'file-$fileId';
  static int? _fileOf(Task task) => switch (task.taskId.split('-')) {
    ['file', final n] => int.tryParse(n),
    _ => null,
  };

  @override
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _updates = _system.updates.listen(_onUpdate);
    await _system.start();
    for (final record in await _system.database.allRecords(group: _group)) {
      final item = _itemOf(record.task);
      if (item == null) continue;
      _items[item.fileId] = item.copyWith(
        state: _stateOf(record.status),
        progress: record.progress.clamp(0, 1).toDouble(),
      );
    }
    final prefs = await SharedPreferences.getInstance();
    for (final raw in prefs.getStringList(_waitingKey) ?? const <String>[]) {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _waiting.add((
        item: DownloadItem.fromJson(j['item'] as Map<String, dynamic>),
        url: j['url'] as String,
      ));
    }
    notifyListeners();
    // iOS hält Downloads an, etwa wenn das Gerät lange gesperrt ist: beim Start und
    // bei jeder Rückkehr in die App geht es weiter. Der Wächter läuft nur, solange die
    // App offen ist (im Hintergrund schläft Dart).
    await _resumePaused();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        // Im Hintergrund kamen keine Meldungen an: die Wartezeit des Wächters neu beginnen
        _lastProgress.clear();
        unawaited(_resumePaused());
      },
    );
    _watchdog = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(_kickStalled()),
    );
  }

  Future<void> _resumePaused() async {
    for (final item in _items.values.toList()) {
      if (item.state == DownloadState.paused) await resume(item.fileId);
    }
  }

  @override
  Future<void> resume(int fileId) async {
    final item = _items[fileId];
    if (item == null) return;
    final task = await _system.taskForId(_taskId(fileId));
    _lastProgress[fileId] = DateTime.now();
    // Ohne gemerkten Stand lässt sich nichts fortsetzen; der Eintrag zeigt dann
    // „Fehlgeschlagen“, und ein Tipp darauf lädt neu
    if (task == null || !await _system.resume(task)) {
      _items[fileId] = item.copyWith(state: DownloadState.failed, speed: 0);
      notifyListeners();
    }
  }

  /// Hängt ein laufender Download ohne Fortschritt, wird er angehalten und fortgesetzt
  Future<void> _kickStalled() async {
    // Eine Runde kann bis zu 10 Sekunden auf eine Pause warten: nicht doppelt laufen
    if (_kicking) return;
    _kicking = true;
    try {
      await _kickStalledNow();
    } finally {
      _kicking = false;
    }
  }

  Future<void> _kickStalledNow() async {
    final now = DateTime.now();
    for (final item in _items.values.toList()) {
      if (item.state != DownloadState.running) continue;
      final last = _lastProgress[item.fileId] ??= now;
      if (now.difference(last) < _stallAfter) continue;
      _lastProgress[item.fileId] = now;
      final task = await _system.taskForId(_taskId(item.fileId));
      if (task is! DownloadTask) continue;
      // Erst wenn das System die Pause bestätigt hat, liegt der Stand zum Fortsetzen vor
      final paused = _paused[item.fileId] = Completer<void>();
      if (await _system.pause(task)) {
        await paused.future.timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            _paused.remove(item.fileId);
          },
        );
        await resume(item.fileId);
      } else {
        _paused.remove(item.fileId);
      }
    }
  }

  DownloadItem? _itemOf(Task task) {
    try {
      return DownloadItem.fromJson(
        jsonDecode(task.metaData) as Map<String, dynamic>,
      );
    } on Object {
      return null;
    }
  }

  static DownloadState _stateOf(TaskStatus status) => switch (status) {
    TaskStatus.complete => DownloadState.done,
    TaskStatus.running => DownloadState.running,
    TaskStatus.paused => DownloadState.paused,
    TaskStatus.enqueued || TaskStatus.waitingToRetry => DownloadState.waiting,
    TaskStatus.failed ||
    TaskStatus.notFound ||
    TaskStatus.canceled => DownloadState.failed,
  };

  void _onUpdate(TaskUpdate update) {
    final id = _fileOf(update.task);
    final item = id == null ? null : _items[id];
    if (item == null) return;
    _items[id!] = switch (update) {
      TaskStatusUpdate(:final status) => item.copyWith(
        state: _stateOf(status),
        progress: status == TaskStatus.complete ? 1 : null,
        speed: 0,
      ),
      TaskProgressUpdate(:final progress, :final networkSpeed) =>
        // Negative Werte meldet das System für „unbekannt“ oder „abgebrochen“
        progress < 0
            ? item
            : item.copyWith(
                state: DownloadState.running,
                progress: progress.clamp(0, 1).toDouble(),
                speed: networkSpeed > 0 ? networkSpeed * 1024 * 1024 : 0,
              ),
    };
    if (update is TaskProgressUpdate && update.progress >= 0) {
      _lastProgress[id] = DateTime.now();
    }
    if (update case TaskStatusUpdate(status: TaskStatus.paused)) {
      _paused.remove(id)?.complete();
    }
    notifyListeners();
  }

  @override
  Future<int?> freeBytes() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return await _storage.invokeMethod<int>('freeBytes', dir.path);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> configure({required bool wifiOnly, required int limitGb}) async {
    _limitGb = limitGb;
    await _system.requireWiFi(
      wifiOnly ? RequireWiFi.forAllTasks : RequireWiFi.forNoTasks,
    );
    await _startWaiting();
  }

  /// Passt der Download noch unter die Grenze?
  bool _fits(DownloadItem item) {
    if (_limitGb == 0) return true;
    final planned = _items.values
        .where((i) => i.state != DownloadState.failed)
        .fold<int>(0, (sum, i) => sum + i.size);
    return planned + item.size <= _limitGb * 1024 * 1024 * 1024;
  }

  @override
  Future<void> add(DownloadItem item, String url) async {
    if (_items.containsKey(item.fileId) ||
        _waiting.any((w) => w.item.fileId == item.fileId)) {
      return;
    }
    if (_fits(item)) {
      await _enqueue(item, url);
    } else {
      _waiting.add((item: item, url: url));
      await _saveWaiting();
    }
    notifyListeners();
  }

  Future<void> _enqueue(DownloadItem item, String url) async {
    final dot = item.name.lastIndexOf('.');
    final ext = dot < 0 ? '' : item.name.substring(dot);
    final task = DownloadTask(
      taskId: _taskId(item.fileId),
      url: url,
      filename: 'file-${item.fileId}$ext',
      directory: _folder,
      baseDirectory: BaseDirectory.applicationSupport,
      group: _group,
      updates: Updates.statusAndProgress,
      allowPause: true,
      retries: 5,
      metaData: jsonEncode(item.toJson()),
    );
    _items[item.fileId] = item;
    await _system.enqueue(task);
  }

  Future<void> _saveWaiting() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_waitingKey, [
      for (final w in _waiting)
        jsonEncode({'item': w.item.toJson(), 'url': w.url}),
    ]);
  }

  /// Wartende anmelden, solange sie unter die Grenze passen
  Future<void> _startWaiting() async {
    var changed = false;
    while (_waiting.isNotEmpty && _fits(_waiting.first.item)) {
      final next = _waiting.removeAt(0);
      await _enqueue(next.item, next.url);
      changed = true;
    }
    if (changed) {
      await _saveWaiting();
      notifyListeners();
    }
  }

  @override
  Future<void> remove(int fileId) async {
    final waiting = _waiting.indexWhere((w) => w.item.fileId == fileId);
    if (waiting >= 0) {
      _waiting.removeAt(waiting);
      await _saveWaiting();
    } else {
      await _system.cancelTaskWithId(_taskId(fileId));
      await _system.database.deleteRecordWithId(_taskId(fileId));
      if (await localPath(fileId, any: true) case final path?) {
        await File(path).delete().catchError((Object _) => File(path));
      }
      _items.remove(fileId);
      await _startWaiting();
    }
    notifyListeners();
  }

  @override
  Future<void> removeAll() async {
    for (final id in [..._items.keys, ..._waiting.map((w) => w.item.fileId)]) {
      await remove(id);
    }
  }

  @override
  Future<String?> localPath(int fileId, {bool any = false}) async {
    final item = _items[fileId];
    if (item == null || (!any && item.state != DownloadState.done)) return null;
    final dir = await getApplicationSupportDirectory();
    final folder = Directory('${dir.path}/$_folder');
    if (!await folder.exists()) return null;
    await for (final entry in folder.list()) {
      final name = entry.uri.pathSegments.last;
      if (name == 'file-$fileId' || name.startsWith('file-$fileId.')) {
        return entry.path;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _updates?.cancel();
    _lifecycle?.dispose();
    _watchdog?.cancel();
    super.dispose();
  }
}
