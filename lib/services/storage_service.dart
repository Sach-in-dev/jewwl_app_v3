import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import '../config/constants.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Upload a product image and return the download URL
  Future<String?> uploadProductImage(
    File imageFile,
    String productId,
    int imageIndex,
  ) async {
    try {
      final ref = _storage.ref().child(
          '${AppConstants.productImagesPath}/$productId/image_$imageIndex.jpg');

      final uploadTask = await ref.putFile(
        imageFile,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      if (uploadTask.state == TaskState.success) {
        return await ref.getDownloadURL();
      }
    } catch (e) {
      debugPrint('Error uploading image: $e');
    }
    return null;
  }

  /// Upload a category image
  Future<String?> uploadCategoryImage(
      File imageFile, String categoryId) async {
    try {
      final ref = _storage.ref().child(
          '${AppConstants.categoryImagesPath}/$categoryId.jpg');

      await ref.putFile(
        imageFile,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint('Error uploading category image: $e');
    }
    return null;
  }

  /// Delete all images for a product
  Future<void> deleteProductImages(String productId) async {
    try {
      final ref =
          _storage.ref().child('${AppConstants.productImagesPath}/$productId');
      final result = await ref.listAll();
      for (final item in result.items) {
        await item.delete();
      }
    } catch (e) {
      debugPrint('Error deleting product images: $e');
    }
  }

  /// Delete a specific image
  Future<void> deleteImage(String imageUrl) async {
    try {
      final ref = _storage.refFromURL(imageUrl);
      await ref.delete();
    } catch (e) {
      debugPrint('Error deleting image: $e');
    }
  }
}
