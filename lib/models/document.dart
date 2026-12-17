/// Filter, der auf eine gescannte Seite angewendet werden kann.
enum PageFilter {
  original('Original'),
  enhanced('Verbessert'),
  grayscale('Graustufen'),
  blackWhite('Schwarzweiß');

  const PageFilter(this.label);

  final String label;

  static PageFilter fromName(String? name) =>
      PageFilter.values.firstWhere((f) => f.name == name, orElse: () => PageFilter.original);
}

/// Eine einzelne Seite eines Dokuments.
///
/// [originalFile] ist das unveränderte Bild aus dem Scanner, [renderedFile]
/// das daraus berechnete Bild mit Filter und Drehung. Beide Pfade sind
/// relativ zum Dokumentverzeichnis.
class ScanPage {
  ScanPage({
    required this.id,
    required this.originalFile,
    required this.renderedFile,
    this.filter = PageFilter.original,
    this.rotation = 0,
    this.crop,
    this.ocrText,
    this.ocrFile,
  });

  factory ScanPage.fromJson(Map<String, dynamic> json) => ScanPage(
    id: json['id'] as String,
    originalFile: json['originalFile'] as String,
    renderedFile: json['renderedFile'] as String,
    filter: PageFilter.fromName(json['filter'] as String?),
    rotation: (json['rotation'] as int? ?? 0) % 4,
    crop: (json['crop'] as List<dynamic>?)?.map((e) => (e as num).toDouble()).toList(),
    ocrText: json['ocrText'] as String?,
    ocrFile: json['ocrFile'] as String?,
  );

  final String id;
  final String originalFile;
  String renderedFile;
  PageFilter filter;

  /// Drehung in Vierteldrehungen im Uhrzeigersinn (0–3).
  int rotation;

  /// Zuschnitt als 8 relative Koordinaten (oben links, oben rechts,
  /// unten rechts, unten links), bezogen auf das Original. `null` = ganzes Bild.
  List<double>? crop;

  /// Zuletzt erkannter Text (für die Volltextsuche).
  String? ocrText;

  /// Datei mit Zeilenpositionen der Texterkennung (für durchsuchbare PDFs),
  /// relativ zum Dokumentverzeichnis.
  String? ocrFile;

  Map<String, dynamic> toJson() => {
    'id': id,
    'originalFile': originalFile,
    'renderedFile': renderedFile,
    'filter': filter.name,
    'rotation': rotation,
    if (crop != null) 'crop': crop,
    if (ocrText != null) 'ocrText': ocrText,
    if (ocrFile != null) 'ocrFile': ocrFile,
  };
}

/// Ein Dokument aus einer oder mehreren Seiten.
class ScanDocument {
  ScanDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    List<ScanPage>? pages,
  }) : pages = pages ?? [];

  factory ScanDocument.fromJson(Map<String, dynamic> json) => ScanDocument(
    id: json['id'] as String,
    name: json['name'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    pages: (json['pages'] as List<dynamic>? ?? [])
        .map((e) => ScanPage.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  final String id;
  String name;
  final DateTime createdAt;
  DateTime updatedAt;
  final List<ScanPage> pages;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'pages': pages.map((p) => p.toJson()).toList(),
  };
}
