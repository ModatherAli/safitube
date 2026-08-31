import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/download_service.dart';
import '../data/download_store.dart';
import '../data/models/download_item.dart';
import 'downloads_event.dart';
import 'downloads_state.dart';

class DownloadsBloc extends Bloc<DownloadsEvent, DownloadsState> {
  DownloadsBloc({DownloadStore? store, DownloadService? service})
    : _store = store ?? DownloadStore(),
      _service = service ?? DownloadService.instance,
      super(const DownloadsState()) {
    on<DownloadsLoadRequested>(_onLoad);
    on<DownloadsItemRequested>(_onDownload);
    on<DownloadsItemUpdated>(_onUpdate);
    on<DownloadsCancelRequested>(_onCancel);
    on<DownloadsDeleteRequested>(_onDelete);

    _subscription = _service.updates.listen((item) {
      if (!isClosed) add(DownloadsItemUpdated(item));
    });
  }

  final DownloadStore _store;
  final DownloadService _service;
  late final StreamSubscription<DownloadItem> _subscription;

  Future<void> _onLoad(
    DownloadsLoadRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    emit(
      state.copyWith(status: DownloadsStatus.loading, items: const []),
    );
    try {
      final items = _store.loadAll();
      // Reconcile items stuck in "downloading" after an app restart: mark
      // them pending so they don't look stuck forever.
      var changed = false;
      final reconciled = items.map((item) {
        if (item.isActive && !_service.isActive(item.key)) {
          changed = true;
          return item.copyWith(
            receivedBytes: 0,
            status: DownloadStatus.pending,
          );
        }
        return item;
      }).toList();
      if (changed) {
        for (final item in reconciled) {
          if (item.status == DownloadStatus.pending) {
            await _store.save(item);
          }
        }
      }
      emit(
        state.copyWith(status: DownloadsStatus.loaded, items: reconciled),
      );
    } catch (e) {
      debugPrint('[DownloadsBloc] load failed: $e');
      emit(
        state.copyWith(
          status: DownloadsStatus.error,
          errorMessage: e.toString(),
        ),
      );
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
    if (existing != null && (existing.isActive || existing.isCompleted)) {
      // Already queued, downloading or completed.
      return;
    }
    if (_service.isActive(key)) return;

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
      totalBytes: req.format.sizeBytes,
      receivedBytes: 0,
      status: DownloadStatus.pending,
      url: req.format.url,
    );

    await _store.save(item);
    emit(state.copyWith(items: [...state.items, item]));

    await _service.start(item);
  }

  void _onUpdate(DownloadsItemUpdated event, Emitter<DownloadsState> emit) {
    final item = event.item;
    final next = state.items.map((e) => e.key == item.key ? item : e).toList();
    if (!next.any((e) => e.key == item.key)) {
      next.add(item);
    }
    emit(state.copyWith(items: next));
  }

  Future<void> _onCancel(
    DownloadsCancelRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    await _service.cancel(event.key);
    final updated = _store.byKey(event.key);
    if (updated != null) {
      emit(
        state.copyWith(
          items: state.items.map((e) => e.key == event.key ? updated : e).toList(),
        ),
      );
    }
  }

  Future<void> _onDelete(
    DownloadsDeleteRequested event,
    Emitter<DownloadsState> emit,
  ) async {
    final item = state.byKey(event.key);
    if (item != null) {
      await _service.deleteFiles(item);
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
    _subscription.cancel();
    return super.close();
  }
}