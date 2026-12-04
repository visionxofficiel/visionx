/// Configuration de la base Supabase de VisionX.
///
/// Les valeurs peuvent être remplacées au moment de la compilation :
/// `flutter build web --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`
///
/// La clé publishable est conçue pour être embarquée dans un client. L'accès
/// aux données est protégé par les politiques RLS du fichier `supabase/setup.sql`.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://soqpwqgrepliyvsxitrc.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_oo87kGXdyh4Mv5BD5trYcg_1vn5kHRs',
  );

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;

  /// Les comptes Supabase Auth utilisent un email dérivé de l'identifiant local.
  /// Exemple : `dg` -> `dg@visionx.app`.
  static String emailFor(String username) {
    final cleaned = username
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]'), '');
    return '${cleaned.isEmpty ? 'utilisateur' : cleaned}@visionx.app';
  }

  static String? usernameFromEmail(String? email) {
    final value = email?.trim().toLowerCase() ?? '';
    const suffix = '@visionx.app';
    if (!value.endsWith(suffix)) return null;
    return value.substring(0, value.length - suffix.length);
  }
}
