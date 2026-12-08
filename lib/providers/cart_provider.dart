import 'package:flutter/material.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';
import '../services/cart_activity_service.dart';
import '../services/auth_service.dart';
import '../services/local_database.dart';

class CartProvider extends ChangeNotifier {
  final List<CartItemModel> _items = [];
  bool _mutatedLocally = false;
  int _loadGeneration = 0;
  String _activeOwnerKey = '';
  String? _syncedAuthOwner;
  CartActivityService? _activityService;
  AuthService? _authService;
  bool _disposed = false;

  List<CartItemModel> get items => List.unmodifiable(_items);
  int get itemCount => _items.length;
  int get totalQuantity => _items.fold(0, (sum, item) => sum + item.quantity);
  bool get isEmpty => _items.isEmpty;

  CartProvider() {
    _loadCartForOwner('', ++_loadGeneration);
  }

  /// Bind [CartActivityService] and [AuthService], keeping cart items scoped
  /// to the currently signed-in account.
  void setServices(CartActivityService activityService, AuthService authService) {
    _activityService = activityService;
    if (_authService != authService) {
      _authService?.removeListener(_onAuthChanged);
      _authService = authService;
      authService.addListener(_onAuthChanged);
    }
    _syncForAuth(deferNotify: true);
  }

  void _onAuthChanged() {
    _syncForAuth(deferNotify: false);
  }

  void _syncForAuth({required bool deferNotify}) {
    final auth = _authService;
    if (auth == null || _disposed) return;
    final nextKey = auth.activeCartKey;
    if (_syncedAuthOwner == nextKey) return;

    _syncedAuthOwner = nextKey;
    _activeOwnerKey = nextKey;
    _mutatedLocally = false;
    final gen = ++_loadGeneration;
    final hadItems = _items.isNotEmpty;
    _items.clear();

    if (hadItems) {
      if (deferNotify) {
        Future.microtask(() {
          if (!_disposed) notifyListeners();
        });
      } else {
        notifyListeners();
      }
    }

    if (nextKey.isEmpty) return;
    _loadCartForOwner(nextKey, gen);
  }

  Future<void> _loadCartForOwner(String ownerKey, int gen) async {
    try {
      final list = await LocalDatabase.instance.loadCartItems(userPhone: ownerKey);
      if (!_disposed &&
          gen == _loadGeneration &&
          !_mutatedLocally &&
          list.isNotEmpty) {
        _items
          ..clear()
          ..addAll(list);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading cart: $e');
    }
  }

  Future<void> _saveCart() async {
    _mutatedLocally = true;
    final ownerKey = _authService?.activeCartKey ?? _activeOwnerKey;
    try {
      await LocalDatabase.instance.saveCartItems(_items, userPhone: ownerKey);
    } catch (e) {
      debugPrint('Error saving cart: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authService?.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _logActivity(String productName, String designCode, String categoryName, String action, int quantity) {
    if (_activityService != null && _authService != null) {
      final user = _authService!.currentUser;
      _activityService!.logActivity(
        userPhone: user?.phone ?? (_authService!.isAdmin ? 'Admin' : 'Unknown'),
        userName: user?.displayName ?? (_authService!.isAdmin ? 'Admin' : 'Unknown'),
        productId: '',
        productName: productName,
        designCode: designCode,
        categoryName: categoryName,
        action: action,
        quantity: quantity,
      );
    }
  }

  void addToCart(ProductModel product, {String? variationName, int quantity = 1}) {
    final existingIndex = _items.indexWhere(
      (item) => item.productId == product.id && item.variationName == variationName,
    );

    if (existingIndex != -1) {
      _items[existingIndex].quantity += quantity;
    } else {
      _items.add(CartItemModel(
        productId: product.id,
        productName: product.name,
        designCode: product.designCode,
        // Don't copy an uploaded photo into the cart; point at the product.
        imageUrl: product.primaryImage.startsWith('data:') ? 'product:${product.id}' : product.primaryImage,
        categoryName: product.categoryName,
        variationName: variationName,
        quantity: quantity,
      ));
    }
    notifyListeners();
    _saveCart();
    _logActivity(product.name, product.designCode, product.categoryName, 'added', quantity);
  }

  void removeFromCart(int index) {
    if (index >= 0 && index < _items.length) {
      final item = _items[index];
      _logActivity(item.productName, item.designCode, item.categoryName, 'removed', item.quantity);
      _items.removeAt(index);
      notifyListeners();
      _saveCart();
    }
  }

  void removeByProductId(String productId, {String? variationName}) {
    final item = _items.firstWhere(
      (i) => i.productId == productId && i.variationName == variationName,
      orElse: () => CartItemModel(productId: '', productName: '', designCode: '', imageUrl: ''),
    );
    if (item.productId.isNotEmpty) {
      _logActivity(item.productName, item.designCode, item.categoryName, 'removed', item.quantity);
    }
    _items.removeWhere(
      (i) => i.productId == productId && i.variationName == variationName,
    );
    notifyListeners();
    _saveCart();
  }

  void updateQuantity(int index, int quantity) {
    if (index >= 0 && index < _items.length) {
      final item = _items[index];
      if (quantity <= 0) {
        _logActivity(item.productName, item.designCode, item.categoryName, 'removed', item.quantity);
        _items.removeAt(index);
      } else {
        final diff = quantity - item.quantity;
        _items[index] = _items[index].copyWith(quantity: quantity);
        _logActivity(item.productName, item.designCode, item.categoryName, diff > 0 ? 'updated (+$diff)' : 'updated ($diff)', quantity);
      }
      notifyListeners();
      _saveCart();
    }
  }

  void updateNotes(int index, String notes) {
    if (index >= 0 && index < _items.length) {
      _items[index] = _items[index].copyWith(notes: notes);
      notifyListeners();
      _saveCart();
    }
  }

  bool isInCart(String productId, {String? variationName}) {
    return _items.any(
      (item) => item.productId == productId && (variationName == null || item.variationName == variationName),
    );
  }

  void clearCart() {
    _items.clear();
    notifyListeners();
    _saveCart();
  }

  List<Map<String, dynamic>> toMapList() {
    return _items.map((item) => item.toMap()).toList();
  }
}
