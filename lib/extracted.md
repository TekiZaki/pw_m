# Code Dump for lib

**Selected Extensions:** .dart

---

## lib/main.dart

```dart
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'screens/home_screen.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart'; // Import provider
import 'providers/theme_provider.dart'; // Import your theme provider

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      // Provide ThemeProvider
      create: (context) => ThemeProvider(),
      child: const MyApp(), // Wrap your app with MyApp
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

```

## lib/db/database_helper.dart

```dart
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/item.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('items.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3, // Version remains 3
      onCreate: _createDB,
      onUpgrade: _onUpgrade, // We will modify this
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';
    const textNullableType = 'TEXT';
    const integerType = 'INTEGER NOT NULL'; // For timestamps

    await db.execute('''
CREATE TABLE items (
  id $idType,
  name $textType,
  description $textType,
  category $textNullableType DEFAULT 'Uncategorized',
  createdAt $integerType,
  lastModified $integerType
  )
''');
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Migrate from version 1 to 2: Add category column
      await db.execute(
          "ALTER TABLE items ADD COLUMN category TEXT DEFAULT 'Uncategorized'");
    }
    if (oldVersion < 3) {
      // Migrate from version 2 to 3: Add createdAt and lastModified columns
      // Step 1: Add columns as nullable first, or with a constant default (like 0)
      // SQLite doesn't allow non-constant defaults in ALTER TABLE ADD COLUMN
      await db.execute(
          "ALTER TABLE items ADD COLUMN createdAt INTEGER DEFAULT 0"); // Add with a constant default
      await db.execute(
          "ALTER TABLE items ADD COLUMN lastModified INTEGER DEFAULT 0");

      // Step 2: Populate the new columns for existing rows with the desired non-constant value
      // This uses a subquery to get the current timestamp in UTC for all existing rows
      await db.execute(
          "UPDATE items SET createdAt = (CAST(strftime('%s','now') AS INT)) WHERE createdAt = 0 OR createdAt IS NULL");
      await db.execute(
          "UPDATE items SET lastModified = (CAST(strftime('%s','now') AS INT)) WHERE lastModified = 0 OR lastModified IS NULL");

      // Optional Step 3: If you absolutely need them NOT NULL and didn't set them as such initially
      // (our _createDB has them NOT NULL, so this might not be strictly needed for future inserts
      // if the model handles defaults, but for existing rows after this migration, it ensures consistency)
      // However, changing a column to NOT NULL after it's added is also tricky in SQLite
      // and usually involves another ALTER TABLE (e.g., creating new table, copying, dropping, renaming).
      // Given our Dart model ensures non-null values on Item creation/copy, it's safer to leave them
      // as `INTEGER NOT NULL` in CREATE and manage population during migration.
      // The `DEFAULT 0` on add combined with the `UPDATE` is the most straightforward for this scenario.
    }
    // Add more if (oldVersion < X) blocks for future migrations
  }

  Future<Item> createItem(Item item) async {
    final db = await instance.database;
    // Ensure item.toMap() includes 'category', 'createdAt', 'lastModified'
    final id = await db.insert('items', item.toMap());
    return item.copy(id: id);
  }

  Future<Item?> readItem(int id) async {
    final db = await instance.database;

    final maps = await db.query(
      'items',
      columns: [
        'id',
        'name',
        'description',
        'category',
        'createdAt',
        'lastModified'
      ], // Include new fields
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return Item.fromMap(maps.first);
    } else {
      return null;
    }
  }

  Future<List<Item>> readAllItems() async {
    final db = await instance.database;
    // Order by category then by name for better grouping display
    final result = await db.query('items', orderBy: 'category ASC, name ASC');
    return result.map((json) => Item.fromMap(json)).toList();
  }

  Future<int> updateItem(Item item) async {
    final db = await instance.database;

    return db.update(
      'items',
      item.toMap(), // Ensure item.toMap() includes 'category' and updated timestamps
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> deleteItem(int id) async {
    final db = await instance.database;

    return await db.delete(
      'items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }

  // New: Method to get all unique categories
  Future<List<String>> getAllCategories() async {
    final db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'items',
      distinct: true,
      columns: ['category'],
      where: "category IS NOT NULL AND category != ''", // Filter out null/empty
      orderBy: 'category ASC',
    );
    return maps.map((map) => map['category'] as String).toList();
  }
}

```

## lib/models/item.dart

