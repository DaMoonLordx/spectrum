/// Apariencia (por dispositivo, no por cuenta).
enum AppThemeMode {
  dark('Oscuro'),
  light('Claro'),
  system('Automático');

  const AppThemeMode(this.label);
  final String label;

  static AppThemeMode fromName(Object? name) {
    for (final m in AppThemeMode.values) {
      if (m.name == name) return m;
    }
    return AppThemeMode.dark;
  }
}

class AppearanceSettings {
  const AppearanceSettings({
    this.themeMode = AppThemeMode.dark,
    this.accentIndex = 0,
    this.textScale = 1.0,
    this.reduceMotion = false,
    this.highContrast = false,
  });

  static const double minScale = 0.85;
  static const double maxScale = 1.3;

  final AppThemeMode themeMode;
  final int accentIndex;
  final double textScale;
  final bool reduceMotion;
  final bool highContrast;

  AppearanceSettings copyWith({
    AppThemeMode? themeMode,
    int? accentIndex,
    double? textScale,
    bool? reduceMotion,
    bool? highContrast,
  }) =>
      AppearanceSettings(
        themeMode: themeMode ?? this.themeMode,
        accentIndex: accentIndex ?? this.accentIndex,
        textScale: textScale ?? this.textScale,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        highContrast: highContrast ?? this.highContrast,
      );

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'accentIndex': accentIndex,
        'textScale': textScale,
        'reduceMotion': reduceMotion,
        'highContrast': highContrast,
      };

  factory AppearanceSettings.fromJson(Map<String, dynamic> json) {
    final scale = json['textScale'];
    final accent = json['accentIndex'];
    return AppearanceSettings(
      themeMode: AppThemeMode.fromName(json['themeMode']),
      accentIndex: accent is int && accent >= 0 && accent < 4 ? accent : 0,
      textScale: scale is num
          ? scale.toDouble().clamp(minScale, maxScale).toDouble()
          : 1.0,
      reduceMotion: json['reduceMotion'] == true,
      highContrast: json['highContrast'] == true,
    );
  }
}

class NotificationSettings {
  const NotificationSettings({
    this.newConnections = true,
    this.messages = true,
    this.newLikes = true,
    this.gameChallenges = false,
    this.musicNews = true,
    this.weeklySummary = false,
    this.doNotDisturb = true,
    this.dndFromMinutes = 22 * 60,
    this.dndToMinutes = 7 * 60,
    this.friendRequests = true,
    this.ranking = true,
    this.streakReminder = true,
  });

  final bool newConnections;
  final bool messages;
  final bool newLikes;
  final bool gameChallenges;
  final bool musicNews;
  final bool weeklySummary;
  final bool doNotDisturb;
  final int dndFromMinutes;
  final int dndToMinutes;

  /// Solicitudes de amistad y amistades aceptadas.
  final bool friendRequests;

  /// Cuando un amigo te supera en el ranking de la temporada.
  final bool ranking;

  /// Recordatorio diario para no perder la racha de juegos.
  final bool streakReminder;

  /// ¿Ahora es horario de "No molestar"?
  bool isQuietAt(DateTime t) {
    if (!doNotDisturb) return false;
    final m = t.hour * 60 + t.minute;
    return dndFromMinutes <= dndToMinutes
        ? m >= dndFromMinutes && m < dndToMinutes
        : m >= dndFromMinutes || m < dndToMinutes; // cruza medianoche
  }

  /// Hay al menos una categoría activa.
  bool get anyEnabled =>
      newConnections ||
      messages ||
      newLikes ||
      gameChallenges ||
      musicNews ||
      weeklySummary ||
      friendRequests ||
      ranking ||
      streakReminder;

