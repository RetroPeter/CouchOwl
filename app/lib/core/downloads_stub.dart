import 'downloads.dart';

/// Im Browser: keine Downloads
Downloads createDownloads() => _None();

class _None extends Downloads {
  @override
  bool get supported => false;
  @override
  List<DownloadItem> get items => const [];
  @override
  Future<int?> freeBytes() async => null;
  @override
  Future<void> start() async {}
  @override
  Future<void> configure({
    required bool wifiOnly,
    required int limitGb,
  }) async {}
  @override
  Future<void> add(DownloadItem item, String url) async {}
  @override
  Future<void> resume(int fileId) async {}
  @override
  Future<void> remove(int fileId) async {}
  @override
  Future<void> removeAll() async {}
  @override
  Future<String?> localPath(int fileId) async => null;
}