```dart
class Item {
  final int? id;
  final String name;
  final String description;
  final String category;
  final DateTime createdAt;
  final DateTime lastModified;

  Item({
    this.id,
    required this.name,
    required this.description,
    this.category = 'Uncategorized',
    DateTime? createdAt,
    DateTime? lastModified,
  })  : createdAt = createdAt ?? DateTime.now(),
        lastModified = lastModified ?? DateTime.now();

  Item copy({
    int? id,
    String? name,
    String? description,
    String? category,
    DateTime? createdAt,
    DateTime? lastModified,
  }) =>
      Item(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        category: category ?? this.category,
        createdAt: createdAt ?? this.createdAt,
        lastModified: lastModified ?? this.lastModified,
      );

  // Updated to handle potential nulls for new fields in old exports
  factory Item.fromMap(Map<String, dynamic> json) => Item(
        id: json['id'] as int?,
        name: json['name'] as String,
        description: json['description'] as String,
        category: json['category'] as String? ?? 'Uncategorized',
        createdAt: json['createdAt'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
                (json['createdAt'] as int) * 1000)
            : DateTime.now(), // Provide fallback
        lastModified: json['lastModified'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
                (json['lastModified'] as int) * 1000)
            : DateTime.now(), // Provide fallback
      );

  // No change here, already good
  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'category': category,
        'createdAt': createdAt.millisecondsSinceEpoch ~/ 1000,
        'lastModified': lastModified.millisecondsSinceEpoch ~/ 1000,
      };

  // New: Convert to a Map suitable for JSON export (without 'id' if you prefer,
  // as ID is database specific, but keeping it can help in re-importing to same DB).
  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'category': category,
        'createdAt': createdAt.millisecondsSinceEpoch ~/ 1000,
        'lastModified': lastModified.millisecondsSinceEpoch ~/ 1000,
      };

  // New: Factory from JSON (similar to fromMap but for external use)
  factory Item.fromJson(Map<String, dynamic> json) => Item(
        name: json['name'] as String,
        description: json['description'] as String,
        category: json['category'] as String? ?? 'Uncategorized',
        createdAt: json['createdAt'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
                (json['createdAt'] as int) * 1000)
            : DateTime.now(),
        lastModified: json['lastModified'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
                (json['lastModified'] as int) * 1000)
            : DateTime.now(),
      );
}

```

## lib/providers/theme_provider.dart

```dart
// lib/providers/theme_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system; // Default to system theme

  ThemeMode get themeMode => _themeMode;

  ThemeProvider() {
    _loadThemeMode();
  }

  void _loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex =
        prefs.getInt('themeMode') ?? 0; // 0: system, 1: light, 2: dark
    _themeMode = ThemeMode.values[themeIndex];
    notifyListeners(); // Notify listeners after loading
  }

  void setThemeMode(ThemeMode mode) async {
    if (_themeMode != mode) {
      _themeMode = mode;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('themeMode', mode.index);
      notifyListeners(); // Notify listeners of the change
    }
  }

  // Define your custom dark and light themes
  static final ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: Colors.blue,
    scaffoldBackgroundColor: Colors.grey[100],
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.blue,
      foregroundColor: Colors.white,
    ),
    cardColor: Colors.white,
    textTheme: TextTheme(
      bodyLarge: TextStyle(color: Colors.grey[900]),
      bodyMedium: TextStyle(color: Colors.grey[700]),
      titleMedium: TextStyle(color: Colors.grey[900]),
    ),
    iconTheme: IconThemeData(color: Colors.grey[700]),
    inputDecorationTheme: InputDecorationTheme(
      labelStyle: TextStyle(color: Colors.grey[700]),
      hintStyle: TextStyle(color: Colors.grey[500]),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Colors.blueAccent),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Colors.grey[400]!),
      ),
      border: OutlineInputBorder(
        borderSide: BorderSide(color: Colors.grey[400]!),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.blueAccent,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.blueAccent,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Colors.blueAccent,
      foregroundColor: Colors.white,
    ),
    dialogTheme: DialogTheme(
      backgroundColor: Colors.white,
      titleTextStyle: TextStyle(color: Colors.grey[900], fontSize: 20),
      contentTextStyle: TextStyle(color: Colors.grey[700]),
    ),
    // For password strength indicator and other accents
    indicatorColor: Colors.blueAccent,
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Colors.blueAccent,
      linearTrackColor: Colors.grey[300],
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Colors.grey[800],
      contentTextStyle: TextStyle(color: Colors.white),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: TextStyle(color: Colors.grey[900]),
    ),
  );

  static final ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: Colors.blueGrey[800],
    scaffoldBackgroundColor: Colors.black,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.grey[900],
      foregroundColor: Colors.white,
    ),
    cardColor: Colors.grey[900],
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.white),
      bodyMedium: TextStyle(color: Colors.white70),
      titleMedium: TextStyle(color: Colors.white),
    ),
    iconTheme: const IconThemeData(color: Colors.white70),
    inputDecorationTheme: const InputDecorationTheme(
      labelStyle: TextStyle(color: Colors.white70),
      hintStyle: TextStyle(color: Colors.white54),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Colors.white70),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Colors.white10),
      ),
      border: OutlineInputBorder(
        borderSide: BorderSide(color: Colors.white10),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.blueGrey[800],
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.blueAccent,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Colors.grey[850],
      foregroundColor: Colors.white,
    ),
    dialogTheme: DialogTheme(
      backgroundColor: Colors.grey[900],
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 20),
      contentTextStyle: TextStyle(color: Colors.white70),
    ),
    indicatorColor: Colors.blueAccent,
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Colors.blueAccent,
      linearTrackColor: Colors.grey[700],
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Colors.grey[800],
      contentTextStyle: TextStyle(color: Colors.white),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: TextStyle(color: Colors.white),
    ),
  );
}

```

## lib/screens/add_edit_screen.dart

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../models/item.dart';
import '../utils/password_utils.dart';

enum PasswordStrength {
  weak,
  medium,
  strong,
  veryStrong,
  empty,
}

class AddEditScreen extends StatefulWidget {
  final Item? item;

  const AddEditScreen({Key? key, this.item}) : super(key: key);

  @override
  _AddEditScreenState createState() => _AddEditScreenState();
}

