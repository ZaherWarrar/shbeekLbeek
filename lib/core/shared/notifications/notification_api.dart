import 'dart:async';
import 'dart:convert';

import 'package:app/controller/notifications/notifications_controller.dart';
import 'package:app/core/class/crud.dart';
import 'package:app/core/class/statusrequest.dart';
import 'package:app/core/function/auth_headers.dart';
import 'package:app/core/services/session_service.dart';
import 'package:app/core/shared/notifications/notification_inbox.dart';
import 'package:app/core/shared/notifications/notification_router.dart';
import 'package:app/data/datasource/model/notification_model.dart';
import 'package:app/data/datasource/remot/notifications_data.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

/// لازم يكون Top-Level حتى يشتغل والإشعار بالتطبيق مغلق.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await NotificationInbox.rememberRemote(message);
  // رسالة فيها notification يعرضها النظام. العرض المحلي هنا يكررها.
  if (message.notification != null) return;
  await NotificationApi.presentDataOnly(message);
}

class NotificationApi {
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
        'high_importance_channel',
        'High Importance Notifications',
        description: 'This channel is used for important notifications.',
        importance: Importance.high,
        playSound: true,
      );

  Future<void> init() async {
    try {
      await _firebaseMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (!kIsWeb) {
        await _initLocalNotifications();
      }

      await _initFirebaseListeners();

      final initial = await _firebaseMessaging.getInitialMessage();
      if (initial != null) {
        await NotificationInbox.rememberRemote(initial);
        NotificationRouter.hold(_modelFromRemote(initial));
      }

      _firebaseMessaging.onTokenRefresh.listen((_) {
        syncDeviceToken();
      });

      await getToken();
    } on FirebaseException catch (e, st) {
      debugPrint(
        '⚠️ FCM init skipped (${e.code}): ${e.message}\n'
        'تأكد من Google Play Services والإنترنت على الجهاز/المحاكي.',
      );
      debugPrint('$st');
    } catch (e, st) {
      debugPrint('⚠️ Notification init failed: $e');
      debugPrint('$st');
    }
  }

  Future<void> _initFirebaseListeners() async {
    await _firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final model = _modelFromRemote(message);
      await NotificationInbox.remember(model);
      if (kIsWeb) return;
      // iOS يعرض بلوك notification بنفسه بسبب presentation options.
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          message.notification != null) {
        return;
      }
      await _showLocal(model);
    });

    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
  }

  /// ينشئ القناة نفسها قبل runApp حتى تصل رسائل FCM التي تستخدمها.
  static Future<void> ensureAndroidChannel() async {
    if (kIsWeb) return;
    final plugin = FlutterLocalNotificationsPlugin();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await plugin.initialize(
      settings: const InitializationSettings(android: androidInit),
    );
    final androidPlugin = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_androidChannel);
  }

  /// رسالة data فقط: النظام لا يرسمها، فنعرضها على نفس القناة.
  static Future<void> presentDataOnly(RemoteMessage message) async {
    final model = NotificationModel.fromPush(
      id: message.messageId,
      title: message.notification?.title,
      body: message.notification?.body,
      data: Map<String, dynamic>.from(message.data),
      createdAt: message.sentTime,
    );
    if (model.title.isEmpty && model.body.isEmpty) return;

    final plugin = FlutterLocalNotificationsPlugin();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await plugin.initialize(
      settings: const InitializationSettings(android: androidInit),
    );
    final androidPlugin = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_androidChannel);
    await plugin.show(
      id: model.id.hashCode & 0x7fffffff,
      title: model.title,
      body: model.body,
      notificationDetails: _channelDetails(),
      payload: jsonEncode(model.toPayload()),
    );
  }

  static NotificationDetails _channelDetails() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannel.id,
        _androidChannel.name,
        channelDescription: _androidChannel.description,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }

  Future<void> _showLocal(NotificationModel model) {
    if (model.title.isEmpty && model.body.isEmpty) return Future.value();
    return _localNotifications.show(
      id: model.id.hashCode & 0x7fffffff,
      title: model.title,
      body: model.body,
      notificationDetails: _channelDetails(),
      payload: jsonEncode(model.toPayload()),
    );
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);

    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        final decoded = jsonDecode(payload);
        if (decoded is! Map) return;
        final model = NotificationModel.fromPush(
          data: Map<String, dynamic>.from(decoded),
        );
        _open(model);
      },
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_androidChannel);
  }

  void _handleMessage(RemoteMessage message) {
    _open(_modelFromRemote(message));
  }

  Future<void> _open(NotificationModel model) async {
    if (!await NotificationInbox.remember(model)) return;
    if (Get.isRegistered<NotificationsController>()) {
      await Get.find<NotificationsController>().markAsRead(model.id);
    }
    await NotificationRouter.open(model);
  }

  NotificationModel _modelFromRemote(RemoteMessage message) {
    return NotificationModel.fromPush(
      id: message.messageId,
      title: message.notification?.title,
      body: message.notification?.body,
      data: Map<String, dynamic>.from(message.data),
      createdAt: message.sentTime,
    );
  }

  Future<String?> getToken({int maxAttempts = 3}) async {
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final token = await _firebaseMessaging.getToken().timeout(
          const Duration(seconds: 8),
        );
        logFcmToken(token);
        return token;
      } on TimeoutException {
        debugPrint('⚠️ FCM getToken timed out');
        return null;
      } on FirebaseException catch (e) {
        final isRetryable =
            e.code == 'unknown' &&
            (e.message?.contains('SERVICE_NOT_AVAILABLE') ?? false);
        if (!isRetryable || attempt == maxAttempts) {
          debugPrint('⚠️ FCM getToken failed (${e.code}): ${e.message}');
          return null;
        }
        await Future<void>.delayed(Duration(seconds: attempt * 2));
      } catch (e) {
        debugPrint('⚠️ FCM getToken failed: $e');
        return null;
      }
    }
    return null;
  }

  static Future<void> syncDeviceToken() async {
    if (!Get.isRegistered<SessionService>() || !Get.isRegistered<Crud>()) {
      return;
    }
    if (!AuthHeaders.hasToken) return;

    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final token = await FirebaseMessaging.instance.getToken().timeout(
          const Duration(seconds: 20),
        );
        logFcmToken(token);
        if (token == null || token.isEmpty) {
          await Future<void>.delayed(Duration(seconds: attempt * 2));
          continue;
        }
        final result = await NotificationsData(
          Get.find<Crud>(),
        ).registerDeviceToken(token);
        if (result is! StatusRequest) return;
        if (result == StatusRequest.unauthorized) return;
        debugPrint('⚠️ FCM token sync rejected: $result');
      } catch (e) {
        debugPrint('⚠️ FCM token sync failed: $e');
      }
