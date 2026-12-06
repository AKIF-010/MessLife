
// File: lib/core/app_config.dart
// Public client settings. Never put an API secret here (plan 8.5 / 23.4):
// secrets live in Supabase Edge Function secrets only.
class AppConfig {
  AppConfig._();

  /// Supabase project URL and anon (public) key — used to call Edge Functions.
  static const supabaseUrl = 'https://YOUR-PROJECT.supabase.co';
  static const supabaseAnonKey = 'YOUR-SUPABASE-ANON-KEY';
}