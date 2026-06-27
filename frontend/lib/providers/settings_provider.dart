import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:customer_support_rag/services/api.dart';

class SettingsProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  String _selectedModel = 'llama-3.3-70b-versatile';
  String _selectedLanguage = 'en';
  double _temperature = 0.2;
  int _topK = 5;
  String _apiBaseUrl = 'http://localhost:8000/api';

  ThemeMode get themeMode => _themeMode;
  String get selectedModel => _selectedModel;
  String get selectedLanguage => _selectedLanguage;
  double get temperature => _temperature;
  int get topK => _topK;
  String get apiBaseUrl => _apiBaseUrl;

  SettingsProvider() {
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Theme Mode
    final themeStr = prefs.getString('theme_mode');
    if (themeStr == 'light') {
      _themeMode = ThemeMode.light;
    } else if (themeStr == 'dark') {
      _themeMode = ThemeMode.dark;
    } else {
      _themeMode = ThemeMode.system;
    }

    // API URL
    _apiBaseUrl = prefs.getString('api_base_url') ?? 'http://localhost:8000/api';
    await Api.updateBaseUrl(_apiBaseUrl);

    // Other configurations
    _selectedModel = prefs.getString('groq_model') ?? 'llama-3.3-70b-versatile';
    _selectedLanguage = prefs.getString('app_language') ?? 'en';
    _temperature = prefs.getDouble('temperature') ?? 0.2;
    _topK = prefs.getInt('top_k') ?? 5;

    notifyListeners();
  }

  Future<void> toggleTheme(bool isDark) async {
    _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', isDark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<void> updateApiUrl(String newUrl) async {
    _apiBaseUrl = newUrl;
    await Api.updateBaseUrl(newUrl);
    notifyListeners();
  }

  Future<void> updateModel(String model) async {
    _selectedModel = model;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('groq_model', model);
    notifyListeners();
  }

  Future<void> updateLanguage(String lang) async {
    _selectedLanguage = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_language', lang);
    notifyListeners();
  }

  Future<void> updateTemperature(double val) async {
    _temperature = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('temperature', val);
    notifyListeners();
  }

  Future<void> updateTopK(int val) async {
    _topK = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('top_k', val);
    notifyListeners();
  }
}
