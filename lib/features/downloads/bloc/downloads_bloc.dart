import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;

import '../../../core/errors/app_failure.dart';
import '../../../data/downloads/download_background.dart';
import '../../../data/downloads/download_paths.dart';
import '../../../data/downloads/download_service.dart';
import '../../../data/downloads/download_store.dart';
import '../../../domain/entities/download.dart';
import 'downloads_event.dart';
import 'downloads_state.dart';

class DownloadsBloc extends Bloc<DownloadsEvent, DownloadsState> {
  DownloadsBloc({DownloadStore? store, required this.service})
    : _store = store ?? DownloadStore(),
      super(const DownloadsState()) {
    on<DownloadsLoadRequested>(_onLoad);
    on<DownloadsItemRequested>(_onDownload);
    on<DownloadsItemUpdated>(_onUpdate);
    on<DownloadsPauseRequested>(_onPause);
    on<DownloadsResumeRequested>(_onResume);
    on<DownloadsDeleteRequested>(_onDelete);

    _subscription = service.updates.listen((item) {
      if (!isClosed) add(DownloadsItemUpdated(item));
    });
  }

  final DownloadStore _store;
  final DownloadService service;
  late final StreamSubscription<DownloadItem> _subscription;

  /// Previous status per key, used to detect completion/failure transitions
  /// for background notifications.
  final Map<String, DownloadStatus> _lastStatus = {};

  @override
  void onChange(Change<DownloadsState> change) {
    super.onChange(change);
    unawaited(DownloadBackground.sync(change.nextState.items));
  }

  bool get _appInBackground =>
      WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;