  NotificationSettings copyWith({
    bool? newConnections,
    bool? messages,
    bool? newLikes,
    bool? gameChallenges,
    bool? musicNews,
    bool? weeklySummary,
    bool? doNotDisturb,
    int? dndFromMinutes,
    int? dndToMinutes,
    bool? friendRequests,
    bool? ranking,
    bool? streakReminder,
  }) =>
      NotificationSettings(
        newConnections: newConnections ?? this.newConnections,
        messages: messages ?? this.messages,
        newLikes: newLikes ?? this.newLikes,
        gameChallenges: gameChallenges ?? this.gameChallenges,
        musicNews: musicNews ?? this.musicNews,
        weeklySummary: weeklySummary ?? this.weeklySummary,
        doNotDisturb: doNotDisturb ?? this.doNotDisturb,
        dndFromMinutes: dndFromMinutes ?? this.dndFromMinutes,
        dndToMinutes: dndToMinutes ?? this.dndToMinutes,
        friendRequests: friendRequests ?? this.friendRequests,
        ranking: ranking ?? this.ranking,
        streakReminder: streakReminder ?? this.streakReminder,
      );

  Map<String, dynamic> toJson() => {
        'newConnections': newConnections,
        'messages': messages,
        'newLikes': newLikes,
        'gameChallenges': gameChallenges,
        'musicNews': musicNews,
        'weeklySummary': weeklySummary,
        'doNotDisturb': doNotDisturb,
        'dndFromMinutes': dndFromMinutes,
        'dndToMinutes': dndToMinutes,
        'friendRequests': friendRequests,
        'ranking': ranking,
        'streakReminder': streakReminder,
      };

  factory NotificationSettings.fromJson(Map<String, dynamic> json) {
    const d = NotificationSettings();
    bool b(String k, bool def) => json[k] is bool ? json[k] as bool : def;
    int i(String k, int def) => json[k] is int ? json[k] as int : def;
    return NotificationSettings(
      newConnections: b('newConnections', d.newConnections),
      messages: b('messages', d.messages),
      newLikes: b('newLikes', d.newLikes),
      gameChallenges: b('gameChallenges', d.gameChallenges),
      musicNews: b('musicNews', d.musicNews),
      weeklySummary: b('weeklySummary', d.weeklySummary),
      doNotDisturb: b('doNotDisturb', d.doNotDisturb),
      dndFromMinutes: i('dndFromMinutes', d.dndFromMinutes),
      dndToMinutes: i('dndToMinutes', d.dndToMinutes),
      friendRequests: b('friendRequests', d.friendRequests),
      ranking: b('ranking', d.ranking),
      streakReminder: b('streakReminder', d.streakReminder),
    );
  }
}

enum WhoCanMessage {
  connections('Conexiones'),
  everyone('Todos');

  const WhoCanMessage(this.label);
  final String label;

  static WhoCanMessage fromName(Object? name) =>
      name == WhoCanMessage.everyone.name
          ? WhoCanMessage.everyone
          : WhoCanMessage.connections;
}

class PrivacySettings {
  const PrivacySettings({
    this.appearInDiscover = true,
    this.showAge = true,
    this.showActivity = false,
    this.whoCanMessage = WhoCanMessage.connections,
    this.ageMin = 18,
    this.ageMax = 30,
    this.maxDistanceKm = 25,
    this.blocked = const [],
  });

  static const int minAllowedAge = 18;
  static const int maxAllowedAge = 60;
  static const int minDistance = 1;
  static const int maxDistance = 100;

  final bool appearInDiscover;
  final bool showAge;
  final bool showActivity;
  final WhoCanMessage whoCanMessage;
  final int ageMin;
  final int ageMax;
  final int maxDistanceKm;
  final List<String> blocked;

  PrivacySettings copyWith({
    bool? appearInDiscover,
    bool? showAge,
    bool? showActivity,
    WhoCanMessage? whoCanMessage,
    int? ageMin,
    int? ageMax,
    int? maxDistanceKm,
    List<String>? blocked,
  }) =>
      PrivacySettings(
        appearInDiscover: appearInDiscover ?? this.appearInDiscover,
        showAge: showAge ?? this.showAge,
        showActivity: showActivity ?? this.showActivity,
        whoCanMessage: whoCanMessage ?? this.whoCanMessage,
        ageMin: ageMin ?? this.ageMin,
        ageMax: ageMax ?? this.ageMax,
        maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
        blocked: blocked ?? this.blocked,
      );

  Map<String, dynamic> toJson() => {
        'appearInDiscover': appearInDiscover,
        'showAge': showAge,
        'showActivity': showActivity,
        'whoCanMessage': whoCanMessage.name,
        'ageMin': ageMin,
        'ageMax': ageMax,
        'maxDistanceKm': maxDistanceKm,
        'blocked': blocked,
      };

