/// Everything that depends on the web developer's backend lives here.
/// When the API docs arrive, only this file (and the mapping in api_service.dart) should change.
class ApiConfig {
  /// TODO: replace with the real base URL, e.g. https://systematicitsolutions.com/crm/api
  static const baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://127.0.0.1:8080/api/v1');

  /// false = use the local demo data in store.dart; true = call the API.
  /// Build with --dart-define=USE_API=true --dart-define=API_BASE_URL=https://...
  static const useApi = bool.fromEnvironment('USE_API', defaultValue: false);

  static const timeout = Duration(seconds: 20);

  /// Header used for auth. Change if the backend uses something else.
  static const authHeader = 'Authorization';
  static String authValue(String token) => 'Bearer $token';
}

/// Endpoint paths relative to baseUrl, as in the developer's openapi.yaml (batch 1).
class Endpoints {
  static const login = '/auth/login';
  static const logout = '/auth/logout';
  static const me = '/me';
  static const changePassword = '/me/password'; // POST {current_password, password}

  static const users = '/users'; // GET list, POST create
  static String user(String id) => '/users/$id'; // PUT update, DELETE

  static const attendanceToday = '/attendance/today'; // GET
  static const clockIn = '/attendance/clock-in'; // POST
  static const clockOut = '/attendance/clock-out'; // POST
  static const breakStart = '/attendance/break/start'; // POST
  static const breakEnd = '/attendance/break/end'; // POST
  static const attendanceMine = '/attendance'; // GET ?from&to&user_id
  static const breakAppeal = '/attendance/break/appeal'; // POST {type}
  static const attendanceSummary = '/attendance/summary'; // GET ?month&user_id

  static const announcements = '/announcements'; // GET list, POST create
  static String announcement(String id) => '/announcements/$id'; // DELETE

  static const notifications = '/notifications'; // GET mine
  static const sendNotification = '/admin/notifications/send'; // POST {title, message, user_id?}
  static const logoutAll = '/auth/logout-all';
  static const notificationsReadAll = '/notifications/read'; // POST

  static const deviceToken = '/devices'; // POST register push token
}
