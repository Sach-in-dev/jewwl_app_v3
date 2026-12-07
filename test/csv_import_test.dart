import 'package:flutter_test/flutter_test.dart';
import 'package:jewwl_app/services/csv_import.dart';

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
}
