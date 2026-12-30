
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static SupabaseClient get client =>
      Supabase.instance.client;

  static User? get currentUser =>
      client.auth.currentUser;

  static Future<void> signOut() async {
    await client.auth.signOut();
  }

  static Future<String?> getCurrentUserRole() async {
    final user = currentUser;

    if (user == null) return null;

    final profile = await client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();

    return profile?['role'] as String?;
  }
}
