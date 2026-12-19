import 'package:cloud_firestore/cloud_firestore.dart';

/// A garment or product posted by an admin/manager for customers to browse.
class GarmentProduct {
  final String id;
  final String name;
  final String category;
  final double price;
  final String description;
  final String garmentInfo;
  final String imageBase64;
  final bool isAvailable;
  final String createdBy;
  final DateTime? createdAt;

  const GarmentProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    this.garmentInfo = '',
    this.imageBase64 = '',
    this.isAvailable = true,
    this.createdBy = '',
    this.createdAt,
  });

  bool get hasImage => imageBase64.isNotEmpty;

  GarmentProduct copyWith({
    String? name,
    String? category,
    double? price,
    String? description,
    String? garmentInfo,
    String? imageBase64,
    bool? isAvailable,
  }) {
    return GarmentProduct(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      description: description ?? this.description,
      garmentInfo: garmentInfo ?? this.garmentInfo,
      imageBase64: imageBase64 ?? this.imageBase64,
      isAvailable: isAvailable ?? this.isAvailable,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }

  factory GarmentProduct.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawPrice = data['price'];
    return GarmentProduct(
      id: doc.id,
      name: (data['name'] as String?)?.trim() ?? '',
      category: (data['category'] as String?)?.trim() ?? 'Custom',
      price: rawPrice is num ? rawPrice.toDouble() : 0,
      description: (data['description'] as String?)?.trim() ?? '',
      garmentInfo: (data['garmentInfo'] as String?)?.trim() ?? '',
      imageBase64: data['imageBase64'] as String? ?? '',
      isAvailable: data['isAvailable'] is bool
          ? data['isAvailable'] as bool
          : true,
      createdBy: (data['createdBy'] as String?)?.trim() ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
