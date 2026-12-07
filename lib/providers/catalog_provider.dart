import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../services/catalog_store.dart';
import '../services/mock_data_service.dart';

class CatalogProvider extends ChangeNotifier {
  List<CategoryModel> _categories = [];
  List<ProductModel> _products = [];
  List<ProductModel> _featuredProducts = [];
  List<ProductModel> _newArrivals = [];
  List<ProductModel> _searchResults = [];
  bool _isLoading = false;
  String? _selectedCategoryId;
  String? _selectedSubcategoryId;
  String _searchQuery = '';
  String _sortBy = 'latest'; // latest, name_asc, name_desc

  List<CategoryModel> get categories => _categories;
  List<ProductModel> get products => _products;
  List<ProductModel> get featuredProducts => _featuredProducts;
  List<ProductModel> get newArrivals => _newArrivals;
  List<ProductModel> get searchResults => _searchResults;
  bool get isLoading => _isLoading;
  String? get selectedCategoryId => _selectedCategoryId;
  String? get selectedSubcategoryId => _selectedSubcategoryId;
  String get searchQuery => _searchQuery;
  String get sortBy => _sortBy;

  CatalogProvider() {
    CatalogStore.instance.addListener(_refreshFromStore);
    loadInitialData();
  }

  @override
  void dispose() {
    CatalogStore.instance.removeListener(_refreshFromStore);
    super.dispose();
  }

  Future<void> loadInitialData() async {
    _isLoading = true;
    notifyListeners();

    await CatalogStore.instance.load();
    _isLoading = false;
    _refreshFromStore();
  }

  /// Rebuilds every list after the catalog changes.
  void _refreshFromStore() {
    final all = MockDataService.getAllProducts();
    // Only show categories that actually have products
    _categories = MockDataService.getCategories()
        .where((c) => all.any((p) => p.categoryId == c.id))
        .toList();
    _featuredProducts = MockDataService.getFeaturedProducts();
    _newArrivals = MockDataService.getNewArrivals();
    _products = _selectedCategoryId == null
        ? all
        : all
            .where((p) =>
                p.categoryId == _selectedCategoryId &&
                (_selectedSubcategoryId == null || p.subcategoryId == _selectedSubcategoryId))
            .toList();
    _applySorting();
    if (_searchQuery.isNotEmpty) {
      _searchResults = MockDataService.searchProducts(_searchQuery);
    }
    notifyListeners();
  }

  void selectCategory(String? categoryId) {
    _selectedCategoryId = categoryId;
    _selectedSubcategoryId = null;
    if (categoryId != null) {
      _products = MockDataService.getProductsByCategory(categoryId);
    } else {
      _products = MockDataService.getAllProducts();
    }
    _applySorting();
    notifyListeners();
  }

  void selectSubcategory(String? subcategoryId) {
    _selectedSubcategoryId = subcategoryId;
    if (_selectedCategoryId != null) {
      final inCategory = MockDataService.getProductsByCategory(_selectedCategoryId!);
      _products = subcategoryId == null
          ? inCategory
          : inCategory.where((p) => p.subcategoryId == subcategoryId).toList();
    }
    _applySorting();
    notifyListeners();
  }

  List<SubcategoryModel> getSubcategories(String categoryId) {
    // Hide subcategories that have no products
    final inCategory = MockDataService.getProductsByCategory(categoryId);
    return MockDataService.getSubcategories(categoryId)
        .where((s) => inCategory.any((p) => p.subcategoryId == s.id))
        .toList();
  }

  ProductModel? getProduct(String productId) {
    return MockDataService.getProduct(productId);
  }

  void searchProducts(String query) {
    _searchQuery = query;
    if (query.isEmpty) {
      _searchResults = [];
    } else {
      _searchResults = MockDataService.searchProducts(query);
    }
    notifyListeners();
  }

  void setSortBy(String sortBy) {
    _sortBy = sortBy;
    _applySorting();
    notifyListeners();
  }

  void _applySorting() {
    switch (_sortBy) {
      case 'name_asc':
        _products.sort((a, b) => a.name.compareTo(b.name));
        break;
      case 'name_desc':
        _products.sort((a, b) => b.name.compareTo(a.name));
        break;
      case 'latest':
      default:
        _products.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
    }
  }

  Future<void> refresh() async {
    await CatalogStore.instance.load();
    await CatalogStore.instance.syncFromServer();
    _refreshFromStore();
  }

  CategoryModel? getCategoryById(String id) {
    try {
      return _categories.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }
}
