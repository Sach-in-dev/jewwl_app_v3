import '../models/category_model.dart';
import '../models/product_model.dart';
import 'catalog_store.dart';

/// Mock data for demo purposes when Firebase is not configured.
/// Replace with real Firestore data once Firebase is set up.
class MockDataService {
  static List<CategoryModel> getCategories() => CatalogStore.instance.categories;

  static List<ProductModel> getAllProducts() => CatalogStore.instance.visibleProducts;

  /// Starting categories, used until the admin changes the catalog.
  static List<CategoryModel> seedCategories() {
    return [
      CategoryModel(
        id: 'cat_necklaces',
        name: 'Necklaces',
        description: 'Exquisite necklace collections for every occasion',
        imageUrl: 'https://images.unsplash.com/photo-1599643478518-a784e5dc4c8f?w=600',
        sortOrder: 1,
      ),
      CategoryModel(
        id: 'cat_earrings',
        name: 'Earrings',
        description: 'Stunning earrings from traditional to modern designs',
        imageUrl: 'https://images.unsplash.com/photo-1535632066927-ab7c9ab60908?w=600',
        sortOrder: 2,
      ),
      CategoryModel(
        id: 'cat_bangles',
        name: 'Bangles & Kada',
        description: 'Handcrafted bangles and kada with intricate detailing',
        imageUrl: 'https://images.unsplash.com/photo-1611591437281-460bfbe1220a?w=600',
        sortOrder: 3,
      ),
      CategoryModel(
        id: 'cat_choker',
        name: 'Choker Sets',
        description: 'Royal choker sets with traditional craftsmanship',
        imageUrl: 'https://images.unsplash.com/photo-1602173574767-37ac01994b2a?w=600',
        sortOrder: 4,
      ),
      CategoryModel(
        id: 'cat_temple',
        name: 'Temple Jewelry',
        description: 'Sacred temple jewelry inspired by South Indian traditions',
        imageUrl: 'https://images.unsplash.com/photo-1610694955371-d4a3e0ce4b52?w=600',
        sortOrder: 5,
      ),
      CategoryModel(
        id: 'cat_antique',
        name: 'Antique Collection',
        description: 'Timeless antique pieces with vintage charm',
        imageUrl: 'https://images.unsplash.com/photo-1573408301185-9146fe634ad0?w=600',
        sortOrder: 6,
      ),
      CategoryModel(
        id: 'cat_rings',
        name: 'Rings',
        description: 'Designer rings for every style',
        imageUrl: 'https://images.unsplash.com/photo-1605100804763-247f67b3557e?w=600',
        sortOrder: 8,
      ),
    ];
  }

  static List<SubcategoryModel> getSubcategories(String categoryId) {
    final Map<String, List<SubcategoryModel>> subcategories = {
      'cat_necklaces': [
        SubcategoryModel(id: 'sub_1', categoryId: 'cat_necklaces', name: 'Long Necklace Set', sortOrder: 1),
        SubcategoryModel(id: 'sub_2', categoryId: 'cat_necklaces', name: 'Opera Necklaces', sortOrder: 2),
        SubcategoryModel(id: 'sub_3', categoryId: 'cat_necklaces', name: 'Pendant Sets', sortOrder: 3),
        SubcategoryModel(id: 'sub_4', categoryId: 'cat_necklaces', name: 'Mangalsutra', sortOrder: 4),
      ],
      'cat_earrings': [
        SubcategoryModel(id: 'sub_5', categoryId: 'cat_earrings', name: 'Jhumkas', sortOrder: 1),
        SubcategoryModel(id: 'sub_6', categoryId: 'cat_earrings', name: 'Studs', sortOrder: 2),
        SubcategoryModel(id: 'sub_7', categoryId: 'cat_earrings', name: 'Chandbali', sortOrder: 3),
        SubcategoryModel(id: 'sub_8', categoryId: 'cat_earrings', name: 'Drop Earrings', sortOrder: 4),
      ],
      'cat_bangles': [
        SubcategoryModel(id: 'sub_9', categoryId: 'cat_bangles', name: 'Gold Bangles', sortOrder: 1),
        SubcategoryModel(id: 'sub_10', categoryId: 'cat_bangles', name: 'Kada', sortOrder: 2),
        SubcategoryModel(id: 'sub_11', categoryId: 'cat_bangles', name: 'Cuff Bracelets', sortOrder: 3),
      ],
    };
    return subcategories[categoryId] ?? [];
  }

