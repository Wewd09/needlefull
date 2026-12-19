import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:needlefull/models/garment_product.dart';
import 'package:needlefull/screens/products_tab.dart';
import 'package:needlefull/services/product_service.dart';

class FakeProductBackend implements ProductBackend {
  final List<GarmentProduct> _items = [];
  final _ctrl = StreamController<List<GarmentProduct>>.broadcast();

  void _emit() => _ctrl.add(List.unmodifiable(_items));

  @override
  Stream<List<GarmentProduct>> watchProducts() {
    return Stream<List<GarmentProduct>>.multi((controller) {
      controller.add(List.unmodifiable(_items));
      final sub = _ctrl.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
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
    _items.insert(
      0,
      GarmentProduct(
        id: 'prod-${_items.length + 1}',
        name: name.trim(),
        category: category.trim(),
        price: price,
        description: description.trim(),
        garmentInfo: garmentInfo.trim(),
        imageBase64: imageBase64,
        isAvailable: isAvailable,
        createdAt: DateTime.now(),
      ),
    );
    _emit();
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
    final idx = _items.indexWhere((p) => p.id == product.id);
    if (idx < 0) return;
    _items[idx] = _items[idx].copyWith(
      name: name.trim(),
      category: category.trim(),
      price: price,
      description: description.trim(),
      garmentInfo: garmentInfo.trim(),
      imageBase64: imageBase64,
      isAvailable: isAvailable,
    );
    _emit();
  }

  @override
  Future<void> deleteProduct(String productId) async {
    _items.removeWhere((p) => p.id == productId);
    _emit();
  }

  void dispose() => _ctrl.close();
}

void main() {
  testWidgets(
    'Admin can post garment with image & info; customer sees it read-only',
    (WidgetTester tester) async {
      final backend = FakeProductBackend();
      addTearDown(backend.dispose);

      final dummyPngBase64 = base64Encode(const <int>[
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0,
        1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 10, 73, 68,
        65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0, 0, 0, 0,
        73, 69, 78, 68, 174, 66, 96, 130,
      ]);

      // 1. Admin posts a new garment.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductsTab(
              isAdmin: true,
              productBackend: backend,
              onPickImageBase64: () async => dummyPngBase64,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('add-product-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('product-upload-image-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('product-name-field')),
        'Bespoke Linen Suit',
      );
      await tester.enterText(
        find.byKey(const ValueKey('product-price-field')),
        '4500',
      );
      await tester.enterText(
        find.byKey(const ValueKey('product-description-field')),
        'Breathable two-piece summer linen suit.',
      );
      await tester.enterText(
        find.byKey(const ValueKey('product-info-field')),
        '100% Linen • Custom fit • 7 days',
      );

      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      final saveBtn = find.byKey(const ValueKey('product-save-button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Bespoke Linen Suit'), findsOneWidget);
      expect(find.text('₱4500.00'), findsOneWidget);

      // 2. Customer views the catalog read-only (no post/edit/delete controls).
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: ProductsTab(
              isAdmin: false,
              productBackend: backend,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('add-product-button')), findsNothing);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      expect(find.text('Bespoke Linen Suit'), findsOneWidget);

      // Tap the product to see full garment details.
      await tester.tap(find.text('Bespoke Linen Suit'));
      await tester.pumpAndSettle();

      expect(find.text('DESCRIPTION'), findsOneWidget);
      expect(find.text('GARMENT INFORMATION'), findsOneWidget);
      expect(
        find.text('Breathable two-piece summer linen suit.'),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.text('100% Linen • Custom fit • 7 days'),
        findsAtLeastNWidgets(1),
      );
    },
  );
}
