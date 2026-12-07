class CartItemModel {
  final String productId;
  final String productName;
  final String designCode;
  final String imageUrl;
  final String categoryName;
  final String? variationName;
  int quantity;
  final String? notes;

  CartItemModel({
    required this.productId,
    required this.productName,
    required this.designCode,
    required this.imageUrl,
    this.categoryName = '',
    this.variationName,
    this.quantity = 1,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'productName': productName,
      'designCode': designCode,
      'imageUrl': imageUrl,
      'categoryName': categoryName,
      'variationName': variationName,
      'quantity': quantity,
      'notes': notes,
    };
  }

  factory CartItemModel.fromMap(Map<String, dynamic> data) {
    return CartItemModel(
      productId: data['productId'] ?? '',
      productName: data['productName'] ?? '',
      designCode: data['designCode'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      categoryName: data['categoryName'] ?? '',
      variationName: data['variationName'],
      quantity: data['quantity'] ?? 1,
      notes: data['notes'],
    );
  }

  CartItemModel copyWith({
    int? quantity,
    String? notes,
    String? variationName,
  }) {
    return CartItemModel(
      productId: productId,
      productName: productName,
      designCode: designCode,
      imageUrl: imageUrl,
      categoryName: categoryName,
      variationName: variationName ?? this.variationName,
      quantity: quantity ?? this.quantity,
      notes: notes ?? this.notes,
    );
  }
}
