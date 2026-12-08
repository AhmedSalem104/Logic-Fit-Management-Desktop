import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/cloud/supabase_bootstrap.dart';

void main() {
  group('Supabase Development configuration guard', () {
    const validUrl = 'https://dev-project.supabase.co';
    const validKey = 'sb_publishable_development-example';

    test('accepts a hosted Development project with a publishable key', () {
      expect(
        SupabaseBootstrap.acceptsConfiguration(
          environment: 'development',
          url: validUrl,
          publishableKey: validKey,
        ),
        isTrue,
      );
    });

    test('refuses Production even when URL and key are otherwise valid', () {
      expect(
        SupabaseBootstrap.acceptsConfiguration(
          environment: 'production',
          url: validUrl,
          publishableKey: validKey,
        ),
        isFalse,
      );
    });

    test(
      'refuses missing environment, malformed URL, and secret-key format',
      () {
        expect(
          SupabaseBootstrap.acceptsConfiguration(
            environment: '',
            url: validUrl,
            publishableKey: validKey,
          ),
          isFalse,
        );
        expect(
          SupabaseBootstrap.acceptsConfiguration(
            environment: 'development',
            url: 'http://dev-project.supabase.co',
            publishableKey: validKey,
          ),
          isFalse,
        );
        expect(
          SupabaseBootstrap.acceptsConfiguration(
            environment: 'development',
            url: validUrl,
            publishableKey: 'service_role_secret',
          ),
          isFalse,
        );
      },
    );
  });
}
