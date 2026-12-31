import 'image_store.dart';

/// Ohne Datei- und Browserspeicher gibt es keine Ablage
Future<ImageBackend?> createBackend() async => null;
