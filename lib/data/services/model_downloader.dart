import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../../domain/models/model_spec.dart';

class DownloadProgress {
  const DownloadProgress({
    required this.downloadedBytes,
    required this.totalBytes,
    required this.bytesPerSecond,
    required this.isDownloading,
    this.error,
  });

  final int downloadedBytes;
  final int totalBytes;
  final double bytesPerSecond;
  final bool isDownloading;
  final String? error;

  double get fraction =>
      totalBytes > 0 ? (downloadedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;

  String get etaLabel {
    if (!isDownloading || bytesPerSecond <= 1024 || totalBytes <= downloadedBytes) {
      return '';
    }
    final secs = ((totalBytes - downloadedBytes) / bytesPerSecond).round();
    if (secs >= 60) return '${secs ~/ 60}m ${secs % 60}s left';
    return '${secs}s left';
  }

  String get speedLabel {
    if (!isDownloading || bytesPerSecond <= 0) return '';
    return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  }
}

/// Resumable HTTP Range downloader + custom imported `.gguf` tracker.
class ModelDownloader extends ChangeNotifier {
  final Map<String, DownloadProgress> _progress = {};
  final Map<String, bool> _cancelFlags = {};
  final Set<String> _installedIds = {};
  final List<ModelSpec> _importedModels = [];
  int _totalModelsBytes = 0;
  Directory? _modelsDir;

  Set<String> get installedIds => Set.unmodifiable(_installedIds);
  List<ModelSpec> get importedModels => List.unmodifiable(_importedModels);
  List<ModelSpec> get allModels => [...ModelSpec.catalog, ..._importedModels];
  int get totalModelsBytes => _totalModelsBytes;

  DownloadProgress? progressFor(String modelId) => _progress[modelId];
  bool isInstalled(String modelId) => _installedIds.contains(modelId);

  List<ModelSpec> get installedSpecs =>
      allModels.where((m) => _installedIds.contains(m.id)).toList();

  Future<Directory> _ensureDir() async {
    if (_modelsDir != null) return _modelsDir!;
    final root = await getApplicationSupportDirectory();
    final dir = Directory('${root.path}/models');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _modelsDir = dir;
    return dir;
  }

  Future<String> pathFor(ModelSpec spec) async {
    if (spec.isImported && spec.customPath != null) return spec.customPath!;
    final dir = await _ensureDir();
    return '${dir.path}/${spec.fileName}';
  }

  Future<void> refreshInstalled() async {
    final dir = await _ensureDir();
    _installedIds.clear();
    _importedModels.clear();
    var bytesSum = 0;

    for (final spec in ModelSpec.catalog) {
      final f = File('${dir.path}/${spec.fileName}');
      if (await f.exists()) {
        final len = await f.length();
        if (len >= (spec.sizeBytes * 0.90).round()) {
          _installedIds.add(spec.id);
          bytesSum += len;
        }
      }
    }

    final importDir = Directory('${dir.path}/imported');
    if (await importDir.exists()) {
      await for (final ent in importDir.list()) {
        if (ent is File && ent.path.toLowerCase().endsWith('.gguf')) {
          final len = await ent.length();
          if (len > 1024 * 1024) {
            final name = ent.uri.pathSegments.last;
            final spec = ModelSpec.imported(
              fileName: name,
              path: ent.path,
              sizeBytes: len,
            );
            _importedModels.add(spec);
            _installedIds.add(spec.id);
            bytesSum += len;
          }
        }
      }
    }

    _totalModelsBytes = bytesSum;
    notifyListeners();
  }

  void cancel(String modelId) {
    _cancelFlags[modelId] = true;
  }