  Future<void> _onLoad(
    DownloadsLoadRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    emit(state.copyWith(status: DownloadsStatus.loading, items: const []));
    try {
      final items = await _store.loadAll();

      // Items stuck mid-transfer after an app restart become pending again
      // and are auto-resumed; queued items resume too.
      final reconciled = <DownloadItem>[];
      final toStart = <DownloadItem>[];
      for (final item in items) {
        if (item.status == DownloadStatus.downloading ||
            item.status == DownloadStatus.merging) {
          final reset = item.copyWith(
            status: DownloadStatus.pending,
            receivedBytes: 0,
            speedBytesPerSec: 0,
            etaSeconds: null,
            clearError: true,
          );
          await _store.save(reset);
          reconciled.add(reset);
          toStart.add(reset);
        } else if (item.status == DownloadStatus.pending &&
            !service.isActive(item.key)) {
          toStart.add(item);
          reconciled.add(item);
        } else {
          reconciled.add(item);
        }
      }

      // Sweep .part files that belong to no item (or to a finished item);
      // paused items keep theirs so transfers can resume.
      await _sweepOrphanParts(reconciled);

      emit(
        state.copyWith(status: DownloadsStatus.loaded, items: reconciled),
      );

      if (toStart.isNotEmpty) {
        debugPrint('[DownloadsBloc] auto-resuming ${toStart.length} item(s)');
        for (final item in toStart) {
          unawaited(service.start(item));
        }
      }
    } catch (e) {
      debugPrint('[DownloadsBloc] load failed: $e');
      emit(
        state.copyWith(
          status: DownloadsStatus.error,
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }

  Future<void> _sweepOrphanParts(List<DownloadItem> items) async {
    try {
      final dir = await DownloadsPaths.directory();
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.endsWith('.part')) continue;
        var keep = false;
        for (final item in items) {
          final isPartOfItem = name == '${item.filePath}.part' ||
              name == '${item.filePath}.v.part' ||
              name == '${item.filePath}.a.part';
          if (!isPartOfItem) continue;
          // Paused and queued items resume into these files.
          keep =
              item.status == DownloadStatus.paused ||
              item.status == DownloadStatus.pending;
          break;
        }
        if (!keep) await entity.delete();
      }
    } catch (e) {
      debugPrint('[DownloadsBloc] part sweep failed: $e');
    }
  }

  Future<void> _onDownload(
    DownloadsItemRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    final req = event.request;
    final key = downloadKey(
      videoId: req.videoId,
      type: req.type,
      formatLabel: req.format.qualityLabel,
    );

    final existing = state.byKey(key) ?? _store.byKey(key);
    if (existing != null) {
      if (existing.isActive || existing.isCompleted) {
        // Already queued, downloading, merging or completed.
        return;
      }
      // Paused/failed: restart the existing entry in place instead of
      // appending a duplicate row.
      final restarted = existing.copyWith(
        status: DownloadStatus.pending,
        clearError: true,
        speedBytesPerSec: 0,
        etaSeconds: null,
      );
      emit(
        state.copyWith(
          items: state.items
              .map((e) => e.key == key ? restarted : e)
              .toList(),
        ),
      );
      unawaited(service.start(restarted));
      return;
    }
    if (service.isActive(key)) return;

    final item = DownloadItem(
      key: key,
      videoId: req.videoId,
      title: req.title,
      author: req.author,
      thumbnailUrl: req.thumbnailUrl,
      type: req.type,
      formatLabel: req.format.qualityLabel,
      fileExtension: req.format.fileExtension,
      filePath: downloadFileName(
        title: req.title,
        videoId: req.videoId,
        type: req.type,
        formatLabel: req.format.qualityLabel,
        fileExtension: req.format.fileExtension,
      ),
      totalBytes: req.format.sizeBytes + (req.audioFormat?.sizeBytes ?? 0),
      receivedBytes: 0,
      status: DownloadStatus.pending,
      url: req.format.url,
      audioUrl: req.audioFormat?.url ?? '',
      videoItag: req.format.itag,
      audioItag: req.audioFormat?.itag ?? 0,
    );

    emit(state.copyWith(items: [...state.items, item]));
    unawaited(service.start(item));
  }

  void _onUpdate(DownloadsItemUpdated event, Emitter<DownloadsState> emit) {
    final item = event.item;
    final previous = _lastStatus[item.key];
    _lastStatus[item.key] = item.status;

    final next = state.items.map((e) => e.key == item.key ? item : e).toList();
    if (!next.any((e) => e.key == item.key)) {
      next.add(item);
    }
    emit(state.copyWith(items: next));

    // Quiet completion/failure toasts when the app is in the background;
    // while foregrounded the list itself provides the feedback.
    if (_appInBackground &&
        previous != null &&
        previous != item.status &&
        (item.isCompleted || item.status == DownloadStatus.failed)) {
      unawaited(
        DownloadBackground.notifyResult(
          title: item.isCompleted ? 'Download complete' : 'Download failed',
          body: item.isCompleted
              ? item.title
              : '${item.title}\n${item.error ?? ''}'.trim(),
          success: item.isCompleted,
        ),
      );
    }
  }

  Future<void> _onPause(
    DownloadsPauseRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    await service.pause(event.key);
    final updated = _store.byKey(event.key);
    if (updated != null) {
      emit(
        state.copyWith(
          items: state.items
              .map((e) => e.key == event.key ? updated : e)
              .toList(),
        ),
      );
    }
  }

  Future<void> _onResume(
    DownloadsResumeRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    final item = state.byKey(event.key) ?? _store.byKey(event.key);
    if (item == null || item.isCompleted || item.isActive) return;
    final restarted = item.copyWith(
      status: DownloadStatus.pending,
      clearError: true,
      speedBytesPerSec: 0,
      etaSeconds: null,
    );
    emit(
      state.copyWith(
        items: state.items
            .map((e) => e.key == event.key ? restarted : e)
            .toList(),
      ),
    );
    unawaited(service.start(restarted));
  }

  Future<void> _onDelete(
    DownloadsDeleteRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    final item = state.byKey(event.key) ?? _store.byKey(event.key);
    if (item != null) {
      await service.deleteFiles(item);
    }
    await _store.remove(event.key);
    emit(
      state.copyWith(
        items: state.items
            .where((e) => e.key != event.key)
            .toList(),
      ),
    );
  }

  @override
  Future<void> close() {
    return _subscription.cancel().then((_) => super.close());
  }
}
