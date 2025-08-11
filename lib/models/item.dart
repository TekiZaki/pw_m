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
