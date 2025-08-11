// lib/screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../providers/password_settings_provider.dart'; // Import new provider

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final passwordSettings = Provider.of<PasswordSettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          _buildSectionHeader(context, 'Theme'),
          RadioListTile<ThemeMode>(
            title: Text(
              'System Default',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            value: ThemeMode.system,
            groupValue: themeProvider.themeMode,
            onChanged: (ThemeMode? value) {
              if (value != null) {
                themeProvider.setThemeMode(value);
              }
            },
          ),
          RadioListTile<ThemeMode>(
            title: Text(
              'Light Mode',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            value: ThemeMode.light,
            groupValue: themeProvider.themeMode,
            onChanged: (ThemeMode? value) {
              if (value != null) {
                themeProvider.setThemeMode(value);
              }
            },
          ),
          RadioListTile<ThemeMode>(
            title: Text(
              'Dark Mode',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            value: ThemeMode.dark,
            groupValue: themeProvider.themeMode,
            onChanged: (ThemeMode? value) {
              if (value != null) {
                themeProvider.setThemeMode(value);
              }
            },
          ),
          // New Password Generation Settings
          _buildSectionHeader(context, 'Password Generation'),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                Text(
                  'Password Length: ${passwordSettings.passwordLength}',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                Expanded(
                  child: Slider(
                    value: passwordSettings.passwordLength.toDouble(),
                    min: 8,
                    max: 32,
                    divisions: 24,
                    label: passwordSettings.passwordLength.round().toString(),
                    onChanged: (double value) {
                      passwordSettings.setPasswordLength(value.round());
                    },
                  ),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: Text(
              'Include Uppercase Letters (A-Z)',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            value: passwordSettings.includeUppercase,
            onChanged: (bool value) {
              passwordSettings.setIncludeUppercase(value);
            },
          ),
          SwitchListTile(
            title: Text(
              'Include Lowercase Letters (a-z)',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            value: passwordSettings.includeLowercase,
            onChanged: (bool value) {
              passwordSettings.setIncludeLowercase(value);
            },
          ),
          SwitchListTile(
            title: Text(
              'Include Numbers (0-9)',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            value: passwordSettings.includeNumbers,
            onChanged: (bool value) {
              passwordSettings.setIncludeNumbers(value);
            },
          ),
          SwitchListTile(
            title: Text(
              'Include Symbols (!@#\$...)',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            value: passwordSettings.includeSymbols,
            onChanged: (bool value) {
              passwordSettings.setIncludeSymbols(value);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color:
              Theme.of(context).primaryColor, // Use primary color for headers
        ),
      ),
    );
  }
}
