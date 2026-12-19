import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/garment_product.dart';

/// Abstraction over garment/product catalog operations so [ProductsTab] works
/// against Firestore in production and an in-memory fake in widget tests.
abstract class ProductBackend {
  Stream<List<GarmentProduct>> watchProducts();

  Future<void> createProduct({
    required String name,
    required String category,
    required double price,
    required String description,
    required String garmentInfo,
    required String imageBase64,
    bool isAvailable = true,
  });

  Future<void> updateProduct(
    GarmentProduct product, {
    required String name,
    required String category,
    required double price,
    required String description,
    required String garmentInfo,
    required String imageBase64,
    required bool isAvailable,
  });

  Future<void> deleteProduct(String productId);
}

class FirebaseProductBackend implements ProductBackend {
  FirebaseProductBackend._();

  static final FirebaseProductBackend instance = FirebaseProductBackend._();

  static CollectionReference<Map<String, dynamic>> get _products =>
      FirebaseFirestore.instance.collection('products');

  @override
  Stream<List<GarmentProduct>> watchProducts() {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    return _products.snapshots().map((snapshot) {
      final list = snapshot.docs.map(GarmentProduct.fromFirestore).toList();
      list.sort((a, b) {
        final aCreated =
            a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bCreated =
            b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bCreated.compareTo(aCreated);
      });
      return list;
    });
  }

  @override
  Future<void> createProduct({
    required String name,
    required String category,
    required double price,
    required String description,
    required String garmentInfo,
    required String imageBase64,
    bool isAvailable = true,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    await _products.add({
      'name': name.trim(),
      'category': category.trim(),
      'price': price,
      'description': description.trim(),
      'garmentInfo': garmentInfo.trim(),
      'imageBase64': imageBase64,
      'isAvailable': isAvailable,
      'createdBy': user?.email ?? user?.uid ?? '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> updateProduct(
    GarmentProduct product, {
    required String name,
    required String category,
    required double price,
    required String description,
    required String garmentInfo,
    required String imageBase64,
    required bool isAvailable,
  }) async {
    await _products.doc(product.id).update({
      'name': name.trim(),
      'category': category.trim(),
      'price': price,
      'description': description.trim(),
      'garmentInfo': garmentInfo.trim(),
      'imageBase64': imageBase64,
      'isAvailable': isAvailable,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deleteProduct(String productId) async {
    await _products.doc(productId).delete();
  }
}
