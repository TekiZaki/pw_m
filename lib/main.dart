import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'screens/home_screen.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'providers/password_settings_provider.dart'; // Import new password settings provider

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      // Use MultiProvider for multiple providers
      providers: [
        ChangeNotifierProvider(create: (context) => ThemeProvider()),
        ChangeNotifierProvider(
            create: (context) =>
                PasswordSettingsProvider()), // New: Provide PasswordSettingsProvider
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Watch the ThemeProvider for changes
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeProvider.lightTheme, // Light theme definition
      darkTheme: ThemeProvider.darkTheme, // Dark theme definition
      themeMode: themeProvider.themeMode, // Use the current theme mode
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({Key? key}) : super(key: key);

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final LocalAuthentication auth = LocalAuthentication();
  bool _canCheckBiometrics = false;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _checkBiometricsAndAuthenticate();
  }

  Future<void> _checkBiometricsAndAuthenticate() async {
    bool canCheckBiometrics = false;
    try {
      canCheckBiometrics = await auth.canCheckBiometrics;
    } on PlatformException catch (e) {
      print("Error checking biometrics: $e");
      // Handle cases where biometrics are not available or permissions denied
    }

    if (!mounted) return;

    setState(() {
      _canCheckBiometrics = canCheckBiometrics;
    });

    if (_canCheckBiometrics) {
      await _authenticate();
    } else {
      // If no biometrics available, allow access directly for now.
      // In a real app, you might fall back to a PIN/password.
      setState(() {
        _isAuthenticated = true;
      });
    }
  }

  Future<void> _authenticate() async {
    bool authenticated = false;
    try {
      authenticated = await auth.authenticate(
        localizedReason: 'Authenticate to access your saved passwords',
        options: const AuthenticationOptions(
          stickyAuth:
              true, // Keep authentication UI visible until success or user cancels
          biometricOnly: true, // Only allow biometric authentication
        ),
      );
    } on PlatformException catch (e) {
      print("Error during authentication: $e");
      // Handle cases like user canceling, no biometrics enrolled, etc.
      if (e.code == 'NotEnrolled') {
        _showSnackBar(
            'No biometrics enrolled. Please set up fingerprint/Face ID.');
      } else if (e.code == 'LockedOut' || e.code == 'PermanentlyLockedOut') {
        _showSnackBar(
            'Biometric authentication is locked. Please try again later or use device passcode.');
      } else if (e.code == 'PasscodeNotSet') {
        _showSnackBar(
            'Device Passcode not set. Please set a passcode to use biometrics.');
      } else {
        _showSnackBar('Authentication failed or cancelled: ${e.message}');
      }
    }

    if (!mounted) return;

    setState(() {
      _isAuthenticated = authenticated;
    });

    if (!_isAuthenticated) {
      // If authentication fails or is cancelled, you might want to exit the app
      // or show a persistent message, or offer a fallback.
      // For now, let's keep showing the auth screen until successful.
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Use Theme.of(context) to get current theme colors
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final cardColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final buttonColor = isDarkMode ? Colors.blueGrey[800] : Colors.blueAccent;

    if (_isAuthenticated) {
      return const HomeScreen(); // Show HomeScreen if authenticated
    } else {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_open,
                size: 80,
                color: textColor.withOpacity(0.7),
              ),
              const SizedBox(height: 20),
              Text(
                'Unlock Password Manager',
                style: TextStyle(fontSize: 24, color: textColor),
              ),
              const SizedBox(height: 30),
              if (_canCheckBiometrics)
                ElevatedButton.icon(
                  onPressed: _authenticate,
                  icon: Icon(Icons.fingerprint, color: Colors.white),
                  label: Text('Authenticate',
                      style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: buttonColor,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 30, vertical: 15),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                )
              else
                Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Text(
                    'Biometric authentication not available or configured. Please set up fingerprint/Face ID on your device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: textColor.withOpacity(0.7), fontSize: 16),
                  ),
                ),
            ],
          ),
        ),
      );
    }
  }
}
