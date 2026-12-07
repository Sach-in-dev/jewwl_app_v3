/// Reads a product list saved as CSV or TSV from Excel or Google Sheets.
library;

class CsvRow {
  CsvRow({
    required this.line,
    required this.name,
    required this.category,
    this.subcategory = '',
    this.code = '',
    this.weight = '',
    this.material = '',
    this.purity = '',
    this.description = '',
    this.photos = const [],
  });

  final int line;
  final String name;
  final String category;
  final String subcategory;
  final String code;
  final String weight;
  final String material;
  final String purity;
  final String description;

  /// Web links or photo file names.
  final List<String> photos;
}

class CsvResult {
  CsvResult(this.rows, this.problems);
  final List<CsvRow> rows;
  final List<String> problems;
}

const csvSample =
    'name,category,code,weight,material,purity,description,photo\n'
    'Gold Jhumka,Earrings,JH-101,22g,22K Gold,22K,Traditional design,jhumka.jpg\n'
    'Bridal Necklace,Necklaces,NK-205,85g,Gold Plated,18K,,necklace1.jpg|necklace2.jpg\n';

/// Detects whether a CSV/TSV text uses comma, semicolon, or tab as delimiter.
String _detectDelimiter(String text) {
  final firstLineEnd = text.indexOf('\n');
  final header = (firstLineEnd == -1 ? text : text.substring(0, firstLineEnd))
      .replaceAll('\r', '');

  int countUnquoted(String sep) {
    var count = 0;
    var quoted = false;
    for (var i = 0; i < header.length; i++) {
      final ch = header[i];
      if (ch == '"') {
        quoted = !quoted;
      } else if (!quoted && ch == sep) {
        count++;
      }
    }
    return count;
  }

  final tabs = countUnquoted('\t');
  final semis = countUnquoted(';');
  final commas = countUnquoted(',');
  if (tabs > commas && tabs >= semis) return '\t';
  if (semis > commas) return ';';
  return ',';
}

/// Splits CSV/TSV text into cells. Handles quotes, delimiters and line breaks inside quotes.
List<List<String>> splitCsv(String text, {String? delimiter}) {
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  if (text.trim().isEmpty) return [];

  final sep = delimiter ?? _detectDelimiter(text);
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
    } else if (ch == sep) {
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

/// Normalizes a photo entry (trims whitespace and converts Google Drive share links).
String normalizePhotoRef(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return value;

  // Convert Google Drive "file/d/<id>/view" links to direct image links.
  final driveFile = RegExp(r'drive\.google\.com/file/d/([^/?#]+)').firstMatch(value);
  if (driveFile != null) {
    return 'https://drive.google.com/uc?export=view&id=${driveFile.group(1)}';
  }
  final driveOpen = RegExp(r'drive\.google\.com/open\?id=([^&#]+)').firstMatch(value);
  if (driveOpen != null) {
    return 'https://drive.google.com/uc?export=view&id=${driveOpen.group(1)}';
  }
  return value;
}

List<String> _parsePhotos(String cell) {
  final trimmed = cell.trim();
  if (trimmed.isEmpty) return const [];
  if (trimmed.startsWith('data:')) return [trimmed];

  return trimmed
      .split(RegExp(r'[|;,]'))
      .map(normalizePhotoRef)
      .where((p) => p.isNotEmpty)
      .toList();
}

CsvResult parseProductCsv(String text) {
  final table = splitCsv(text);
  if (table.isEmpty) return CsvResult([], ['The file is empty.']);

  final header = table.first
      .map((h) => h.toLowerCase().trim().replaceAll(RegExp(r'[\s_]+'), ' '))
      .toList();
  int column(List<String> names) => header.indexWhere(names.contains);

  final name = column([
    'name',
    'product name',
    'title',
    'product',
    'item name',
    'design name',
  ]);
  final category = column([
    'category',
    'categories',
    'collection',
    'product category',
  ]);
  if (name == -1 || category == -1) {
    return CsvResult(
      [],
      ['The first line must have the headings "name" and "category".'],
    );
  }

  final subcategory = column(['subcategory', 'sub category', 'sub-category']);
  final code = column([
    'code',
    'design code',
    'sku',
    'design no',
    'design number',
    'item code',
    'model',
  ]);
  final weight = column(['weight', 'gross weight', 'net weight', 'wt']);
  final material = column(['material', 'metal', 'finish', 'base material']);
  final purity = column(['purity', 'karat', 'carat']);
  final description = column([
    'description',
    'desc',
    'details',
    'short description',
    'notes',
  ]);
  final photo = column([
    'photo',
    'photos',
    'image',
    'images',
    'image url',
    'image urls',
    'picture',
    'pictures',
    'img',
  ]);

  final rows = <CsvRow>[];
  final problems = <String>[];
  for (var i = 1; i < table.length; i++) {
    String at(int c) => c == -1 || c >= table[i].length ? '' : table[i][c];
    final rowName = at(name);
    final rowCat = at(category);
    if (rowName.isEmpty || rowCat.isEmpty) {
      problems.add('Row ${i + 1}: name or category is missing, so it was skipped.');
      continue;
    }
    rows.add(CsvRow(
      line: i + 1,
      name: rowName,
      category: rowCat,
      subcategory: at(subcategory),
      code: at(code),
      weight: at(weight),
      material: at(material),
      purity: at(purity),
      description: at(description),
      photos: _parsePhotos(at(photo)),
    ));
  }
  return CsvResult(rows, problems);
}
