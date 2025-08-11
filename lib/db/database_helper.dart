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