  factory PrivacySettings.fromJson(Map<String, dynamic> json) {
    const d = PrivacySettings();
    bool b(String k, bool def) => json[k] is bool ? json[k] as bool : def;
    int i(String k, int def) => json[k] is int ? json[k] as int : def;
    final blocked = json['blocked'];
    final min = i('ageMin', d.ageMin);
    final max = i('ageMax', d.ageMax);
    final validRange = min < max;
    return PrivacySettings(
      appearInDiscover: b('appearInDiscover', d.appearInDiscover),
      showAge: b('showAge', d.showAge),
      showActivity: b('showActivity', d.showActivity),
      whoCanMessage: WhoCanMessage.fromName(json['whoCanMessage']),
      ageMin: validRange ? min : d.ageMin,
      ageMax: validRange ? max : d.ageMax,
      maxDistanceKm: i('maxDistanceKm', d.maxDistanceKm)
          .clamp(minDistance, maxDistance)
          .toInt(),
      // Se descartan los dos bloqueados de ejemplo ("Rodrigo M." y "Karla T.")
      // que las versiones anteriores guardaban en cada cuenta nueva.
      blocked: blocked is List
          ? [
              for (final e in blocked)
                if ('$e' != 'Rodrigo M.' && '$e' != 'Karla T.') '$e',
            ]
          : d.blocked,
    );
  }
}

class AccountSettings {
  const AccountSettings({
    this.phone = '',
    this.twoFactor = false,
    this.language = 'es',
    this.region = 'México',
    this.passwordUpdatedAt,
  });

  final String phone;
  final bool twoFactor;
  final String language;
  final String region;
  final DateTime? passwordUpdatedAt;

  AccountSettings copyWith({
    String? phone,
    bool? twoFactor,
    String? language,
    String? region,
    DateTime? passwordUpdatedAt,
  }) =>
      AccountSettings(
        phone: phone ?? this.phone,
        twoFactor: twoFactor ?? this.twoFactor,
        language: language ?? this.language,
        region: region ?? this.region,
        passwordUpdatedAt: passwordUpdatedAt ?? this.passwordUpdatedAt,
      );

  Map<String, dynamic> toJson() => {
        'phone': phone,
        'twoFactor': twoFactor,
        'language': language,
        'region': region,
        'passwordUpdatedAt': passwordUpdatedAt?.toIso8601String(),
      };

  factory AccountSettings.fromJson(Map<String, dynamic> json) =>
      AccountSettings(
        phone: '${json['phone'] ?? ''}',
        twoFactor: json['twoFactor'] == true,
        language: '${json['language'] ?? 'es'}',
        region: '${json['region'] ?? 'México'}',
        passwordUpdatedAt: json['passwordUpdatedAt'] is String
            ? DateTime.tryParse(json['passwordUpdatedAt'] as String)
            : null,
      );
}

/// Ajustes de una cuenta (notificaciones, privacidad y cuenta).
class UserSettings {
  const UserSettings({
    this.notifications = const NotificationSettings(),
    this.privacy = const PrivacySettings(),
    this.account = const AccountSettings(),
  });

  final NotificationSettings notifications;
  final PrivacySettings privacy;
  final AccountSettings account;

  UserSettings copyWith({
    NotificationSettings? notifications,
    PrivacySettings? privacy,
    AccountSettings? account,
  }) =>
      UserSettings(
        notifications: notifications ?? this.notifications,
        privacy: privacy ?? this.privacy,
        account: account ?? this.account,
      );

  Map<String, dynamic> toJson() => {
        'notifications': notifications.toJson(),
        'privacy': privacy.toJson(),
        'account': account.toJson(),
      };

  factory UserSettings.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> m(String k) =>
        json[k] is Map<String, dynamic> ? json[k] as Map<String, dynamic> : {};
    return UserSettings(
      notifications: NotificationSettings.fromJson(m('notifications')),
      privacy: PrivacySettings.fromJson(m('privacy')),
      account: AccountSettings.fromJson(m('account')),
    );
  }
}
