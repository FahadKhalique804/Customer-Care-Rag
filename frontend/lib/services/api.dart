import 'package:shared_preferences/shared_preferences.dart';

class Api {
  static String _baseUrl = 'http://localhost:8000/api';

  /// Initializes the base URL from SharedPreferences
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _baseUrl = prefs.getString('api_base_url') ?? 'http://localhost:8000/api';
  }

  /// Updates the base URL dynamically and persists it
  static Future<void> updateBaseUrl(String newUrl) async {
    final prefs = await SharedPreferences.getInstance();
    if (newUrl.endsWith('/')) {
      newUrl = newUrl.substring(0, newUrl.length - 1);
    }
    await prefs.setString('api_base_url', newUrl);
    _baseUrl = newUrl;
  }

  // Endpoints
  static String get baseUrl => _baseUrl;
  static String get chat => '$_baseUrl/chat';
  static String get upload => '$_baseUrl/upload';
  static String get index => '$_baseUrl/index';
  static String get history => '$_baseUrl/history';
  static String get summarize => '$_baseUrl/summarize';
  static String get documents => '$_baseUrl/documents';
  static String get feedback => '$_baseUrl/feedback';
  static String deleteDocument(int id) => '$_baseUrl/document/$id';
}