class _AddEditScreenState extends State<AddEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _categoryController = TextEditingController();
  bool _isPasswordObscured = true;
  PasswordStrength _passwordStrength = PasswordStrength.empty;

  List<String> _availableCategories = [];
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();

    if (widget.item != null) {
      _nameController.text = widget.item!.name;
      _passwordController.text = widget.item!.description;
      _selectedCategory = widget.item!.category;
      _updatePasswordStrength(_passwordController.text);
    } else {
      _selectedCategory = 'Uncategorized';
    }

    _loadCategories();
    _passwordController.addListener(_onPasswordChanged);
  }

  Future<void> _loadCategories() async {
    final categoriesFromDb = await DatabaseHelper.instance.getAllCategories();
    final Set<String> uniqueCategories = {};
    uniqueCategories.add('Uncategorized');

    for (var cat in categoriesFromDb) {
      if (cat.isNotEmpty) {
        uniqueCategories.add(cat);
      }
    }

    setState(() {
      _availableCategories = uniqueCategories.toList()
        ..sort((a, b) {
          if (a == 'Uncategorized') return -1;
          if (b == 'Uncategorized') return 1;
          return a.compareTo(b);
        });

      if (_selectedCategory == null ||
          !_availableCategories.contains(_selectedCategory)) {
        _selectedCategory = 'Uncategorized';
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.removeListener(_onPasswordChanged);
    _passwordController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  void _onPasswordChanged() {
    _updatePasswordStrength(_passwordController.text);
  }

  void _updatePasswordStrength(String password) {
    setState(() {
      _passwordStrength = _checkPasswordStrength(password);
    });
  }

  PasswordStrength _checkPasswordStrength(String password) {
    if (password.isEmpty) {
      return PasswordStrength.empty;
    }

    int score = 0;

    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (password.contains(RegExp(r'[A-Z]'))) score++;
    if (password.contains(RegExp(r'[a-z]'))) score++;
    if (password.contains(RegExp(r'[0-9]'))) score++;
    if (password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) score++;

    if (score < 3) {
      return PasswordStrength.weak;
    } else if (score < 5) {
      return PasswordStrength.medium;
    } else if (score < 7) {
      return PasswordStrength.strong;
    } else {
      return PasswordStrength.veryStrong;
    }
  }

  Color _getStrengthColor(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.empty:
        return Colors.grey;
      case PasswordStrength.weak:
        return Colors.red;
      case PasswordStrength.medium:
        return Colors.orange;
      case PasswordStrength.strong:
        return Colors.lightGreen;
      case PasswordStrength.veryStrong:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _getStrengthText(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.empty:
        return 'Enter a password';
      case PasswordStrength.weak:
        return 'Weak';
      case PasswordStrength.medium:
        return 'Medium';
      case PasswordStrength.strong:
        return 'Strong';
      case PasswordStrength.veryStrong:
        return 'Very Strong';
      default:
        return '';
    }
  }

  void _generateAndSetPassword() {
    final generatedPassword = PasswordUtils.generatePassword(length: 16);
    setState(() {
      _passwordController.text = generatedPassword;
      _updatePasswordStrength(generatedPassword);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Password generated!',
              style: Theme.of(context).snackBarTheme.contentTextStyle)),
    );
  }

  void _copyToClipboard(String text) {
    if (text.isNotEmpty) {
      Clipboard.setData(
        ClipboardData(text: text),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Copied to clipboard!',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Nothing to copy!',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    }
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a password';
    }
    if (_passwordStrength == PasswordStrength.weak) {
      return 'Password is too weak. Please make it stronger.';
    }
    return null;
  }

  Future<void> _addNewCategory() async {
    String? newCategoryName = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
          title: Text('Add New Category',
              style: Theme.of(context).dialogTheme.titleTextStyle),
          content: TextField(
            controller: _categoryController,
            autofocus: true,
            style: Theme.of(context).textTheme.bodyMedium,
            decoration: InputDecoration(
              hintText: 'Enter new category name',
              hintStyle: Theme.of(context).inputDecorationTheme.hintStyle,
              focusedBorder:
                  Theme.of(context).inputDecorationTheme.focusedBorder,
              enabledBorder:
                  Theme.of(context).inputDecorationTheme.enabledBorder,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel',
                  style: TextStyle(
                      color: Theme.of(context)
                          .textButtonTheme
                          .style!
                          .foregroundColor!
                          .resolve({}))),
            ),
            TextButton(
              onPressed: () {
                if (_categoryController.text.trim().isNotEmpty) {
                  Navigator.pop(context, _categoryController.text.trim());
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Category name cannot be empty',
                            style: Theme.of(context)
                                .snackBarTheme
                                .contentTextStyle)),
                  );
                }
              },
              child: Text('Add',
                  style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge!.color)),
            ),
          ],
        );
      },
    );

    if (newCategoryName != null && newCategoryName.isNotEmpty) {
      setState(() {
        if (!_availableCategories.contains(newCategoryName)) {
          _availableCategories.add(newCategoryName);
          _availableCategories.sort();
        }
        _selectedCategory = newCategoryName;
      });
      _categoryController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.item != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        title: Text(
          isEditing ? 'Edit Item' : 'Add Item',
          style: TextStyle(
            color: isEditing
                ? Colors.red
                : Theme.of(context).appBarTheme.foregroundColor,
          ),
        ),
        centerTitle: true,
        iconTheme: Theme.of(context).appBarTheme.iconTheme,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          elevation: 4.0,
          color: Theme.of(context).cardColor,
          margin: const EdgeInsets.symmetric(vertical: 16.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameController,
                    style: Theme.of(context).textTheme.bodyLarge,
                    decoration: InputDecoration(
                      labelText: 'Name',
                      labelStyle:
                          Theme.of(context).inputDecorationTheme.labelStyle,
                      prefixIcon: Icon(Icons.text_fields,
                          color: Theme.of(context).iconTheme.color),
                      border: Theme.of(context).inputDecorationTheme.border,
                      focusedBorder:
                          Theme.of(context).inputDecorationTheme.focusedBorder,
                      enabledBorder:
                          Theme.of(context).inputDecorationTheme.enabledBorder,
                    ),
                    validator: (value) => (value == null || value.isEmpty)
                        ? 'Please enter a name'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _selectedCategory,
                    dropdownColor: Theme.of(context).cardColor,
                    style: Theme.of(context).textTheme.bodyLarge,
                    decoration: InputDecoration(
                      labelText: 'Category',
                      labelStyle:
                          Theme.of(context).inputDecorationTheme.labelStyle,
                      prefixIcon: Icon(Icons.category,
                          color: Theme.of(context).iconTheme.color),
                      border: Theme.of(context).inputDecorationTheme.border,
                      focusedBorder:
                          Theme.of(context).inputDecorationTheme.focusedBorder,
                      enabledBorder:
                          Theme.of(context).inputDecorationTheme.enabledBorder,
                    ),
                    items: _availableCategories.map((String category) {
                      return DropdownMenuItem<String>(
                        value: category,
                        child: Text(category,
                            style:
                                Theme.of(context).dropdownMenuTheme.textStyle),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedCategory = newValue;
                      });
                    },
                    validator: (value) => (value == null || value.isEmpty)
                        ? 'Please select a category'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _addNewCategory,
                      icon: Icon(Icons.add_circle_outline,
                          color: Theme.of(context)
                              .textButtonTheme
                              .style!
                              .foregroundColor!
                              .resolve({})),
                      label: Text('Add New Category',
                          style: TextStyle(
                              color: Theme.of(context)
                                  .textButtonTheme
                                  .style!
                                  .foregroundColor!
                                  .resolve({}))),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _isPasswordObscured,
                    style: Theme.of(context).textTheme.bodyLarge,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      labelStyle:
                          Theme.of(context).inputDecorationTheme.labelStyle,
                      border: Theme.of(context).inputDecorationTheme.border,
                      focusedBorder:
                          Theme.of(context).inputDecorationTheme.focusedBorder,
                      enabledBorder:
                          Theme.of(context).inputDecorationTheme.enabledBorder,
                      prefixIcon: Icon(Icons.lock,
                          color: Theme.of(context).iconTheme.color),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            color: Theme.of(context).iconTheme.color,
                            icon: Icon(
                              _isPasswordObscured
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () {
                              setState(() {
                                _isPasswordObscured = !_isPasswordObscured;
                              });
                            },
                          ),
                          IconButton(
                            color: Theme.of(context).iconTheme.color,
                            icon: const Icon(Icons.copy),
                            onPressed: () =>
                                _copyToClipboard(_passwordController.text),
                          ),
                        ],
                      ),
                    ),
                    validator: _validatePassword,
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: _passwordStrength.index /
                        (PasswordStrength.values.length - 1),
                    backgroundColor: Theme.of(context)
                        .progressIndicatorTheme
                        .linearTrackColor,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _getStrengthColor(_passwordStrength),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _getStrengthText(_passwordStrength),
                      style: TextStyle(
                        color: _getStrengthColor(_passwordStrength),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _generateAndSetPassword,
                    icon: Icon(Icons.refresh,
                        color: Theme.of(context)
                            .elevatedButtonTheme
                            .style!
                            .foregroundColor!
                            .resolve({})),
                    label: Text('Generate Password',
                        style: TextStyle(
                            color: Theme.of(context)
                                .elevatedButtonTheme
                                .style!
                                .foregroundColor!
                                .resolve({}))),
                    style:
                        Theme.of(context).elevatedButtonTheme.style!.copyWith(
                              minimumSize: MaterialStateProperty.all(
                                  const Size.fromHeight(40)),
                              backgroundColor: MaterialStateProperty.all(
                                  Theme.of(context)
                                      .elevatedButtonTheme
                                      .style!
                                      .backgroundColor!
                                      .resolve({})),
                            ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () async {
                      if (_formKey.currentState!.validate()) {
                        final now = DateTime.now();
                        final item = Item(
                          id: widget.item?.id,
                          name: _nameController.text,
                          description: _passwordController.text,
                          category: _selectedCategory ?? 'Uncategorized',
                          createdAt: widget.item?.createdAt,
                          lastModified: now,
                        );

                        if (!isEditing) {
                          await DatabaseHelper.instance.createItem(item);
                        } else {
                          if (item.id != null) {
                            await DatabaseHelper.instance.updateItem(item);
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(
                                      'Error: Cannot update item without an ID.',
                                      style: Theme.of(context)
                                          .snackBarTheme
                                          .contentTextStyle)),
                            );
                          }
                        }
                        Navigator.pop(context, true);
                      }
                    },
                    style:
                        Theme.of(context).elevatedButtonTheme.style!.copyWith(
                              minimumSize: MaterialStateProperty.all(
                                  const Size.fromHeight(48)),
                              backgroundColor: MaterialStateProperty.all(
                                  Theme.of(context)
                                      .elevatedButtonTheme
                                      .style!
                                      .backgroundColor!
                                      .resolve({})),
                            ),
                    child: Text(isEditing ? 'Update' : 'Add',
                        style: TextStyle(
                            color: Theme.of(context)
                                .elevatedButtonTheme
                                .style!
                                .foregroundColor!
                                .resolve({}))),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

