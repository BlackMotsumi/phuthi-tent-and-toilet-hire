
import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

class PushNotificationService {
  static final FirebaseMessaging _messaging =
      FirebaseMessaging.instance;

  static const String _webVapidKey =
      'BKyk5_0WD8Ep27Yn6ehzKmKIwuGzxpVKesNryJ965to8XoFZ4RcyBNLMKe2tdPyCHfztAV9kuUdcNf96OeJFmcU';

  static bool _initialized = false;
  static bool _listenersAttached = false;

  static StreamSubscription<String>? _registrationSubscription;
  static StreamSubscription<RemoteMessage>? _messageSubscription;

  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      final user = SupabaseService.currentUser;

      if (user == null) {
        debugPrint('PHUTHI: No authenticated user.');
        return;
      }

      // Attach listeners before Firebase registration.
      if (!_listenersAttached) {
        _registrationSubscription =
            _messaging.onRegistered.listen(
          (installationId) {
            unawaited(
              _saveInstallationId(installationId),
            );
          },
          onError: (error) {
            debugPrint(
              'PHUTHI registration listener error: $error',
            );
          },
        );

        _messageSubscription =
            FirebaseMessaging.onMessage.listen(
          (RemoteMessage message) {
            debugPrint(
              'PHUTHI foreground notification received: '
              '${message.notification?.title}',
            );
          },
        );

        _listenersAttached = true;
      }

      // Request notification permission.
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus ==
          AuthorizationStatus.denied) {
        debugPrint(
          'PHUTHI notification permission denied.',
        );
        return;
      }

      // Register with Firebase.
      if (kIsWeb) {
        await _messaging.register(
          vapidKey: _webVapidKey,
          serviceWorkerScriptPath: 'firebase-messaging-sw.js',
        );
      } else {
        await _messaging.register();
      }

      _initialized = true;

      debugPrint(
        'PHUTHI push notification registration completed.',
      );
    } catch (e) {
      debugPrint(
        'PHUTHI push notification setup error: $e',
      );
    }
  }

  // SAVE FIREBASE INSTALLATION ID TO SUPABASE
  static Future<void> _saveInstallationId(
    String installationId,
  ) async {
    try {
      final user = SupabaseService.currentUser;

      if (user == null) {
        debugPrint(
          'PHUTHI: Cannot save device without login.',
        );
        return;
      }

      final now = DateTime.now().toUtc().toIso8601String();

      final String platform;

      if (kIsWeb) {
        platform = 'web';
      } else {
        switch (defaultTargetPlatform) {
          case TargetPlatform.android:
            platform = 'android';
            break;

          case TargetPlatform.iOS:
          case TargetPlatform.macOS:
            platform = 'ios';
            break;

          default:
            platform = 'other';
        }
      }

      await SupabaseService.client
          .from('push_devices')
          .upsert(
        {
          'user_id': user.id,
          'firebase_installation_id': installationId,
          'platform': platform,
          'is_active': true,
          'updated_at': now,
          'last_seen_at': now,
        },
        onConflict: 'user_id,firebase_installation_id',
      );

      debugPrint(
        'PHUTHI: Device registration saved successfully.',
      );
    } on PostgrestException catch (e) {
      debugPrint(
        'PHUTHI Supabase device registration error: ${e.message}',
      );
    } catch (e) {
      debugPrint(
        'PHUTHI device registration error: $e',
      );
    }
  }
}
