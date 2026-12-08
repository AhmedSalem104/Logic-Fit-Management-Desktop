import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class OwnerPortalAuth {
  bool get isAuthenticated;
  Stream<void> get signedOut;
  Future<void> signIn({required String email, required String password});
  Future<void> signOut();
}

abstract interface class OwnerPortalReadRepository {
  Future<List<Map<String, dynamic>>> organizations();
  Future<List<Map<String, dynamic>>> entities({
    required String organizationId,
    String? entityType,
    int limit,
  });
  Future<DateTime?> lastSuccessfulSync(String organizationId);
}

/// Auth surface for the read-only owner client. User provisioning stays closed
/// and is performed outside the client by an authorized project administrator.
class SupabaseOwnerAuth implements OwnerPortalAuth {
  SupabaseOwnerAuth(this._client);

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;
  @override
  bool get isAuthenticated => currentUser != null;
  @override
  Stream<void> get signedOut =>
      authChanges.where((_) => currentUser == null).map((_) {});

  @override
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) =>
      _client.auth.signInWithPassword(email: email.trim(), password: password);

  @override
  Future<void> signOut() => _client.auth.signOut();
}

/// Intentionally read-only. RLS remains the authoritative organization scope.
class SupabaseOwnerReadRepository implements OwnerPortalReadRepository {
  SupabaseOwnerReadRepository(this._client);

  final SupabaseClient _client;

  /// Organizations visible to the authenticated owner. The organization RLS
  /// policy is the source of truth; the client never supplies user identity.
  @override
  Future<List<Map<String, dynamic>>> organizations() async {
    final rows = await _client
        .from('gym_organizations')
        .select('id,name,created_at')
        .order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Future<List<Map<String, dynamic>>> entities({
    required String organizationId,
    String? entityType,
    int limit = 100,
  }) async {
    if (limit < 1 || limit > 500) {
      throw ArgumentError.value(limit, 'limit', 'Must be between 1 and 500.');
    }
    var query = _client
        .from('owner_read_model')
        .select('entity_type,entity_id,state,row_version,updated_at')
        .eq('organization_id', organizationId);
    if (entityType != null) query = query.eq('entity_type', entityType);
    final rows = await query.order('updated_at', ascending: false).limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Future<DateTime?> lastSuccessfulSync(String organizationId) async {
    final rows = await _client
        .from('sync_operations')
        .select('applied_at')
        .eq('organization_id', organizationId)
        .order('applied_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return DateTime.tryParse(rows.first['applied_at'] as String);
  }
}