```

## lib/screens/home_screen.dart

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';

import '../db/database_helper.dart';
import '../models/item.dart';
import '../utils/password_utils.dart';
import '../utils/encryption_utils.dart';
import 'add_edit_screen.dart';
import 'settings_screen.dart'; // Import the new settings screen

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  Future<LinkedHashMap<String, List<Item>>> _groupedItemsFuture =
      Future.value(LinkedHashMap());
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  List<Item> _expiringPasswords = [];
  final int _expiryDaysThreshold = 90;

  @override
  void initState() {
    super.initState();
    _refreshItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<LinkedHashMap<String, List<Item>>> _fetchAndGroupItems() async {
    final allItems = await DatabaseHelper.instance.readAllItems();

    _expiringPasswords = allItems.where((item) {
      final difference = DateTime.now().difference(item.lastModified);
      return difference.inDays >= _expiryDaysThreshold;
    }).toList()
      ..sort((a, b) => a.lastModified.compareTo(b.lastModified));

    final filteredItems = _searchQuery.isEmpty
        ? allItems
        : allItems
            .where((item) =>
                item.name.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    final LinkedHashMap<String, List<Item>> groupedItems = LinkedHashMap();
    for (var item in filteredItems) {
      final category =
          item.category.isNotEmpty ? item.category : 'Uncategorized';
      if (!groupedItems.containsKey(category)) {
        groupedItems[category] = [];
      }
      groupedItems[category]!.add(item);
    }

    final sortedKeys = groupedItems.keys.toList();
    sortedKeys.sort((a, b) {
      if (a == 'Uncategorized') return -1; // Keep Uncategorized at top
      if (b == 'Uncategorized') return 1;
      return a.compareTo(b);
    });

    final LinkedHashMap<String, List<Item>> sortedGroupedItems =
        LinkedHashMap();
    for (var key in sortedKeys) {
      sortedGroupedItems[key] = groupedItems[key]!;
    }

    return sortedGroupedItems;
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
      _groupedItemsFuture = _fetchAndGroupItems();
    });
  }

  void _refreshItems() {
    setState(() {
      _groupedItemsFuture = _fetchAndGroupItems();
    });
  }

  Widget _buildExpiryReminderSection() {
    if (_expiringPasswords.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning, color: Theme.of(context).indicatorColor),
              SizedBox(width: 8),
              Text(
                'Passwords Older Than $_expiryDaysThreshold Days',
                style: TextStyle(
                  color: Theme.of(context).indicatorColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._expiringPasswords.map((item) => _ExpiryPasswordCard(
                item: item,
                onUpdate: _refreshItems,
              )),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  // --- Export/Import Logic ---

  Future<String?> _showMasterPasswordDialog(
      String title, String hintText) async {
    TextEditingController passwordController = TextEditingController();
    bool obscureText = true;

    return await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
          title:
              Text(title, style: Theme.of(context).dialogTheme.titleTextStyle),
          content: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return TextField(
                controller: passwordController,
                obscureText: obscureText,
                style: Theme.of(context).textTheme.bodyMedium,
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: Theme.of(context).inputDecorationTheme.hintStyle,
                  focusedBorder:
                      Theme.of(context).inputDecorationTheme.focusedBorder,
                  enabledBorder:
                      Theme.of(context).inputDecorationTheme.enabledBorder,
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureText ? Icons.visibility_off : Icons.visibility,
                      color: Theme.of(context).iconTheme.color,
                    ),
                    onPressed: () {
                      setState(() {
                        obscureText = !obscureText;
                      });
                    },
                  ),
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: Text('Cancel',
                  style: TextStyle(
                      color: Theme.of(context)
                          .textButtonTheme
                          .style!
                          .foregroundColor!
                          .resolve({}))),
            ),
            TextButton(
              onPressed: () {
                if (passwordController.text.isNotEmpty) {
                  Navigator.pop(context, passwordController.text);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Password cannot be empty',
                            style: Theme.of(context)
                                .snackBarTheme
                                .contentTextStyle)),
                  );
                }
              },
              child: Text('Confirm',
                  style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge!.color)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _exportPasswords() async {
    final String? masterPassword = await _showMasterPasswordDialog(
      'Export Passwords',
      'Enter a master password for encryption',
    );

    if (masterPassword == null || masterPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Export cancelled or no password provided',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Exporting passwords...',
              style: Theme.of(context).snackBarTheme.contentTextStyle)),
    );

    try {
      final allItems = await DatabaseHelper.instance.readAllItems();
      final List<Map<String, dynamic>> itemsJson =
          allItems.map((item) => item.toJson()).toList();
      final String plainText = jsonEncode(itemsJson);

      final Map<String, String> encryptedData =
          EncryptionUtils.encryptData(plainText, masterPassword);

      final String encryptedString = encryptedData['encryptedText']!;
      final String salt = encryptedData['salt']!;
      final String iv = encryptedData['iv']!;

      final Map<String, String> exportContent = {
        'salt': salt,
        'iv': iv,
        'data': encryptedString,
      };

      final String exportJson = jsonEncode(exportContent);

      final Uint8List exportBytes = Uint8List.fromList(utf8.encode(exportJson));

      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Encrypted Passwords File',
        fileName:
            'passwords_backup_${DateTime.now().millisecondsSinceEpoch}.epm',
        type: FileType.custom,
        allowedExtensions: ['epm'],
        bytes: exportBytes,
      );

      if (outputPath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Passwords exported to $outputPath',
                  style: Theme.of(context).snackBarTheme.contentTextStyle)),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Export destination not selected.',
                  style: Theme.of(context).snackBarTheme.contentTextStyle)),
        );
      }
    } catch (e) {
      print("Export error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Failed to export passwords: $e',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    }
  }

  Future<void> _importPasswords() async {
    final String? masterPassword = await _showMasterPasswordDialog(
      'Import Passwords',
      'Enter the master password used for encryption',
    );

    if (masterPassword == null || masterPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Import cancelled or no password provided',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
      return;
    }

    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['epm'],
    );

    if (result != null && result.files.single.path != null) {
      File file = File(result.files.single.path!);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Importing passwords...',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );

      try {
        final String fileContent = await file.readAsString();
        final Map<String, dynamic> importContent = jsonDecode(fileContent);

        final String salt = importContent['salt'];
        final String iv = importContent['iv'];
        final String encryptedString = importContent['data'];

        final String? decryptedText = EncryptionUtils.decryptData(
            encryptedString, masterPassword, salt, iv);

        if (decryptedText == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Incorrect master password or corrupted file.',
                    style: Theme.of(context).snackBarTheme.contentTextStyle)),
          );
          return;
        }

        final List<dynamic> itemsData = jsonDecode(decryptedText);
        final List<Item> importedItems =
            itemsData.map((json) => Item.fromJson(json)).toList();

        final bool? shouldClear = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
            title: Text('Import Options',
                style: Theme.of(context).dialogTheme.titleTextStyle),
            content: Text(
              'Do you want to clear all existing passwords before importing?',
              style: Theme.of(context).dialogTheme.contentTextStyle,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Merge (Keep existing)',
                    style: TextStyle(
                        color: Theme.of(context)
                            .textButtonTheme
                            .style!
                            .foregroundColor!
                            .resolve({}))),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Clear and Import',
                    style: TextStyle(
                        color: Colors
                            .red)), // This one is fine as it's a fixed color
              ),
            ],
          ),
        );

        if (shouldClear == true) {
          final allExistingItems = await DatabaseHelper.instance.readAllItems();
          for (var item in allExistingItems) {
            if (item.id != null) {
              await DatabaseHelper.instance.deleteItem(item.id!);
            }
          }
        }

        int addedCount = 0;
        int updatedCount = 0;

        for (var importedItem in importedItems) {
          final existingItemsWithName =
              (await DatabaseHelper.instance.readAllItems())
                  .where((item) =>
                      item.name == importedItem.name &&
                      item.category == importedItem.category)
                  .toList();

          if (existingItemsWithName.isNotEmpty) {
            final existingItem = existingItemsWithName.first;
            await DatabaseHelper.instance
                .updateItem(importedItem.copy(id: existingItem.id));
            updatedCount++;
          } else {
            await DatabaseHelper.instance.createItem(importedItem);
            addedCount++;
          }
        }

        _refreshItems();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Import successful! Added: $addedCount, Updated: $updatedCount',
                style: Theme.of(context).snackBarTheme.contentTextStyle),
          ),
        );
      } catch (e) {
        print("Import error: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to import passwords: $e',
                  style: Theme.of(context).snackBarTheme.contentTextStyle)),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('No file selected.',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Password Manager',
          style:
              TextStyle(color: Theme.of(context).appBarTheme.foregroundColor),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        actions: [
          IconButton(
            icon:
                Icon(Icons.settings, color: Theme.of(context).iconTheme.color),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'export') {
                _exportPasswords();
              } else if (value == 'import') {
                _importPasswords();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'export',
                child: Text('Export Passwords (Encrypted)',
                    style: Theme.of(context).textTheme.bodyLarge),
              ),
              PopupMenuItem<String>(
                value: 'import',
                child: Text('Import Passwords (Encrypted)',
                    style: Theme.of(context).textTheme.bodyLarge),
              ),
            ],
            icon:
                Icon(Icons.more_vert, color: Theme.of(context).iconTheme.color),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight + 10),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: InputDecoration(
                hintText: 'Search by name...',
                hintStyle: Theme.of(context).inputDecorationTheme.hintStyle,
                prefixIcon: Icon(Icons.search,
                    color: Theme.of(context).iconTheme.color),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear,
                            color: Theme.of(context).iconTheme.color),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Theme.of(context).cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.0),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.8),
                  borderSide: BorderSide(
                      color: Theme.of(context).primaryColor, width: 2),
                ),
              ),
            ),
          ),
        ),
      ),
      body: FutureBuilder<LinkedHashMap<String, List<Item>>>(
        future: _groupedItemsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
                child: CircularProgressIndicator(
                    color: Theme.of(context).indicatorColor));
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(fontSize: 18, color: Colors.red),
              ),
            );
          }

          final groupedItems = snapshot.data!;

          final List<Widget> listWidgets = [];

          listWidgets.add(_buildExpiryReminderSection());

          if (groupedItems.isEmpty && _expiringPasswords.isEmpty) {
            return Center(
              child: Text(
                _searchQuery.isEmpty
                    ? 'No items found. Click + to add one!'
                    : 'No results found for "${_searchQuery}"',
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            );
          }

          groupedItems.forEach((category, items) {
            if (items.isNotEmpty) {
              listWidgets.add(
                Padding(
                  padding: const EdgeInsets.only(
                      top: 16.0, left: 16.0, right: 16.0, bottom: 8.0),
                  child: Text(
                    category,
                    style: TextStyle(
                      color: Theme.of(context).textTheme.titleMedium!.color,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
              for (var item in items) {
                listWidgets.add(
                  _ItemCard(
                    item: item,
                    onEdit: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AddEditScreen(item: item),
                        ),
                      );
                      if (result == true) {
                        _refreshItems();
                      }
                    },
                    onDelete: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          backgroundColor:
                              Theme.of(context).dialogTheme.backgroundColor,
                          title: Text(
                            'Delete Item',
                            style: Theme.of(context).dialogTheme.titleTextStyle,
                          ),
                          content: Text(
                            'Are you sure you want to delete this item?',
                            style:
                                Theme.of(context).dialogTheme.contentTextStyle,
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: Text('Cancel',
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .textButtonTheme
                                          .style!
                                          .foregroundColor!
                                          .resolve({}))),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: Text('Delete',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );

                      if (confirmed == true) {
                        if (item.id != null) {
                          await DatabaseHelper.instance.deleteItem(item.id!);
                          _refreshItems();
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text(
                                    'Error: Cannot delete item without an ID.',
                                    style: Theme.of(context)
                                        .snackBarTheme
                                        .contentTextStyle)),
                          );
                        }
                      }
                    },
                  ),
                );
              }
            }
          });

          return ListView(
            children: listWidgets,
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor:
            Theme.of(context).floatingActionButtonTheme.backgroundColor,
        foregroundColor:
            Theme.of(context).floatingActionButtonTheme.foregroundColor,
        child: const Icon(Icons.add),
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AddEditScreen()),
          );
          if (result == true) {
            _refreshItems();
          }
        },
      ),
    );
  }
}

class _ItemCard extends StatefulWidget {
  final Item item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ItemCard({
    Key? key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  }) : super(key: key);

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  void _copyToClipboard(String text) {
    if (text.isNotEmpty) {
      Clipboard.setData(
        ClipboardData(text: text),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Password copied to clipboard!',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('No password to copy!',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).cardColor,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        title: Text(
          widget.item.name,
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).textTheme.titleMedium!.color),
        ),
        subtitle: Text(
          PasswordUtils.censorPassword(widget.item.description),
          style: Theme.of(context).textTheme.bodyMedium,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(Icons.copy, color: Theme.of(context).iconTheme.color),
              onPressed: () => _copyToClipboard(widget.item.description),
            ),
            IconButton(
              icon: Icon(Icons.edit,
                  color: Theme.of(context)
                      .textButtonTheme
                      .style!
                      .foregroundColor!
                      .resolve({})),
              onPressed: widget.onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: widget.onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpiryPasswordCard extends StatelessWidget {
  final Item item;
  final VoidCallback onUpdate;

  const _ExpiryPasswordCard({
    Key? key,
    required this.item,
    required this.onUpdate,
  }) : super(key: key);

  void _copyToClipboard(BuildContext context, String text) {
    if (text.isNotEmpty) {
      Clipboard.setData(
        ClipboardData(text: text),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Password copied to clipboard!',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('No password to copy!',
                style: Theme.of(context).snackBarTheme.contentTextStyle)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final daysOld = DateTime.now().difference(item.lastModified).inDays;
    return Card(
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.red[900]!.withOpacity(0.4)
          : Colors.red[100],
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).indicatorColor, width: 1),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        title: Text(
          item.name,
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).textTheme.titleMedium!.color),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Last updated: ${daysOld} days ago',
              style: TextStyle(
                  fontSize: 14, color: Theme.of(context).indicatorColor),
            ),
            const SizedBox(height: 4),
            Text(
              PasswordUtils.censorPassword(item.description),
              style: Theme.of(context).textTheme.bodyMedium,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(Icons.copy, color: Theme.of(context).iconTheme.color),
              onPressed: () => _copyToClipboard(context, item.description),
            ),
            IconButton(
              icon: Icon(Icons.refresh,
                  color: Theme.of(context)
                      .textButtonTheme
                      .style!
                      .foregroundColor!
                      .resolve({})),
              tooltip: 'Update Password',
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddEditScreen(item: item),
                  ),
                );
                if (result == true) {
                  onUpdate();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

```

