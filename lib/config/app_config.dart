import 'package:flutter/foundation.dart';

class AppConfig {
  static String get apiBaseUrl {
    final androidEmulator =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return androidEmulator
        ? 'http://10.0.2.2:3000/api'
        : 'http://localhost:3000/api';
  }

  static const googleClientId = '';
  static const googleServerClientId =
      '508896308195-h7r0cm8302k69n9hosmtu95qn93dn5mi.apps.googleusercontent.com';

  static const calendarId = 'YOUR_STUDIO_CALENDAR_ID';

  static const timeZone = 'YOUR_IANA_TIME_ZONE';

  static const studioEmail = 'YOUR_STUDIO_EMAIL';

  static const studioName = 'Anne Nail Studio';
  static const currencyCode = 'MXN';

  static const signatureServiceId = 1;
  static const signatureServicePrice = 45.0;
  static const signatureServiceDuration = Duration(minutes: 60);
}
