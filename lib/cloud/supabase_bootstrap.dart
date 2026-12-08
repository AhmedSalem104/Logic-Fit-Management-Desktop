import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Initializes Supabase only when explicit build-time configuration is present.
/// The app remains fully usable offline when it is absent.
class SupabaseBootstrap {
  SupabaseBootstrap._();

  static const environment = String.fromEnvironment('SUPABASE_ENVIRONMENT');
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Cloud access is deliberately enabled only for a separately configured
  /// Development project. Production remains unreachable from this build
  /// path until an explicit production release process is approved.
  static bool get isConfigured => acceptsConfiguration(
    environment: environment,
    url: url,
    publishableKey: publishableKey,
  );

  @visibleForTesting
  static bool acceptsConfiguration({
    required String environment,
    required String url,
    required String publishableKey,
  }) {
    final parsedUrl = Uri.tryParse(url);
    return environment == 'development' &&
        parsedUrl != null &&
        parsedUrl.scheme == 'https' &&
        parsedUrl.host.endsWith('.supabase.co') &&
        publishableKey.startsWith('sb_publishable_') &&
        publishableKey.length > 'sb_publishable_'.length;
  }

  static Future<void> initialize() async {
    if (!isConfigured) return;
    await Supabase.initialize(url: url, publishableKey: publishableKey);
  }

  static SupabaseClient? get client =>
      isConfigured ? Supabase.instance.client : null;
}
