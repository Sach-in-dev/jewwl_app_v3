import 'package:cloud_firestore/cloud_firestore.dart';

class ProductVariation {
  final String name;
  final String? sku;
  final String? weight;
  final String? material;
  final String? size;
  final bool isAvailable;

  ProductVariation({
    required this.name,
    this.sku,
    this.weight,
    this.material,
    this.size,
    this.isAvailable = true,
  });

  factory ProductVariation.fromMap(Map<String, dynamic> data) {
    return ProductVariation(
      name: data['name'] ?? '',
      sku: data['sku'],
      weight: data['weight'],
      material: data['material'],
      size: data['size'],
      isAvailable: data['isAvailable'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'sku': sku,
      'weight': weight,
      'material': material,
      'size': size,
      'isAvailable': isAvailable,
    };
  }
}

class ProductModel {
  final String id;
  final String name;
  final String designCode;
  final String description;
  final String categoryId;
  final String? subcategoryId;
  final String categoryName;
  final String? subcategoryName;
  final List<String> imageUrls;
  final List<ProductVariation> variations;
  final String? weight;
  final String? material;
  final String? purity;
  final bool isAvailable;
  final bool isFeatured;
  final bool isNewArrival;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime? updatedAt;

  ProductModel({
    required this.id,
    required this.name,
    required this.designCode,
    this.description = '',
    required this.categoryId,
    this.subcategoryId,
    this.categoryName = '',
    this.subcategoryName,
    this.imageUrls = const [],
    this.variations = const [],
    this.weight,
    this.material,
    this.purity,
    this.isAvailable = true,
    this.isFeatured = false,
    this.isNewArrival = false,
    this.sortOrder = 0,
    DateTime? createdAt,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory ProductModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ProductModel(
      id: doc.id,
      name: data['name'] ?? '',
      designCode: data['designCode'] ?? '',
      description: data['description'] ?? '',
      categoryId: data['categoryId'] ?? '',
      subcategoryId: data['subcategoryId'],
      categoryName: data['categoryName'] ?? '',
      subcategoryName: data['subcategoryName'],
      imageUrls: List<String>.from(data['imageUrls'] ?? []),
      variations: (data['variations'] as List<dynamic>?)
              ?.map((v) => ProductVariation.fromMap(v as Map<String, dynamic>))
              .toList() ??
          [],
      weight: data['weight'],
      material: data['material'],
      purity: data['purity'],
      isAvailable: data['isAvailable'] ?? true,
      isFeatured: data['isFeatured'] ?? false,
      isNewArrival: data['isNewArrival'] ?? false,
      sortOrder: data['sortOrder'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'designCode': designCode,
      'description': description,
      'categoryId': categoryId,
      'subcategoryId': subcategoryId,
      'categoryName': categoryName,
      'subcategoryName': subcategoryName,
      'imageUrls': imageUrls,
      'variations': variations.map((v) => v.toMap()).toList(),
      'weight': weight,
      'material': material,
      'purity': purity,
      'isAvailable': isAvailable,
      'isFeatured': isFeatured,
      'isNewArrival': isNewArrival,
      'sortOrder': sortOrder,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt':
          updatedAt != null ? Timestamp.fromDate(updatedAt!) : FieldValue.serverTimestamp(),
    };
  }

  String get primaryImage =>
      imageUrls.isNotEmpty ? imageUrls.first : '';

  ProductModel copyWith({
    String? id,
    String? name,
    String? designCode,
    String? description,
    String? categoryId,
    String? subcategoryId,
    String? categoryName,
    String? subcategoryName,
    List<String>? imageUrls,
    List<ProductVariation>? variations,
    String? weight,
    String? material,
    String? purity,
    bool? isAvailable,
    bool? isFeatured,
    bool? isNewArrival,
    int? sortOrder,
  }) {
    return ProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      designCode: designCode ?? this.designCode,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
      subcategoryId: subcategoryId ?? this.subcategoryId,
      categoryName: categoryName ?? this.categoryName,
      subcategoryName: subcategoryName ?? this.subcategoryName,
      imageUrls: imageUrls ?? this.imageUrls,
      variations: variations ?? this.variations,
      weight: weight ?? this.weight,
      material: material ?? this.material,
      purity: purity ?? this.purity,
      isAvailable: isAvailable ?? this.isAvailable,
      isFeatured: isFeatured ?? this.isFeatured,
      isNewArrival: isNewArrival ?? this.isNewArrival,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}
