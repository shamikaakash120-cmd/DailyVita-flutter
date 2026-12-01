/// Synchronization state for every offline-first local record.
enum SyncStatus {
  pending,
  synced,
  failed,
}

/// Common metadata shared across all domain entities to support
/// offline-first Drift storage, soft deletes, and last-write-wins sync.
class SyncMetadata {
  const SyncMetadata({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.pending,
  });

  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;
}
