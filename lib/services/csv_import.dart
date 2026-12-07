/// Reads a product list saved as CSV from Excel or Google Sheets.
library;

class CsvRow {
  CsvRow({
    required this.line,
    required this.name,
    required this.category,
    this.code = '',
    this.weight = '',
    this.material = '',
    this.description = '',
    this.photos = const [],
  });

  final int line;
  final String name;
  final String category;
  final String code;
  final String weight;
  final String material;
  final String description;

  /// Web links or photo file names.
  final List<String> photos;
}

class CsvResult {
  CsvResult(this.rows, this.problems);
  final List<CsvRow> rows;
  final List<String> problems;
}

const csvSample = 'name,category,code,weight,material,description,photo\n'
    'Gold Jhumka,Earrings,JH-101,22g,22K Gold,Traditional design,jhumka.jpg\n'
    'Bridal Necklace,Necklaces,NK-205,85g,Gold Plated,,necklace1.jpg|necklace2.jpg\n';

/// Splits CSV text into cells. Handles quotes, commas and line breaks inside quotes.
List<List<String>> splitCsv(String text) {
  if (text.startsWith('﻿')) text = text.substring(1);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;

  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    row = <String>[];
  }

  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch != '"') {
        cell.write(ch);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == ',') {
      endCell();
    } else if (ch == '\n') {
      endRow();
    } else if (ch != '\r') {
      cell.write(ch);
    }
  }
  endRow();
  return rows;
}

CsvResult parseProductCsv(String text) {
  final table = splitCsv(text);
  if (table.isEmpty) return CsvResult([], ['The file is empty.']);

  final header = table.first.map((h) => h.toLowerCase().trim()).toList();
  int column(List<String> names) => header.indexWhere(names.contains);
  final name = column(['name', 'product name', 'product']);
  final category = column(['category']);
  if (name == -1 || category == -1) {
    return CsvResult([], ['The first line must have the headings "name" and "category".']);
  }
  final code = column(['code', 'design code', 'design_code']);
  final weight = column(['weight']);
  final material = column(['material']);
  final description = column(['description']);
  final photo = column(['photo', 'photos', 'image']);

  final rows = <CsvRow>[];
  final problems = <String>[];
  for (var i = 1; i < table.length; i++) {
    String at(int c) => c == -1 || c >= table[i].length ? '' : table[i][c];
    if (at(name).isEmpty || at(category).isEmpty) {
      problems.add('Row ${i + 1}: name or category is missing, so it was skipped.');
      continue;
    }
    rows.add(CsvRow(
      line: i + 1,
      name: at(name),
      category: at(category),
      code: at(code),
      weight: at(weight),
      material: at(material),
      description: at(description),
      photos: at(photo).split('|').map((p) => p.trim()).where((p) => p.isNotEmpty).toList(),
    ));
  }
  return CsvResult(rows, problems);
}
