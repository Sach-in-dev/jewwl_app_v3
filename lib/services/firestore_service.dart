import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/user_model.dart';
import '../models/enquiry_model.dart';
import '../config/constants.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ─── Categories ────────────────────────────────────────────

  Stream<List<CategoryModel>> getCategories() {
    return _firestore
        .collection(AppConstants.categoriesCollection)
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => CategoryModel.fromFirestore(doc)).toList());
  }

  Future<List<CategoryModel>> getCategoriesOnce() async {
    final snapshot = await _firestore
        .collection(AppConstants.categoriesCollection)
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .get();
    return snapshot.docs.map((doc) => CategoryModel.fromFirestore(doc)).toList();
  }

  Future<void> addCategory(CategoryModel category) async {
    await _firestore
        .collection(AppConstants.categoriesCollection)
        .doc(category.id)
        .set(category.toFirestore());
  }

  Future<void> updateCategory(CategoryModel category) async {
    await _firestore
        .collection(AppConstants.categoriesCollection)
        .doc(category.id)
        .update(category.toFirestore());
  }

  Future<void> deleteCategory(String categoryId) async {
    await _firestore
        .collection(AppConstants.categoriesCollection)
        .doc(categoryId)
        .update({'isActive': false});
  }

  // ─── Subcategories ─────────────────────────────────────────

  Stream<List<SubcategoryModel>> getSubcategories(String categoryId) {
    return _firestore
        .collection(AppConstants.subcategoriesCollection)
        .where('categoryId', isEqualTo: categoryId)
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => SubcategoryModel.fromFirestore(doc))
            .toList());
  }

  Future<void> addSubcategory(SubcategoryModel subcategory) async {
    await _firestore
        .collection(AppConstants.subcategoriesCollection)
        .doc(subcategory.id)
        .set(subcategory.toFirestore());
  }

  Future<void> updateSubcategory(SubcategoryModel subcategory) async {
    await _firestore
        .collection(AppConstants.subcategoriesCollection)
        .doc(subcategory.id)
        .update(subcategory.toFirestore());
  }

  // ─── Products ──────────────────────────────────────────────

  Stream<List<ProductModel>> getProducts({
    String? categoryId,
    String? subcategoryId,
    bool? featuredOnly,
    bool? newArrivalsOnly,
    int limit = 20,
  }) {
    Query query = _firestore
        .collection(AppConstants.productsCollection)
        .where('isAvailable', isEqualTo: true);

    if (categoryId != null) {
      query = query.where('categoryId', isEqualTo: categoryId);
    }
    if (subcategoryId != null) {
      query = query.where('subcategoryId', isEqualTo: subcategoryId);
    }
    if (featuredOnly == true) {
      query = query.where('isFeatured', isEqualTo: true);
    }
    if (newArrivalsOnly == true) {
      query = query.where('isNewArrival', isEqualTo: true);
    }

    query = query.orderBy('createdAt', descending: true).limit(limit);

    return query.snapshots().map((snapshot) =>
        snapshot.docs.map((doc) => ProductModel.fromFirestore(doc)).toList());
  }

  Future<List<ProductModel>> getProductsOnce({
    String? categoryId,
    String? subcategoryId,
    bool? featuredOnly,
    bool? newArrivalsOnly,
    int limit = 20,
    DocumentSnapshot? lastDoc,
  }) async {
    Query query = _firestore
        .collection(AppConstants.productsCollection)
        .where('isAvailable', isEqualTo: true);

    if (categoryId != null) {
      query = query.where('categoryId', isEqualTo: categoryId);
    }
    if (subcategoryId != null) {
      query = query.where('subcategoryId', isEqualTo: subcategoryId);
    }
    if (featuredOnly == true) {
      query = query.where('isFeatured', isEqualTo: true);
    }
    if (newArrivalsOnly == true) {
      query = query.where('isNewArrival', isEqualTo: true);
    }

    query = query.orderBy('createdAt', descending: true).limit(limit);

    if (lastDoc != null) {
      query = query.startAfterDocument(lastDoc);
    }

    final snapshot = await query.get();
    return snapshot.docs
        .map((doc) => ProductModel.fromFirestore(doc))
        .toList();
  }

  Future<ProductModel?> getProduct(String productId) async {
    final doc = await _firestore
        .collection(AppConstants.productsCollection)
        .doc(productId)
        .get();
    if (doc.exists) {
      return ProductModel.fromFirestore(doc);
    }
    return null;
  }

  Future<List<ProductModel>> searchProducts(String query) async {
    final snapshot = await _firestore
        .collection(AppConstants.productsCollection)
        .where('isAvailable', isEqualTo: true)
        .orderBy('name')
        .startAt([query])
        .endAt(['$query\uf8ff'])
        .limit(20)
        .get();
    return snapshot.docs
        .map((doc) => ProductModel.fromFirestore(doc))
        .toList();
  }

  Future<void> addProduct(ProductModel product) async {
    await _firestore
        .collection(AppConstants.productsCollection)
        .doc(product.id)
        .set(product.toFirestore());
  }

  Future<void> updateProduct(ProductModel product) async {
    await _firestore
        .collection(AppConstants.productsCollection)
        .doc(product.id)
        .update(product.toFirestore());
  }

  Future<void> deleteProduct(String productId) async {
    await _firestore
        .collection(AppConstants.productsCollection)
        .doc(productId)
        .update({'isAvailable': false});
  }

  // ─── Enquiries ─────────────────────────────────────────────

  Future<String> submitEnquiry(EnquiryModel enquiry) async {
    final docRef = _firestore
        .collection(AppConstants.enquiriesCollection)
        .doc();
    final enquiryWithId = EnquiryModel(
      id: docRef.id,
      userId: enquiry.userId,
      userName: enquiry.userName,
      userPhone: enquiry.userPhone,
      businessName: enquiry.businessName,
      items: enquiry.items,
      notes: enquiry.notes,
      deliveryTimeline: enquiry.deliveryTimeline,
      status: EnquiryStatus.pending,
    );
    await docRef.set(enquiryWithId.toFirestore());
    return docRef.id;
  }

  Stream<List<EnquiryModel>> getUserEnquiries(String userId) {
    return _firestore
        .collection(AppConstants.enquiriesCollection)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => EnquiryModel.fromFirestore(doc)).toList());
  }

  Stream<List<EnquiryModel>> getAllEnquiries() {
    return _firestore
        .collection(AppConstants.enquiriesCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => EnquiryModel.fromFirestore(doc)).toList());
  }

  Future<void> updateEnquiryStatus(
      String enquiryId, EnquiryStatus status, String? adminNotes) async {
    await _firestore
        .collection(AppConstants.enquiriesCollection)
        .doc(enquiryId)
        .update({
      'status': status.name,
      'adminNotes': adminNotes,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ─── Users (Admin) ────────────────────────────────────────

  Stream<List<UserModel>> getAllUsers() {
    return _firestore
        .collection(AppConstants.usersCollection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
  }

  Future<void> approveUser(String userId, bool approved) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .update({'isApproved': approved});
  }

  Future<void> deactivateUser(String userId, bool active) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .update({'isActive': active});
  }

  Future<void> setAdminRole(String userId, bool isAdmin) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .update({'isAdmin': isAdmin});
  }

  // ─── App Settings ─────────────────────────────────────────

  Future<Map<String, dynamic>> getAppSettings() async {
    final doc = await _firestore
        .collection(AppConstants.settingsCollection)
        .doc(AppConstants.appConfigDoc)
        .get();
    return doc.data() ?? {};
  }

  Future<void> updateAppSettings(Map<String, dynamic> settings) async {
    await _firestore
        .collection(AppConstants.settingsCollection)
        .doc(AppConstants.appConfigDoc)
        .set(settings, SetOptions(merge: true));
  }
}
