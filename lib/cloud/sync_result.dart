enum SyncDisposition { acknowledged, retryableFailure, permanentFailure }

class SyncResult {
  const SyncResult({
    required this.disposition,
    required this.acknowledged,
    this.message,
  });

  final SyncDisposition disposition;
  final int acknowledged;
  final String? message;
}