  Future<bool> download(ModelSpec spec) async {
    if (spec.isImported || spec.url.isEmpty) return false;
    if (_progress[spec.id]?.isDownloading == true) return false;
    final dir = await _ensureDir();
    final finalFile = File('${dir.path}/${spec.fileName}');
    final partFile = File('${dir.path}/${spec.fileName}.part');

    _cancelFlags[spec.id] = false;
    var existing = await partFile.exists() ? await partFile.length() : 0;
    if (existing >= spec.sizeBytes) {
      await partFile.rename(finalFile.path);
      await refreshInstalled();
      _progress.remove(spec.id);
      notifyListeners();
      return true;
    }

    _progress[spec.id] = DownloadProgress(
      downloadedBytes: existing,
      totalBytes: spec.sizeBytes,
      bytesPerSecond: 0,
      isDownloading: true,
    );
    notifyListeners();

    final client = http.Client();
    IOSink? sink;
    try {
      final req = http.Request('GET', Uri.parse(spec.url));
      if (existing > 0) {
        req.headers['Range'] = 'bytes=$existing-';
      }
      final resp = await client.send(req);
      if (resp.statusCode == 416) {
        if (await partFile.exists()) {
          await partFile.rename(finalFile.path);
        }
        await refreshInstalled();
        _progress.remove(spec.id);
        notifyListeners();
        return true;
      }
      if (resp.statusCode != 200 && resp.statusCode != 206) {
        throw HttpException('Download failed (HTTP ${resp.statusCode})');
      }
      if (resp.statusCode == 200 && existing > 0) {
        existing = 0;
      }

      final total = resp.statusCode == 206
          ? existing + (resp.contentLength ?? (spec.sizeBytes - existing))
          : (resp.contentLength ?? spec.sizeBytes);

      final fileSink = partFile.openWrite(
        mode: resp.statusCode == 206 ? FileMode.append : FileMode.write,
      );
      sink = fileSink;

      var received = existing;
      var windowBytes = 0;
      var lastTick = DateTime.now();
      var speed = 0.0;

      await for (final chunk in resp.stream) {
        if (_cancelFlags[spec.id] == true) {
          await fileSink.flush();
          await fileSink.close();
          sink = null;
          _progress[spec.id] = DownloadProgress(
            downloadedBytes: received,
            totalBytes: total,
            bytesPerSecond: 0,
            isDownloading: false,
            error: 'Paused — tap Resume to continue',
          );
          notifyListeners();
          return false;
        }
        fileSink.add(chunk);
        received += chunk.length;
        windowBytes += chunk.length;

        final now = DateTime.now();
        final elapsedMs = now.difference(lastTick).inMilliseconds;
        if (elapsedMs >= 250) {
          speed = windowBytes / (elapsedMs / 1000.0);
          windowBytes = 0;
          lastTick = now;
          _progress[spec.id] = DownloadProgress(
            downloadedBytes: received,
            totalBytes: total,
            bytesPerSecond: speed,
            isDownloading: true,
          );
          notifyListeners();
        }
      }

      await fileSink.flush();
      await fileSink.close();
      sink = null;

      await partFile.rename(finalFile.path);
      _progress.remove(spec.id);
      await refreshInstalled();
      return true;
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      _progress[spec.id] = DownloadProgress(
        downloadedBytes: await partFile.exists() ? await partFile.length() : 0,
        totalBytes: spec.sizeBytes,
        bytesPerSecond: 0,
        isDownloading: false,
        error: 'Interrupted ($e). Tap Resume to continue.',
      );
      notifyListeners();
      return false;
    } finally {
      client.close();
    }
  }

  Future<void> delete(ModelSpec spec) async {
    cancel(spec.id);
    if (spec.isImported && spec.customPath != null) {
      final f = File(spec.customPath!);
      if (await f.exists()) await f.delete();
    } else {
      final dir = await _ensureDir();
      final f = File('${dir.path}/${spec.fileName}');
      final p = File('${dir.path}/${spec.fileName}.part');
      if (await f.exists()) await f.delete();
      if (await p.exists()) await p.delete();
    }
    _progress.remove(spec.id);
    await refreshInstalled();
  }
}
