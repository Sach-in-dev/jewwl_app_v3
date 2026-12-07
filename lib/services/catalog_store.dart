import 'package:flutter/foundation.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import 'local_database.dart';
import 'mock_data_service.dart';

/// The one place products and categories live, backed by local SQLite.
class CatalogStore extends ChangeNotifier {
  CatalogStore._();
  static final CatalogStore instance = CatalogStore._();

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
        final first =
            _products.where((p) => p.categoryId == c.id && p.primaryImage.isNotEmpty);
        return first.isEmpty ? c : c.copyWith(imageUrl: first.first.primaryImage);
      }).toList();

  ProductModel? byId(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  @visibleForTesting
  void resetForTest() {
    _products = MockDataService.seedProducts();
    _categories = MockDataService.seedCategories();
    _loading = null;
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final stored = await LocalDatabase.instance.loadCatalog();
      if (stored == null) {
        await LocalDatabase.instance.saveCatalog(_products, _categories);
        return;
      }
      _products = stored.products;
      _categories = stored.categories;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading catalog: $e');
    }
  }

  /// Adds a product, or replaces the one with the same id.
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
    await load();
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

  Future<bool> _commit(
      List<ProductModel> products, List<CategoryModel> categories) async {
    await load();
    final ok = await LocalDatabase.instance.saveCatalog(products, categories);
    if (!ok) return false;
    _products = products;
    _categories = categories;
    notifyListeners();
    return true;
  }
}