<<<<<<< HEAD
      await Future<void>.delayed(Duration(seconds: attempt * 2));
=======
      if (!AuthHeaders.hasToken) return;
      final token = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 8),
      );
      logFcmToken(token);
      if (token == null || token.isEmpty) return;
      final result = await NotificationsData(
        Get.find<Crud>(),
      ).registerDeviceToken(token);
      if (result is StatusRequest) {
        debugPrint('FCM token registration failed: ${result.name}');
      }
    } catch (e) {
      debugPrint('⚠️ FCM token sync failed: $e');
>>>>>>> 75ffa7f7cdaaf16713688173c2043e814eb7bb48
    }
  }

  static String? _loggedToken;

  static void logFcmToken(String? token) {
    if (token == null || token.isEmpty) {
      debugPrint('FCM token: empty');
      return;
    }
    if (_loggedToken == token) return;
    _loggedToken = token;
    debugPrint('FCM TOKEN: $token', wrapWidth: 4096);
  }

  static Future<void> printFcmToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 15),
      );
      logFcmToken(token);
    } catch (e) {
      debugPrint('FCM token failed: $e');
    }
  }

  static Future<void> unregisterDeviceToken() async {
    try {
      if (!Get.isRegistered<Crud>() || !AuthHeaders.hasToken) return;
      final token = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 8),
      );
      if (token == null || token.isEmpty) return;
      await NotificationsData(Get.find<Crud>()).unregisterDeviceToken(token);
    } catch (e) {
      debugPrint('⚠️ FCM token remove failed: $e');
    }
  }

  static Future<void> clearDisplayedNotifications() async {
    try {
      await FlutterLocalNotificationsPlugin().cancelAll().timeout(
        const Duration(seconds: 2),
      );
    } catch (_) {
      /* Local cleanup must continue without platform services. */
    }
  }
}
