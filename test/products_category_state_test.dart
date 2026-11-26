import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yi_app/Models/sub_category_model.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/UI/Widgets/Organisms/products_screen_grid.dart';

void main() {
  testWidgets('Category empty state appears only after successful loading',
      (tester) async {
    final request = Completer<List<SubCategoryModel>>();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ProductsGrid(
          subCategoryId: null,
          categoryName: 'Collection',
          subCategoriesFuture: request.future,
        ),
      ),
    ));
    expect(find.byType(ProductGridLoading), findsOneWidget);
    expect(find.text('Explore the Collection'), findsNothing);

    request.complete([]);
    await tester.pump();
    await tester.pump();
    expect(find.byType(ProductGridLoading), findsNothing);
    expect(find.text('Explore the Collection'), findsOneWidget);
    expect(
        find.text("There's nothing to explore here just yet. Check back soon!"),
        findsOneWidget);
  });

  testWidgets('Category errors show retry instead of the empty state',
      (tester) async {
    final request = Completer<List<SubCategoryModel>>();
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ProductsGrid(
          subCategoryId: null,
          categoryName: 'Collection',
          subCategoriesFuture: request.future,
          onSubCategoriesRetry: () => retries++,
        ),
      ),
    ));
    request.completeError(Exception('Unavailable'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Explore the Collection'), findsNothing);
    expect(find.text('Failed to load subcategories'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
}
