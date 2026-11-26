import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseBackend {
  static const defaultUrl = 'https://skvphdfvnahqtxmwovys.supabase.co';
  static const defaultKey =
      'sb_publishable_3_KY-mWmhD7dXQPRrzZdMw_hXCxMnGt';

  static const url =
      String.fromEnvironment('SUPABASE_URL', defaultValue: defaultUrl);
  static const publishableKey = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: defaultKey);
  static Future<void>? _initialization;

  static bool get isConfigured =>
      url.startsWith('https://') && publishableKey.isNotEmpty;

  static SupabaseClient? get client =>
      isConfigured ? Supabase.instance.client : null;

  static Future<void> initialize() {
    if (!isConfigured) return Future<void>.value();
    return _initialization ??=
        Supabase.initialize(url: url, publishableKey: publishableKey)
            .then<void>((_) {});
  }

  static Future<void> signInWithGoogle() async {
    final supabase = client;
    if (supabase == null) {
      throw StateError('Konfigurasi Supabase belum diisi.');
    }
    await supabase.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? Uri.base.origin : 'io.atani.app://login-callback',
      authScreenLaunchMode:
          kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    );
  }

  static Future<Map<String, dynamic>> loadProfile({
    required String userId,
    String? requestedRole,
  }) async {
    final supabase = client;
    if (supabase == null) throw StateError('Supabase belum diinisialisasi.');
    if (requestedRole == 'seller') {
      await supabase.rpc('request_seller_role');
    }
    final result = await supabase
        .from('profiles')
        .select('role, full_name, seller_status')
        .eq('id', userId)
        .single();
    return Map<String, dynamic>.from(result);
  }
}
