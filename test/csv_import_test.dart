import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:jewwl_app/models/product_model.dart';
import 'package:jewwl_app/services/catalog_store.dart';
import 'package:jewwl_app/services/csv_import.dart';
import 'package:jewwl_app/services/mock_data_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('reads the sample file', () {
    final result = parseProductCsv(csvSample);
    expect(result.problems, isEmpty);
    expect(result.rows.length, 2);
    expect(result.rows.first.name, 'Gold Jhumka');
    expect(result.rows.first.purity, '22K');
    expect(result.rows.last.photos, ['necklace1.jpg', 'necklace2.jpg']);
  });

  test('handles Excel quoting, BOM, Windows line ends and any column order', () {
    final result = parseProductCsv(
        '\uFEFFCategory,Name,Description\r\nRings,"Ring, ""Royal""","two\nlines"\r\n,,\r\n');
    expect(result.rows.single.name, 'Ring, "Royal"');
    expect(result.rows.single.description, 'two\nlines');
  });

  test('skips rows without a name and rejects wrong headings', () {
    final skipped = parseProductCsv('name,category\n,Rings\nBangle,Bangles');
    expect(skipped.rows.single.name, 'Bangle');
    expect(skipped.problems.length, 1);
    expect(parseProductCsv('item,type\na,b').rows, isEmpty);
  });

  test('supports semicolon and tab-delimited spreadsheets', () {
    final semi = parseProductCsv('name;category;code\nKundan Set;Necklaces;K-1');
    expect(semi.rows.single.code, 'K-1');

    final tsv = parseProductCsv('name\tcategory\tweight\nTemple Haram\tNecklaces\t95g');
    expect(tsv.rows.single.name, 'Temple Haram');
    expect(tsv.rows.single.weight, '95g');
  });

  test('supports common column aliases and Google Drive / comma photo lists', () {
    final csv = 'title,collection,subcategory,sku,purity,image url\n'
        'Royal Choker,Choker Sets,Bridal,CHK-99,22K,"https://drive.google.com/file/d/ABC123/view?usp=sharing, https://varsojewels.com/a.jpg"';
    final result = parseProductCsv(csv);
    expect(result.problems, isEmpty);
    final row = result.rows.single;
    expect(row.name, 'Royal Choker');
    expect(row.category, 'Choker Sets');
    expect(row.subcategory, 'Bridal');
    expect(row.code, 'CHK-99');
    expect(row.purity, '22K');
    expect(row.photos, [
      'https://drive.google.com/uc?export=view&id=ABC123',
      'https://varsojewels.com/a.jpg',
    ]);
  });

  test('parses and imports varso_sample_products.csv end-to-end into CatalogStore', () async {
    SharedPreferences.setMockInitialValues({});
    final csvText = await File('varso_sample_products.csv').readAsString();
    final parsed = parseProductCsv(csvText);

    expect(parsed.problems, isEmpty);
    expect(parsed.rows.length, 2);

    final store = CatalogStore.instance;
    await store.load();

    final products = <ProductModel>[];
    for (var i = 0; i < parsed.rows.length; i++) {
      final row = parsed.rows[i];
      final category = await store.addCategory(row.category);
      expect(category, isNotNull);
      products.add(ProductModel(
        id: 'test_varso_${row.code}',
        name: row.name,
        designCode: row.code,
        description: row.description,
        categoryId: category!.id,
        categoryName: category.name,
        imageUrls: row.photos,
        material: row.material,
        isAvailable: true,
        isFeatured: true,
        isNewArrival: true,
      ));
    }

    final saved = await store.saveProducts(products);
    expect(saved, isTrue);

    final first = store.byId('test_varso_211035');
    final second = store.byId('test_varso_211262');
    expect(first, isNotNull);
    expect(first!.name, 'Earing 211035');
    expect(first.primaryImage, 'https://varsojewels.com/wp-content/uploads/2021/01/211035.jpg');
    expect(second, isNotNull);
    expect(second!.name, 'Earring 211262');
    expect(second.primaryImage, 'https://varsojewels.com/wp-content/uploads/2021/08/SCP_9998.jpg');

    expect(MockDataService.searchProducts('211035').map((p) => p.id), contains('test_varso_211035'));
    expect(MockDataService.searchProducts('211262').map((p) => p.id), contains('test_varso_211262'));
  });
}
