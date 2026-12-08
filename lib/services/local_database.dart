import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/cart_item_model.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/user_model.dart';

/// Standalone local SQLite database for products, categories, users/sessions,
/// cart items, enquiries, cart activity, and app settings.
///
/// Uses `sqflite` natively on Android, iOS, and macOS, with automatic one-time
/// migration from any legacy SharedPreferences data and a seamless fallback for
/// Web/headless unit tests where native SQLite is unavailable.
class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  static const int _version = 2;
  static const String _dbName = 'varso_catalog.db';

  // Legacy / Web-fallback keys
  static const String _catalogKey = 'jewwl_catalog_v1';
  static const String _usersKey = 'jewwl_registered_users';
  static const String _defaultDurationKey = 'jewwl_default_session_hours';
  static const String _cartKey = 'jewwl_cart_items';
  static const String _enquiriesKey = 'jewwl_enquiries';
  static const String _activityKey = 'jewwl_cart_activity';

  Database? _db;
  Future<void>? _initializing;
  bool _usePrefsFallback = false;

  bool get isUsingSqlite => _db != null && !_usePrefsFallback;

  @visibleForTesting
  void resetForTest() {
    _db = null;
    _initializing = null;
    _usePrefsFallback = false;
  }

  Future<void> init() => _initializing ??= _init();

  Future<void> _init() async {
    if (kIsWeb) {
      _usePrefsFallback = true;
      return;
    }
    try {
      final dbDir = await getDatabasesPath();
      final dbPath = p.join(dbDir, _dbName);
      _db = await openDatabase(
        dbPath,
        version: _version,
        onCreate: (db, version) async {
          await _createTables(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            final cols = await db.rawQuery('PRAGMA table_info(cart_items)');
            final hasUserPhone = cols.any((c) => c['name'] == 'userPhone');
            if (!hasUserPhone) {
              await db.execute(
                "ALTER TABLE cart_items ADD COLUMN userPhone TEXT NOT NULL DEFAULT ''",
              );
            }
          }
        },
      );
      await _migrateLegacyPrefsIfNeeded(_db!);
    } on MissingPluginException {
      // Headless widget/unit tests run without platform SQLite plugin.
      _usePrefsFallback = true;
    } catch (e) {
      debugPrint('SQLite init fallback: $e');
      _usePrefsFallback = true;
    }
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT,
        imageUrl TEXT NOT NULL,
        sortOrder INTEGER NOT NULL DEFAULT 0,
        isActive INTEGER NOT NULL DEFAULT 1,
        createdAt TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE products (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        designCode TEXT NOT NULL,
        description TEXT NOT NULL,
        categoryId TEXT NOT NULL,
        subcategoryId TEXT,
        categoryName TEXT NOT NULL,
        subcategoryName TEXT,
        imageUrls TEXT NOT NULL,
        variations TEXT NOT NULL,
        weight TEXT,
        material TEXT,
        purity TEXT,
        isAvailable INTEGER NOT NULL DEFAULT 1,
        isFeatured INTEGER NOT NULL DEFAULT 0,
        isNewArrival INTEGER NOT NULL DEFAULT 0,
        sortOrder INTEGER NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL,
        updatedAt TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE users (
        uid TEXT PRIMARY KEY,
        phone TEXT UNIQUE NOT NULL,
        firstName TEXT NOT NULL,
        lastName TEXT NOT NULL,
        address TEXT,
        businessName TEXT,
        email TEXT,
        gstNumber TEXT,
        city TEXT,
        state TEXT,
        isApproved INTEGER NOT NULL DEFAULT 1,
        isAdmin INTEGER NOT NULL DEFAULT 0,
        isActive INTEGER NOT NULL DEFAULT 1,
        sessionDurationHours INTEGER NOT NULL DEFAULT 24,
        createdAt TEXT NOT NULL,
        lastLogin TEXT,
        sessionStart TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE cart_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userPhone TEXT NOT NULL DEFAULT '',
        productId TEXT NOT NULL,
        productName TEXT NOT NULL,
        designCode TEXT NOT NULL,
        imageUrl TEXT NOT NULL,
        categoryName TEXT NOT NULL,
        variationName TEXT,
        quantity INTEGER NOT NULL DEFAULT 1,
        notes TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE enquiries (
        id TEXT PRIMARY KEY,
        userName TEXT NOT NULL,
        userPhone TEXT NOT NULL,
        businessName TEXT NOT NULL,
        timeline TEXT NOT NULL,
        notes TEXT NOT NULL,
        items TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        status TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE cart_activity (
        id TEXT PRIMARY KEY,
        userPhone TEXT NOT NULL,
        userName TEXT NOT NULL,
        productId TEXT NOT NULL,
        productName TEXT NOT NULL,
        designCode TEXT NOT NULL,
        categoryName TEXT NOT NULL,
        action TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        timestamp TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _migrateLegacyPrefsIfNeeded(Database db) async {
    final existing = await db.rawQuery('SELECT COUNT(*) AS cnt FROM products');
    final productCount = Sqflite.firstIntValue(existing) ?? 0;
    final prefs = await SharedPreferences.getInstance();

    if (productCount == 0) {
      final rawCatalog = prefs.getString(_catalogKey);
      if (rawCatalog != null) {
        try {
          final data = jsonDecode(rawCatalog) as Map<String, dynamic>;
          final products = (data['products'] as List? ?? const [])
              .map((e) => ProductModel.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList();
          final categories = (data['categories'] as List? ?? const [])
              .map((e) => CategoryModel.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList();
          await saveCatalog(products, categories);
        } catch (e) {
          debugPrint('Legacy catalog migration skipped: $e');
        }
      }
    }

    final userRows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM users');
    if ((Sqflite.firstIntValue(userRows) ?? 0) == 0) {
      final rawUsers = prefs.getString(_usersKey);
      if (rawUsers != null) {
        try {
          final list = (jsonDecode(rawUsers) as List)
              .map((e) => UserModel.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList();
          for (final u in list) {
            await upsertUser(u);
          }
        } catch (e) {
          debugPrint('Legacy user migration skipped: $e');
        }
      }
    }

    final savedDuration = prefs.getInt(_defaultDurationKey);
    if (savedDuration != null) {
      await setSetting('default_session_hours', savedDuration.toString());
    }

    final cartRows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM cart_items');
    if ((Sqflite.firstIntValue(cartRows) ?? 0) == 0) {
      final rawCart = prefs.getString(_cartKey);
      if (rawCart != null) {
        try {
          final items = (jsonDecode(rawCart) as List)
              .map((e) => CartItemModel.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList();
          await saveCartItems(items);
        } catch (e) {
          debugPrint('Legacy cart migration skipped: $e');
        }
      }
    }

    final enqRows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM enquiries');
    if ((Sqflite.firstIntValue(enqRows) ?? 0) == 0) {
      final rawEnq = prefs.getString(_enquiriesKey);
      if (rawEnq != null) {
        try {
          final list = List<Map<String, dynamic>>.from(
            (jsonDecode(rawEnq) as List).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          for (final item in list) {
            await insertEnquiry(item);
          }
        } catch (e) {
          debugPrint('Legacy enquiry migration skipped: $e');
        }
      }
    }

    final actRows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM cart_activity');
    if ((Sqflite.firstIntValue(actRows) ?? 0) == 0) {
      final rawAct = prefs.getString(_activityKey);
      if (rawAct != null) {
        try {
          final list = List<Map<String, dynamic>>.from(
            (jsonDecode(rawAct) as List).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          for (final item in list) {
            await insertCartActivity(item);
          }
        } catch (e) {
          debugPrint('Legacy activity migration skipped: $e');
        }
      }
    }
  }

  // ─── Catalog (Products & Categories) ─────────────────────────────────────

  Future<({List<ProductModel> products, List<CategoryModel> categories})?> loadCatalog() async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_catalogKey);
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return (
        products: (data['products'] as List)
            .map((e) => ProductModel.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        categories: (data['categories'] as List)
            .map((e) => CategoryModel.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
    }

    final db = _db!;
    final pRows = await db.query('products', orderBy: 'sortOrder ASC, createdAt DESC');
    final cRows = await db.query('categories', orderBy: 'sortOrder ASC');
    if (pRows.isEmpty && cRows.isEmpty) return null;
    return (
      products: pRows.map(_productFromRow).toList(),
      categories: cRows.map(_categoryFromRow).toList(),
    );
  }

  Future<bool> saveCatalog(
      List<ProductModel> products, List<CategoryModel> categories) async {
    await init();
    if (_usePrefsFallback) {
      try {
        final prefs = await SharedPreferences.getInstance();
        return await prefs.setString(
          _catalogKey,
          jsonEncode({
            'products': products.map((p) => p.toMap()).toList(),
            'categories': categories.map((c) => c.toMap()).toList(),
          }),
        );
      } catch (e) {
        debugPrint('Fallback catalog save error: $e');
        return false;
      }
    }

    try {
      final db = _db!;
      await db.transaction((txn) async {
        await txn.delete('products');
        await txn.delete('categories');
        for (final c in categories) {
          await txn.insert('categories', _categoryToRow(c),
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (var i = 0; i < products.length; i++) {
          final p = products[i];
          await txn.insert('products', _productToRow(p, orderHint: i),
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
      return true;
    } catch (e) {
      debugPrint('SQLite catalog save error: $e');
      return false;
    }
  }

  // ─── Users & Settings ────────────────────────────────────────────────────

  Future<List<UserModel>> loadUsers() async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_usersKey);
      if (data == null) return [];
      final List<dynamic> list = jsonDecode(data);
      return list
          .map((e) => UserModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final rows = await _db!.query('users', orderBy: 'createdAt ASC');
    return rows.map(_userFromRow).toList();
  }

  Future<void> upsertUser(UserModel user) async {
    await init();
    if (_usePrefsFallback) {
      final users = await loadUsers();
      final idx = users.indexWhere((u) => u.phone == user.phone || u.uid == user.uid);
      if (idx == -1) {
        users.add(user);
      } else {
        users[idx] = user;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_usersKey, jsonEncode(users.map((u) => u.toMap()).toList()));
      return;
    }
    await _db!.insert('users', _userToRow(user),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearUsers() async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_usersKey);
      return;
    }
    await _db!.delete('users');
  }

  Future<String?> getSetting(String key) async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      if (key == 'default_session_hours') {
        final v = prefs.getInt(_defaultDurationKey);
        return v?.toString();
      }
      return prefs.getString('setting_$key');
    }
    final rows = await _db!.query('settings', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      if (key == 'default_session_hours') {
        await prefs.setInt(_defaultDurationKey, int.tryParse(value) ?? 24);
      } else {
        await prefs.setString('setting_$key', value);
      }
      return;
    }
    await _db!.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeSetting(String key) async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      if (key == 'default_session_hours') {
        await prefs.remove(_defaultDurationKey);
      } else {
        await prefs.remove('setting_$key');
      }
      return;
    }
    await _db!.delete('settings', where: 'key = ?', whereArgs: [key]);
  }

  // ─── Cart Items ──────────────────────────────────────────────────────────

  static String _prefsCartKey(String userPhone) {
    final normalized = userPhone.trim();
    return normalized.isEmpty ? _cartKey : '${_cartKey}_$normalized';
  }

  Future<List<CartItemModel>> loadCartItems({String userPhone = ''}) async {
    await init();
    final owner = userPhone.trim();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_prefsCartKey(owner));
      if (data == null) return [];
      final List<dynamic> list = jsonDecode(data);
      return list
          .map((e) => CartItemModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final rows = await _db!.query(
      'cart_items',
      where: 'userPhone = ?',
      whereArgs: [owner],
      orderBy: 'id ASC',
    );
    return rows.map((r) => CartItemModel.fromMap(r)).toList();
  }

  Future<void> saveCartItems(List<CartItemModel> items, {String userPhone = ''}) async {
    await init();
    final owner = userPhone.trim();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsCartKey(owner),
        jsonEncode(items.map((i) => i.toMap()).toList()),
      );
      return;
    }
    await _db!.transaction((txn) async {
      await txn.delete('cart_items', where: 'userPhone = ?', whereArgs: [owner]);
      for (final item in items) {
        final row = Map<String, dynamic>.from(item.toMap());
        row['userPhone'] = owner;
        await txn.insert('cart_items', row);
      }
    });
  }

  // ─── Enquiries ───────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> loadEnquiries() async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_enquiriesKey);
      if (data == null) return [];
      return (jsonDecode(data) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    final rows = await _db!.query('enquiries', orderBy: 'createdAt DESC');
    return rows.map((r) {
      final copy = Map<String, dynamic>.from(r);
      copy['items'] = jsonDecode(r['items'] as String? ?? '[]');
      return copy;
    }).toList();
  }

  Future<void> insertEnquiry(Map<String, dynamic> enquiry) async {
    await init();
    if (_usePrefsFallback) {
      final existing = await loadEnquiries();
      existing.removeWhere((e) => e['id'] == enquiry['id']);
      existing.insert(0, enquiry);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_enquiriesKey, jsonEncode(existing));
      return;
    }
    final row = Map<String, dynamic>.from(enquiry);
    row['items'] = jsonEncode(enquiry['items'] ?? const []);
    await _db!.insert('enquiries', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateEnquiryStatus(String id, String status) async {
    await init();
    if (_usePrefsFallback) {
      final existing = await loadEnquiries();
      final idx = existing.indexWhere((e) => e['id'] == id);
      if (idx != -1) {
        existing[idx]['status'] = status;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_enquiriesKey, jsonEncode(existing));
      }
      return;
    }
    await _db!.update(
      'enquiries',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ─── Cart Activity ───────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> loadCartActivities() async {
    await init();
    if (_usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString(_activityKey);
      if (data == null) return [];
      return (jsonDecode(data) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    final rows = await _db!.query(
      'cart_activity',
      orderBy: 'timestamp DESC',
      limit: 500,
    );
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<void> insertCartActivity(Map<String, dynamic> activity) async {
    await init();
    if (_usePrefsFallback) {
      final existing = await loadCartActivities();
      existing.insert(0, activity);
      if (existing.length > 500) {
        existing.removeRange(500, existing.length);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activityKey, jsonEncode(existing));
      return;
    }
    await _db!.insert('cart_activity', activity,
        conflictAlgorithm: ConflictAlgorithm.replace);
    await _db!.execute('''
      DELETE FROM cart_activity
      WHERE id NOT IN (
        SELECT id FROM cart_activity ORDER BY timestamp DESC LIMIT 500
      )
    ''');
  }

  // ─── Row Mappers ─────────────────────────────────────────────────────────

  Map<String, dynamic> _productToRow(ProductModel p, {int orderHint = 0}) => {
        'id': p.id,
        'name': p.name,
        'designCode': p.designCode,
        'description': p.description,
        'categoryId': p.categoryId,
        'subcategoryId': p.subcategoryId,
        'categoryName': p.categoryName,
        'subcategoryName': p.subcategoryName,
        'imageUrls': jsonEncode(p.imageUrls),
        'variations': jsonEncode(p.variations.map((v) => v.toMap()).toList()),
        'weight': p.weight,
        'material': p.material,
        'purity': p.purity,
        'isAvailable': p.isAvailable ? 1 : 0,
        'isFeatured': p.isFeatured ? 1 : 0,
        'isNewArrival': p.isNewArrival ? 1 : 0,
        'sortOrder': p.sortOrder != 0 ? p.sortOrder : orderHint,
        'createdAt': p.createdAt.toIso8601String(),
        'updatedAt': p.updatedAt?.toIso8601String(),
      };

  ProductModel _productFromRow(Map<String, dynamic> r) => ProductModel(
        id: r['id'] as String? ?? '',
        name: r['name'] as String? ?? '',
        designCode: r['designCode'] as String? ?? '',
        description: r['description'] as String? ?? '',
        categoryId: r['categoryId'] as String? ?? '',
        subcategoryId: r['subcategoryId'] as String?,
        categoryName: r['categoryName'] as String? ?? '',
        subcategoryName: r['subcategoryName'] as String?,
        imageUrls: List<String>.from(
            jsonDecode(r['imageUrls'] as String? ?? '[]') as List),
        variations: (jsonDecode(r['variations'] as String? ?? '[]') as List)
            .map((v) => ProductVariation.fromMap(Map<String, dynamic>.from(v as Map)))
            .toList(),
        weight: r['weight'] as String?,
        material: r['material'] as String?,
        purity: r['purity'] as String?,
        isAvailable: (r['isAvailable'] as int? ?? 1) == 1,
        isFeatured: (r['isFeatured'] as int? ?? 0) == 1,
        isNewArrival: (r['isNewArrival'] as int? ?? 0) == 1,
        sortOrder: r['sortOrder'] as int? ?? 0,
        createdAt:
            DateTime.tryParse(r['createdAt'] as String? ?? '') ?? DateTime.now(),
        updatedAt: r['updatedAt'] != null
            ? DateTime.tryParse(r['updatedAt'] as String)
            : null,
      );

  Map<String, dynamic> _categoryToRow(CategoryModel c) => {
        'id': c.id,
        'name': c.name,
        'description': c.description,
        'imageUrl': c.imageUrl,
        'sortOrder': c.sortOrder,
        'isActive': c.isActive ? 1 : 0,
        'createdAt': c.createdAt.toIso8601String(),
      };

  CategoryModel _categoryFromRow(Map<String, dynamic> r) => CategoryModel(
        id: r['id'] as String? ?? '',
        name: r['name'] as String? ?? '',
        description: r['description'] as String?,
        imageUrl: r['imageUrl'] as String? ?? '',
        sortOrder: r['sortOrder'] as int? ?? 0,
        isActive: (r['isActive'] as int? ?? 1) == 1,
        createdAt:
            DateTime.tryParse(r['createdAt'] as String? ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> _userToRow(UserModel u) => {
        'uid': u.uid,
        'phone': u.phone,
        'firstName': u.firstName,
        'lastName': u.lastName,
        'address': u.address,
        'businessName': u.businessName,
        'email': u.email,
        'gstNumber': u.gstNumber,
        'city': u.city,
        'state': u.state,
        'isApproved': u.isApproved ? 1 : 0,
        'isAdmin': u.isAdmin ? 1 : 0,
        'isActive': u.isActive ? 1 : 0,
        'sessionDurationHours': u.sessionDurationHours,
        'createdAt': u.createdAt.toIso8601String(),
        'lastLogin': u.lastLogin?.toIso8601String(),
        'sessionStart': u.sessionStart?.toIso8601String(),
      };

  UserModel _userFromRow(Map<String, dynamic> r) => UserModel(
        uid: r['uid'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        firstName: r['firstName'] as String? ?? '',
        lastName: r['lastName'] as String? ?? '',
        address: r['address'] as String?,
        businessName: r['businessName'] as String?,
        email: r['email'] as String?,
        gstNumber: r['gstNumber'] as String?,
        city: r['city'] as String?,
        state: r['state'] as String?,
        isApproved: (r['isApproved'] as int? ?? 0) == 1,
        isAdmin: (r['isAdmin'] as int? ?? 0) == 1,
        isActive: (r['isActive'] as int? ?? 1) == 1,
        sessionDurationHours: r['sessionDurationHours'] as int? ?? 24,
        createdAt:
            DateTime.tryParse(r['createdAt'] as String? ?? '') ?? DateTime.now(),
        lastLogin: r['lastLogin'] != null
            ? DateTime.tryParse(r['lastLogin'] as String)
            : null,
        sessionStart: r['sessionStart'] != null
            ? DateTime.tryParse(r['sessionStart'] as String)
            : null,
      );
}