  /// Starting products, used until the admin changes the catalog.
  static List<ProductModel> seedProducts() {
    return [
      // Varso Website Featured Earrings
      ProductModel(
        id: 'prod_varso_211035',
        name: 'Earing 211035',
        designCode: '211035',
        description: 'Ellora Ornamental heritage earrings from Varso Jewels.',
        categoryId: 'cat_earrings',
        categoryName: 'Earrings',
        subcategoryName: 'Ellora Ornamental',
        imageUrls: [
          'https://varsojewels.com/wp-content/uploads/2021/01/211035.jpg',
        ],
        material: 'Antique Gold Plated',
        isFeatured: true,
        isNewArrival: true,
      ),
      ProductModel(
        id: 'prod_varso_211262',
        name: 'Earring 211262',
        designCode: '211262',
        description: 'Ellora Ornamental heritage earrings from Varso Jewels.',
        categoryId: 'cat_earrings',
        categoryName: 'Earrings',
        subcategoryName: 'Ellora Ornamental',
        imageUrls: [
          'https://varsojewels.com/wp-content/uploads/2021/08/SCP_9998.jpg',
        ],
        material: 'Antique Gold Plated',
        isFeatured: true,
        isNewArrival: true,
      ),

      // Necklaces
      ProductModel(
        id: 'prod_001',
        name: 'Ellora Royal Necklace Set',
        designCode: 'ELR-2024-001',
        description: 'Magnificent royal necklace set inspired by the Ellora caves. Features intricate temple motifs with kundan and polki work. A masterpiece for bridal occasions and grand celebrations.',
        categoryId: 'cat_necklaces',
        categoryName: 'Necklaces',
        subcategoryId: 'sub_1',
        subcategoryName: 'Long Necklace Set',
        imageUrls: [
          'https://images.unsplash.com/photo-1599643478518-a784e5dc4c8f?w=800',
          'https://images.unsplash.com/photo-1611591437281-460bfbe1220a?w=800',
          'https://images.unsplash.com/photo-1602173574767-37ac01994b2a?w=800',
        ],
        variations: [
          ProductVariation(name: 'Gold Plated', sku: 'ELR-001-GP', weight: '85g', material: 'Brass with Gold Plating'),
          ProductVariation(name: '22K Gold', sku: 'ELR-001-22K', weight: '95g', material: '22 Karat Gold'),
        ],
        weight: '85g',
        material: 'Brass with Gold Plating',
        purity: '1 gram gold plated',
        isFeatured: true,
        isNewArrival: true,
      ),
      ProductModel(
        id: 'prod_002',
        name: 'Ajanta Pendant Set',
        designCode: 'AJT-2024-002',
        description: 'Elegant pendant set drawing inspiration from Ajanta murals. Delicate filigree work with emerald accents. Perfect for corporate events and festive gatherings.',
        categoryId: 'cat_necklaces',
        categoryName: 'Necklaces',
        subcategoryId: 'sub_3',
        subcategoryName: 'Pendant Sets',
        imageUrls: [
          'https://images.unsplash.com/photo-1535632066927-ab7c9ab60908?w=800',
          'https://images.unsplash.com/photo-1573408301185-9146fe634ad0?w=800',
        ],
        variations: [
          ProductVariation(name: 'Silver', sku: 'AJT-002-SLV', weight: '32g', material: '925 Sterling Silver'),
          ProductVariation(name: 'Rose Gold', sku: 'AJT-002-RG', weight: '35g', material: 'Rose Gold Plated'),
        ],
        weight: '32g',
        material: '925 Sterling Silver',
        isFeatured: true,
      ),
      ProductModel(
        id: 'prod_003',
        name: 'Mangalsutra Heritage Design',
        designCode: 'MGL-2024-003',
        description: 'Traditional mangalsutra with contemporary flair. Black beaded chain with diamond-studded pendant. A beautiful blend of tradition and modernity.',
        categoryId: 'cat_necklaces',
        categoryName: 'Necklaces',
        subcategoryId: 'sub_4',
        subcategoryName: 'Mangalsutra',
        imageUrls: [
          'https://images.unsplash.com/photo-1610694955371-d4a3e0ce4b52?w=800',
        ],
        weight: '18g',
        material: '18 Karat Gold with Diamonds',
        isFeatured: false,
        isNewArrival: true,
      ),

      // Earrings
      ProductModel(
        id: 'prod_004',
        name: 'Royal Jhumka Pair',
        designCode: 'JHK-2024-004',
        description: 'Exquisite jhumka earrings with traditional bell shape. Features meenakari work with pearl drops. An iconic design representing Indian heritage.',
        categoryId: 'cat_earrings',
        categoryName: 'Earrings',
        subcategoryId: 'sub_5',
        subcategoryName: 'Jhumkas',
        imageUrls: [
          'https://images.unsplash.com/photo-1535632066927-ab7c9ab60908?w=800',
        ],
        variations: [
          ProductVariation(name: 'Small', sku: 'JHK-004-S', weight: '15g', size: 'Small'),
          ProductVariation(name: 'Medium', sku: 'JHK-004-M', weight: '22g', size: 'Medium'),
          ProductVariation(name: 'Large', sku: 'JHK-004-L', weight: '30g', size: 'Large'),
        ],
        weight: '22g',
        material: 'Brass with Gold Plating',
        isFeatured: true,
      ),
      ProductModel(
        id: 'prod_005',
        name: 'Diamond Stud Earrings',
        designCode: 'STD-2024-005',
        description: 'Classic diamond stud earrings with brilliant cut stones. Timeless elegance for everyday luxury. Set in white gold with secure push-back closure.',
        categoryId: 'cat_earrings',
        categoryName: 'Earrings',
        subcategoryId: 'sub_6',
        subcategoryName: 'Studs',
        imageUrls: [
          'https://images.unsplash.com/photo-1605100804763-247f67b3557e?w=800',
        ],
        weight: '8g',
        material: '18K White Gold with Diamonds',
        purity: '18 Karat',
        isNewArrival: true,
      ),
      ProductModel(
        id: 'prod_006',
        name: 'Chandbali Heritage Earrings',
        designCode: 'CHB-2024-006',
        description: 'Crescent moon shaped chandbali earrings with kundan setting. Traditional Hyderabadi design with modern proportions. Perfect for festive and bridal wear.',
        categoryId: 'cat_earrings',
        categoryName: 'Earrings',
        subcategoryId: 'sub_7',
        subcategoryName: 'Chandbali',
        imageUrls: [
          'https://images.unsplash.com/photo-1573408301185-9146fe634ad0?w=800',
          'https://images.unsplash.com/photo-1599643478518-a784e5dc4c8f?w=800',
        ],
        weight: '28g',
        material: 'Brass with Kundan Setting',
        isFeatured: true,
      ),

      // Bangles
      ProductModel(
        id: 'prod_007',
        name: 'Gold Bangle Set (6 pieces)',
        designCode: 'BNG-2024-007',
        description: 'Set of 6 coordinating gold bangles with varied patterns. Includes plain, textured, and stone-set designs. Stackable set for a complete look.',
        categoryId: 'cat_bangles',
        categoryName: 'Bangles & Kada',
        subcategoryId: 'sub_9',
        subcategoryName: 'Gold Bangles',
        imageUrls: [
          'https://images.unsplash.com/photo-1611591437281-460bfbe1220a?w=800',
        ],
        variations: [
          ProductVariation(name: '2.4 Size', sku: 'BNG-007-24', size: '2.4'),
          ProductVariation(name: '2.6 Size', sku: 'BNG-007-26', size: '2.6'),
          ProductVariation(name: '2.8 Size', sku: 'BNG-007-28', size: '2.8'),
        ],
        weight: '120g (set)',
        material: '22 Karat Gold',
        isFeatured: true,
      ),
      ProductModel(
        id: 'prod_008',
        name: 'Rajasthani Kada',
        designCode: 'KDA-2024-008',
        description: 'Bold Rajasthani kada with enamel meenakari work. Features elephant motifs and floral patterns. A statement piece of traditional artistry.',
        categoryId: 'cat_bangles',
        categoryName: 'Bangles & Kada',
        subcategoryId: 'sub_10',
        subcategoryName: 'Kada',
        imageUrls: [
          'https://images.unsplash.com/photo-1602173574767-37ac01994b2a?w=800',
        ],
        weight: '45g',
        material: 'Gold Plated Brass',
        isNewArrival: true,
      ),

      // Choker
      ProductModel(
        id: 'prod_009',
        name: 'Bridal Choker Set',
        designCode: 'CHK-2024-009',
        description: 'Grand bridal choker set with multiple layers. Features polki, pearls and ruby accents. Complete set includes choker, earrings and maang tikka.',
        categoryId: 'cat_choker',
        categoryName: 'Choker Sets',
        imageUrls: [
          'https://images.unsplash.com/photo-1599643478518-a784e5dc4c8f?w=800',
          'https://images.unsplash.com/photo-1602173574767-37ac01994b2a?w=800',
          'https://images.unsplash.com/photo-1535632066927-ab7c9ab60908?w=800',
        ],
        weight: '180g (set)',
        material: '22K Gold with Polki',
        isFeatured: true,
        isNewArrival: true,
      ),

      // Temple Jewelry
      ProductModel(
        id: 'prod_010',
        name: 'Lakshmi Temple Necklace',
        designCode: 'TMP-2024-010',
        description: 'Sacred Goddess Lakshmi motif temple necklace. Traditional South Indian design with nagas work. Ideal for temple visits and auspicious ceremonies.',
        categoryId: 'cat_temple',
        categoryName: 'Temple Jewelry',
        imageUrls: [
          'https://images.unsplash.com/photo-1610694955371-d4a3e0ce4b52?w=800',
          'https://images.unsplash.com/photo-1611591437281-460bfbe1220a?w=800',
        ],
        weight: '95g',
        material: 'Gold Plated Silver',
        isFeatured: true,
      ),
      ProductModel(
        id: 'prod_011',
        name: 'Ganesh Pendant',
        designCode: 'TMP-2024-011',
        description: 'Intricately crafted Lord Ganesh pendant. Hand-engraved details with ruby and emerald accents. A divine accessory for everyday wear.',
        categoryId: 'cat_temple',
        categoryName: 'Temple Jewelry',
        imageUrls: [
          'https://images.unsplash.com/photo-1573408301185-9146fe634ad0?w=800',
        ],
        weight: '15g',
        material: '22K Gold',
        isNewArrival: true,
      ),

      // Rings
      ProductModel(
        id: 'prod_013',
        name: 'Solitaire Diamond Ring',
        designCode: 'RNG-2024-013',
        description: 'Classic solitaire ring with a 0.5 carat diamond. Six-prong setting on platinum band. Perfect for engagements and special occasions.',
        categoryId: 'cat_rings',
        categoryName: 'Rings',
        imageUrls: [
          'https://images.unsplash.com/photo-1605100804763-247f67b3557e?w=800',
        ],
        variations: [
          ProductVariation(name: 'Size 6', sku: 'RNG-013-6', size: '6'),
          ProductVariation(name: 'Size 7', sku: 'RNG-013-7', size: '7'),
          ProductVariation(name: 'Size 8', sku: 'RNG-013-8', size: '8'),
        ],
        weight: '5g',
        material: 'Platinum with Diamond',
        isNewArrival: true,
        isFeatured: true,
      ),
      ProductModel(
        id: 'prod_014',
        name: 'Navratna Ring',
        designCode: 'RNG-2024-014',
        description: 'Traditional Navratna ring with nine precious gemstones. Set in gold with intricate filigree band. A symbol of celestial protection.',
        categoryId: 'cat_rings',
        categoryName: 'Rings',
        imageUrls: [
          'https://images.unsplash.com/photo-1605100804763-247f67b3557e?w=800',
        ],
        weight: '8g',
        material: '22K Gold with Gemstones',
      ),
    ];
  }

  static List<ProductModel> getProductsByCategory(String categoryId) {
    return getAllProducts()
        .where((p) => p.categoryId == categoryId)
        .toList();
  }

  static List<ProductModel> getFeaturedProducts() {
    return getAllProducts().where((p) => p.isFeatured).toList();
  }

  static List<ProductModel> getNewArrivals() {
    return getAllProducts().where((p) => p.isNewArrival).toList();
  }

  static ProductModel? getProduct(String productId) {
    try {
      return getAllProducts().firstWhere((p) => p.id == productId);
    } catch (_) {
      return null;
    }
  }

  static List<ProductModel> searchProducts(String query) {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return [];
    bool wordStarts(String text, String w) =>
        text.toLowerCase().split(RegExp(r'[^a-z0-9]+')).any((t) => t.startsWith(w));
    return getAllProducts().where((p) {
      // Every typed word must match the start of a word in the name, category
      // or subcategory, or appear inside the design code.
      return words.every((w) =>
          wordStarts(p.name, w) ||
          wordStarts(p.categoryName, w) ||
          wordStarts(p.subcategoryName ?? '', w) ||
          p.designCode.toLowerCase().contains(w));
    }).toList();
  }
}
