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
