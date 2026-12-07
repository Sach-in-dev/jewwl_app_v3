import 'package:flutter_test/flutter_test.dart';
import 'package:jewwl_app/services/csv_import.dart';

void main() {
  test('reads the sample file', () {
    final result = parseProductCsv(csvSample);
    expect(result.problems, isEmpty);
    expect(result.rows.length, 2);
    expect(result.rows.first.name, 'Gold Jhumka');
    expect(result.rows.last.photos, ['necklace1.jpg', 'necklace2.jpg']);
  });

  test('handles Excel quoting, BOM, Windows line ends and any column order', () {
    final result = parseProductCsv(
        '﻿Category,Name,Description\r\nRings,"Ring, ""Royal""","two\nlines"\r\n,,\r\n');
    expect(result.rows.single.name, 'Ring, "Royal"');
    expect(result.rows.single.description, 'two\nlines');
  });

  test('skips rows without a name and rejects wrong headings', () {
    final skipped = parseProductCsv('name,category\n,Rings\nBangle,Bangles');
    expect(skipped.rows.single.name, 'Bangle');
    expect(skipped.problems.length, 1);
    expect(parseProductCsv('item,type\na,b').rows, isEmpty);
  });
}