## lib/screens/settings_screen.dart

```dart
// lib/screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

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
          // You can add more settings here in the future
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

```

## lib/utils/encryption_utils.dart

```dart
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math'; // For Random.secure()

import 'package:encrypt/encrypt.dart';
// If you were to use Pointy Castle for secure PBKDF2, you'd import:
// import 'package:pointycastle/api.dart';
// import 'package:pointycastle/macs/hmac.dart';
// import 'package:pointycastle/digests/sha256.dart';
// import 'package:pointycastle/key_derivators/pbkdf2.dart';
// import 'package:pointycastle/src/platform_check/platform_check.dart';

class EncryptionUtils {
  // The Encrypter needs to be created *with* the key.
  // We'll create it inside the encrypt/decrypt methods after key derivation.

  /// Generates a cryptographically secure random 16-byte IV for each encryption operation.
  static IV _generateIV() {
    final secureRandom = Random.secure();
    final Uint8List ivBytes = Uint8List(16); // 16 bytes for AES CBC
    for (int i = 0; i < 16; i++) {
      ivBytes[i] = secureRandom.nextInt(256); // Generate random byte
    }
    return IV(ivBytes);
  }

  /// Generates a cryptographically secure random 16-byte salt for key derivation.
  static Uint8List _generateSalt() {
    final secureRandom = Random.secure();
    final Uint8List saltBytes = Uint8List(16); // 16-byte salt
    for (int i = 0; i < 16; i++) {
      saltBytes[i] = secureRandom.nextInt(256); // Generate random byte
    }
    return saltBytes;
  }

  /// Derives a 32-byte (256-bit) key from a user-provided password using PBKDF2.
  ///
  /// **IMPORTANT: This is a simplified derivation for demonstration only.**
  /// **DO NOT USE IN PRODUCTION WITHOUT A ROBUST PBKDF2 IMPLEMENTATION.**
  /// For proper PBKDF2 key derivation, you would typically use `pointycastle`.
  /// The `encrypt` package expects you to provide the derived key bytes.
  static Key _deriveKey(String password, Uint8List salt, int iterations) {
    // This part is the critical security warning.
    // A proper PBKDF2 implementation would look something like this (using pointycastle):
    /*
    var pbkdf2 = PBKDF2KeyDerivator(Hmac(SHA256Digest(), 64)); // 64-byte block size for HMAC-SHA256
    pbkdf2.init(Pbkdf2Parameters(salt, iterations, 32)); // 32 bytes (256 bits) for AES key
    final derivedKeyBytes = pbkdf2.process(Uint8List.fromList(utf8.encode(password)));
    return Key(derivedKeyBytes);
    */

    // For the current demonstration using `encrypt` without `pointycastle` directly:
    // We'll hash the password and pad/truncate to 32 bytes.
    // This is still NOT secure for production.
    final List<int> passwordBytes = utf8.encode(password);
    final List<int> saltBytesList = salt.toList();

    // Simple, non-cryptographic "derivation" for example:
    // Combine password and salt, then hash (e.g., using a simple string hash or fixed bytes)
    // A real PBKDF2 generates a unique key for each password+salt combination.
    String combined = password + base64Encode(salt);
    String keyMaterial =
        (combined * (32 ~/ combined.length + 1)).substring(0, 32);
    return Key.fromUtf8(keyMaterial);
  }

  /// Encrypts data using a master password.
  ///
  /// Returns a map containing the encrypted string, salt, and IV for storage.
  static Map<String, String> encryptData(
      String plainText, String masterPassword) {
    final Uint8List salt = _generateSalt(); // Generate unique salt
    final Key key = _deriveKey(masterPassword, salt, 10000); // Derive key
    final IV iv = _generateIV(); // Generate unique IV

    // Create a new Encrypter instance for each operation with the derived key
    final Encrypter encrypter = Encrypter(
      AES(
        key, // Use the derived key here
        mode: AESMode.cbc,
      ),
    );

    final Encrypted encrypted =
        encrypter.encrypt(plainText, iv: iv); // No 'key' parameter here

    return {
      'encryptedText': encrypted.base64,
      'salt': base64Encode(salt), // Store salt as base64
      'iv': iv.base64, // Store IV as base64
    };
  }

  /// Decrypts data using a master password, salt, and IV.
  static String? decryptData(String encryptedBase64, String masterPassword,
      String saltBase64, String ivBase64) {
    try {
      final Key key = _deriveKey(masterPassword, base64Decode(saltBase64),
          10000); // Derive key with same parameters
      final IV iv = IV.fromBase64(ivBase64);
      final Encrypted encrypted = Encrypted.fromBase64(encryptedBase64);

      // Create a new Encrypter instance for decryption
      final Encrypter encrypter = Encrypter(
        AES(
          key, // Use the derived key here
          mode: AESMode.cbc,
        ),
      );

      return encrypter.decrypt(encrypted, iv: iv); // No 'key' parameter here
    } catch (e) {
      print("Decryption error: $e");
      return null;
    }
  }
}

```

## lib/utils/password_utils.dart

```dart
import 'dart:math';

class PasswordUtils {
  static String generatePassword({int length = 12}) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!@#\$%^&*()';
    final random = Random();
    return String.fromCharCodes(
      Iterable.generate(
        length,
        (_) => chars.codeUnitAt(random.nextInt(chars.length)),
      ),
    );
  }

  static String censorPassword(String password) {
    if (password.isEmpty) return '';
    // Mask most of the password, showing only the first two and last two characters
    if (password.length <= 4) return '*' * password.length; // Or '****'
    return password.substring(0, 2) +
        '*' * (password.length - 4) +
        password.substring(password.length - 2);
  }
}

```

