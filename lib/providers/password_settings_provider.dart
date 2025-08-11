// lib/providers/password_settings_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PasswordSettingsProvider extends ChangeNotifier {
  int _passwordLength = 16;
  bool _includeUppercase = true;
  bool _includeLowercase = true;
  bool _includeNumbers = true;
  bool _includeSymbols = true;

  int get passwordLength => _passwordLength;
  bool get includeUppercase => _includeUppercase;
  bool get includeLowercase => _includeLowercase;
  bool get includeNumbers => _includeNumbers;
  bool get includeSymbols => _includeSymbols;

  PasswordSettingsProvider() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _passwordLength = prefs.getInt('passwordLength') ?? 16;
    _includeUppercase = prefs.getBool('includeUppercase') ?? true;
    _includeLowercase = prefs.getBool('includeLowercase') ?? true;
    _includeNumbers = prefs.getBool('includeNumbers') ?? true;
    _includeSymbols = prefs.getBool('includeSymbols') ?? true;
    notifyListeners();
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('passwordLength', _passwordLength);
    await prefs.setBool('includeUppercase', _includeUppercase);
    await prefs.setBool('includeLowercase', _includeLowercase);
    await prefs.setBool('includeNumbers', _includeNumbers);
    await prefs.setBool('includeSymbols', _includeSymbols);
  }

  void setPasswordLength(int length) {
    if (_passwordLength != length) {
      _passwordLength = length;
      _saveSettings();
      notifyListeners();
    }
  }

  void setIncludeUppercase(bool value) {
    if (_includeUppercase != value) {
      _includeUppercase = value;
      _saveSettings();
      notifyListeners();
    }
  }

  void setIncludeLowercase(bool value) {
    if (_includeLowercase != value) {
      _includeLowercase = value;
      _saveListeners();
      notifyListeners();
    }
  }

  void setIncludeNumbers(bool value) {
    if (_includeNumbers != value) {
      _includeNumbers = value;
      _saveSettings();
      notifyListeners();
    }
  }

  void setIncludeSymbols(bool value) {
    if (_includeSymbols != value) {
      _includeSymbols = value;
      _saveSettings();
      notifyListeners();
    }
  }

  // Helper method to save settings, used by all setters
  void _saveListeners() {
    _saveSettings();
  }
}
