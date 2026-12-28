import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/api_client.dart';

const String _kOfflineSyncQueueKey = 'gw_offline_sync_queue_v1';

enum OfflineSyncStatus { pending, syncing, failed }

/// Queued offline write entry with idempotency protection (X12).
class OfflineSyncItem {
  final String id;
  final String idempotencyKey;
  final String module;
  final String method; // POST | PUT | PATCH | DELETE
  final String endpoint;
  final Map<String, dynamic> payload;
  final OfflineSyncStatus status;
  final String? errorMessage;
  final DateTime createdAt;

  const OfflineSyncItem({
    required this.id,
    required this.idempotencyKey,
    required this.module,
    required this.method,
    required this.endpoint,
    required this.payload,
    this.status = OfflineSyncStatus.pending,
    this.errorMessage,
    required this.createdAt,
  });

  OfflineSyncItem copyWith({
    OfflineSyncStatus? status,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OfflineSyncItem(
      id: id,
      idempotencyKey: idempotencyKey,
      module: module,
      method: method,
      endpoint: endpoint,
      payload: payload,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdAt: createdAt,
    );
  }

  factory OfflineSyncItem.fromJson(Map<String, dynamic> json) {
    final statusStr = (json['status'] ?? 'pending').toString();
    final status = OfflineSyncStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => OfflineSyncStatus.pending,
    );
    return OfflineSyncItem(
      id: (json['id'] ?? '').toString(),
      idempotencyKey: (json['idempotency_key'] ?? json['idempotencyKey'] ?? '')
          .toString(),
      module: (json['module'] ?? '').toString(),
      method: (json['method'] ?? 'POST').toString().toUpperCase(),
      endpoint: (json['endpoint'] ?? '').toString(),
      payload:
          json['payload'] is Map<String, dynamic>
              ? Map<String, dynamic>.from(json['payload'] as Map<String, dynamic>)
              : const {},
      status: status,
      errorMessage: json['error_message']?.toString(),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'idempotency_key': idempotencyKey,
    'module': module,
    'method': method,
    'endpoint': endpoint,
    'payload': payload,
    'status': status.name,
    if (errorMessage != null) 'error_message': errorMessage,
    'created_at': createdAt.toIso8601String(),
  };
}

class OfflineSyncState {
  final List<OfflineSyncItem> items;
  final bool isSyncing;

  const OfflineSyncState({this.items = const [], this.isSyncing = false});

  int get pendingCount =>
      items.where((e) => e.status == OfflineSyncStatus.pending).length;
  int get failedCount =>
      items.where((e) => e.status == OfflineSyncStatus.failed).length;
}

class OfflineSyncNotifier extends Notifier<OfflineSyncState> {
  static Future<void> clearPersistedQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kOfflineSyncQueueKey);
    } catch (_) {}
  }

  Future<void> clearQueue() async {
    await clearPersistedQueue();
    state = const OfflineSyncState();
  }

  @override
  OfflineSyncState build() {
    Future.microtask(_loadQueue);
    return const OfflineSyncState();
  }

  Future<void> _loadQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kOfflineSyncQueueKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is List) {
        final items =
            list
                .whereType<Map<String, dynamic>>()
                .map(OfflineSyncItem.fromJson)
                .toList();
        state = OfflineSyncState(items: items);
      }
    } catch (_) {}
  }

  Future<void> _persist(List<OfflineSyncItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kOfflineSyncQueueKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Adds an entry while deduplicating on [idempotencyKey].
  Future<void> enqueue({
    required String idempotencyKey,
    required String module,
    required String method,
    required String endpoint,
    required Map<String, dynamic> payload,
  }) async {
    final existing =
        state.items.where((e) => e.idempotencyKey == idempotencyKey).toList();
    if (existing.isNotEmpty) return;

    final item = OfflineSyncItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      idempotencyKey: idempotencyKey,
      module: module,
      method: method.toUpperCase(),
      endpoint: endpoint,
      payload: payload,
      createdAt: DateTime.now(),
    );
    final updated = [...state.items, item];
    state = OfflineSyncState(items: updated, isSyncing: state.isSyncing);
    await _persist(updated);
  }

  Future<void> removeItem(String id) async {
    final updated = state.items.where((e) => e.id != id).toList();
    state = OfflineSyncState(items: updated, isSyncing: state.isSyncing);
    await _persist(updated);
  }

  /// Replays queued mutations sequentially with idempotency header.
  Future<void> syncAll(ApiClient client) async {
    if (state.isSyncing || state.items.isEmpty) return;
    state = OfflineSyncState(items: state.items, isSyncing: true);

    final remaining = <OfflineSyncItem>[];
    for (final item in state.items) {
      final headers = {'X-Idempotency-Key': item.idempotencyKey};
      try {
        switch (item.method) {
          case 'PUT':
            await client.put(
              item.endpoint,
              body: item.payload.isEmpty ? null : item.payload,
              headers: headers,
            );
            break;
          case 'PATCH':
            await client.patch(
              item.endpoint,
              body: item.payload.isEmpty ? null : item.payload,
              headers: headers,
            );
            break;
          case 'DELETE':
            await client.delete(item.endpoint, headers: headers);
            break;
          case 'POST':
          default:
            await client.post(
              item.endpoint,
              body: item.payload.isEmpty ? null : item.payload,
              headers: headers,
            );
            break;
        }
      } catch (e) {
        remaining.add(
          item.copyWith(
            status: OfflineSyncStatus.failed,
            errorMessage: e.toString(),
          ),
        );
      }
    }

    state = OfflineSyncState(items: remaining, isSyncing: false);
    await _persist(remaining);
  }
}

final offlineSyncProvider =
    NotifierProvider<OfflineSyncNotifier, OfflineSyncState>(
      OfflineSyncNotifier.new,
    );
