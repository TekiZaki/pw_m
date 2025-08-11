import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart'; // Import provider

import '../db/database_helper.dart';
import '../models/item.dart';
import '../utils/password_utils.dart';
import '../providers/password_settings_provider.dart'; // Import password settings provider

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
    final passwordSettings =
        Provider.of<PasswordSettingsProvider>(context, listen: false);

    final generatedPassword = PasswordUtils.generatePassword(
      length: passwordSettings.passwordLength,
      includeUppercase: passwordSettings.includeUppercase,
      includeLowercase: passwordSettings.includeLowercase,
      includeNumbers: passwordSettings.includeNumbers,
      includeSymbols: passwordSettings.includeSymbols,
    );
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
    // Only show warning if it's explicitly weak, allow medium+ to pass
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
                  // This was the missing '[' for the Column's children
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
                      label: Text(
                          'Add New Category', // Corrected: 'label' is a named parameter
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
                ], // This was the missing ']'
              ),
            ),
          ),
        ),
      ),
    );
  }
}
