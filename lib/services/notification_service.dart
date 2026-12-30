
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

class NotificationService {
  NotificationService._();

  static SupabaseClient get _client => SupabaseService.client;

  static String? get _userId => SupabaseService.currentUser?.id;

  /// Live notification stream for the currently signed-in user.
  static Stream<List<Map<String, dynamic>>> notificationStream() {
    final userId = _userId;

    if (userId == null) {
      return Stream.value([]);
    }

    return _client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('recipient_id', userId)
        .order('created_at', ascending: false);
  }

  /// Fetch the latest notifications once.
  static Future<List<Map<String, dynamic>>> getNotifications() async {
    final userId = _userId;

    if (userId == null) return [];

    final response = await _client
        .from('notifications')
        .select()
        .eq('recipient_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  /// Get the number of unread notifications.
  static Future<int> getUnreadCount() async {
    final userId = _userId;

    if (userId == null) return 0;

    final response = await _client
        .from('notifications')
        .select('id')
        .eq('recipient_id', userId)
        .eq('is_read', false);

    return response.length;
  }

  /// Mark one notification as read.
  static Future<void> markAsRead(String notificationId) async {
    final userId = _userId;

    if (userId == null) {
      throw Exception('No signed-in user.');
    }

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId)
        .eq('recipient_id', userId);
  }

  /// Mark all notifications as read for the current user.
  static Future<void> markAllAsRead() async {
    final userId = _userId;

    if (userId == null) {
      throw Exception('No signed-in user.');
    }

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('recipient_id', userId)
        .eq('is_read', false);
  }
}
