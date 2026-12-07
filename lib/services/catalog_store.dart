import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import 'mock_data_service.dart';
import 'sync_client.dart';

/// The one place products and categories live.
///
/// Saves locally on this device and syncs automatically with the PC sync
/// server (via ngrok or localhost) when configured.
class CatalogStore extends ChangeNotifier {
  CatalogStore._();
  static final CatalogStore instance = CatalogStore._();

  static const _key = 'jewwl_catalog_v1';

  List<ProductModel> _products = MockDataService.seedProducts();
  List<CategoryModel> _categories = MockDataService.seedCategories();
  Future<void>? _loading;

  /// Every product, including hidden ones (admin screens).
  List<ProductModel> get allProducts => List.unmodifiable(_products);

  /// Products customers can see.
  List<ProductModel> get visibleProducts =>
      _products.where((p) => p.isAvailable).toList();

  List<CategoryModel> get categories => _categories.map((c) {
        if (c.imageUrl.isNotEmpty) return c;
        // A new category borrows the photo of its first product.
        final first = _products.where((p) => p.categoryId == c.id && p.primaryImage.isNotEmpty);
        return first.isEmpty ? c : c.copyWith(imageUrl: first.first.primaryImage);
      }).toList();

  ProductModel? byId(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _products = (data['products'] as List)
            .map((e) => _productFromJson(e as Map<String, dynamic>))
            .toList();
        _categories = (data['categories'] as List)
            .map((e) => _categoryFromJson(e as Map<String, dynamic>))
            .toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading catalog: $e');
    }
    unawaited(syncFromServer());
  }

  /// Pulls catalog from the configured PC sync server, or seeds the server
  /// if it has not been initialized yet.
  Future<bool> syncFromServer() async {
    final data = await SyncClient.instance.getJson('/api/catalog');
    if (data == null) return false;

    if (data['initialized'] == true) {
      try {
        final products = (data['products'] as List? ?? const [])
            .map((e) => _productFromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        final categories = (data['categories'] as List? ?? const [])
            .map((e) => _categoryFromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _products = products;
        _categories = categories;
        await _persist(products, categories);
        notifyListeners();
        return true;
      } catch (e) {
        debugPrint('Error parsing remote catalog: $e');
        return false;
      }
    }

    // Server has no catalog yet: seed it with our current local catalog.
    return await _pushToServer(_products, _categories);
  }

  Future<bool> _pushToServer(
      List<ProductModel> products, List<CategoryModel> categories) async {
    if (!SyncClient.instance.isConfigured) return false;
    final res = await SyncClient.instance.sendJson(
      'PUT',
      '/api/catalog',
      {
        'products': products.map(_productToJson).toList(),
        'categories': categories.map(_categoryToJson).toList(),
      },
      timeout: const Duration(seconds: 25),
    );
    return res?['ok'] == true;
  }

  /// Adds a product, or replaces the one with the same id.
  /// Returns false if it could not be saved (for example storage is full).
  Future<bool> saveProduct(ProductModel product) {
    final next = List<ProductModel>.of(_products);
    final i = next.indexWhere((p) => p.id == product.id);
    if (i == -1) {
      next.insert(0, product);
    } else {
      next[i] = product;
    }
    return _commit(next, _categories);
  }

  /// Adds or replaces many products in one save: all of them, or none.
  Future<bool> saveProducts(List<ProductModel> products) {
    final ids = products.map((p) => p.id).toSet();
    return _commit(
        [...products, ..._products.where((p) => !ids.contains(p.id))], _categories);
  }

  Future<bool> deleteProduct(String id) =>
      _commit(_products.where((p) => p.id != id).toList(), _categories);

  /// Returns the existing category with this name, or creates it.
  Future<CategoryModel?> addCategory(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    for (final c in _categories) {
      if (c.name.toLowerCase() == clean.toLowerCase()) return c;
    }
    final category = CategoryModel(
      id: 'cat_custom_${DateTime.now().millisecondsSinceEpoch}',
      name: clean,
      sortOrder: _categories.length + 1,
    );
    final ok = await _commit(_products, [..._categories, category]);
    return ok ? category : null;
  }

  Future<bool> _commit(List<ProductModel> products, List<CategoryModel> categories) async {
    await load();
    if (!await _persist(products, categories)) return false;
    _products = products;
    _categories = categories;
    notifyListeners();
    await _pushToServer(products, categories);
    return true;
  }

  Future<bool> _persist(List<ProductModel> products, List<CategoryModel> categories) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        _key,
        jsonEncode({
          'products': products.map(_productToJson).toList(),
          'categories': categories.map(_categoryToJson).toList(),
        }),
      );
    } catch (e) {
      debugPrint('Error saving catalog: $e');
      return false;
    }
  }

  static Map<String, dynamic> _productToJson(ProductModel p) => {
        'id': p.id,
        'name': p.name,
        'designCode': p.designCode,
        'description': p.description,
        'categoryId': p.categoryId,
        'subcategoryId': p.subcategoryId,
        'categoryName': p.categoryName,
        'subcategoryName': p.subcategoryName,
        'imageUrls': p.imageUrls,
        'variations': p.variations.map((v) => v.toMap()).toList(),
        'weight': p.weight,
        'material': p.material,
        'purity': p.purity,
        'isAvailable': p.isAvailable,
        'isFeatured': p.isFeatured,
        'isNewArrival': p.isNewArrival,
        'sortOrder': p.sortOrder,
        'createdAt': p.createdAt.toIso8601String(),
      };

  static ProductModel _productFromJson(Map<String, dynamic> j) => ProductModel(
        id: j['id'],
        name: j['name'] ?? '',
        designCode: j['designCode'] ?? '',
        description: j['description'] ?? '',
        categoryId: j['categoryId'] ?? '',
        subcategoryId: j['subcategoryId'],
        categoryName: j['categoryName'] ?? '',
        subcategoryName: j['subcategoryName'],
        imageUrls: List<String>.from(j['imageUrls'] ?? const []),
        variations: (j['variations'] as List? ?? const [])
            .map((v) => ProductVariation.fromMap(Map<String, dynamic>.from(v)))
            .toList(),
        weight: j['weight'],
        material: j['material'],
        purity: j['purity'],
        isAvailable: j['isAvailable'] ?? true,
        isFeatured: j['isFeatured'] ?? false,
        isNewArrival: j['isNewArrival'] ?? false,
        sortOrder: j['sortOrder'] ?? 0,
        createdAt: DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
      );

  static Map<String, dynamic> _categoryToJson(CategoryModel c) => {
        'id': c.id,
        'name': c.name,
        'description': c.description,
        'imageUrl': c.imageUrl,
        'sortOrder': c.sortOrder,
      };

  static CategoryModel _categoryFromJson(Map<String, dynamic> j) => CategoryModel(
        id: j['id'],
        name: j['name'] ?? '',
        description: j['description'],
        imageUrl: j['imageUrl'] ?? '',
        sortOrder: j['sortOrder'] ?? 0,
      );
}
