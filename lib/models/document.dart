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
    this.aiText,
    List<PageStamp>? stamps,
  }) : stamps = stamps ?? [];

  factory ScanPage.fromJson(Map<String, dynamic> json) => ScanPage(
    id: json['id'] as String,
    originalFile: json['originalFile'] as String,
    renderedFile: json['renderedFile'] as String,
    filter: PageFilter.fromName(json['filter'] as String?),
    rotation: (json['rotation'] as int? ?? 0) % 4,
    crop: (json['crop'] as List<dynamic>?)?.map((e) => (e as num).toDouble()).toList(),
    ocrText: json['ocrText'] as String?,
    ocrFile: json['ocrFile'] as String?,
    aiText: json['aiText'] as String?,
    stamps: (json['stamps'] as List<dynamic>? ?? [])
        .map((e) => PageStamp.fromJson(e as Map<String, dynamic>))
        .toList(),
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

  /// Text aus der (optionalen) KI-Erkennung.
  String? aiText;

  /// Aufgelegte Bilder (z. B. Unterschriften), werden nach dem Filter
  /// eingerechnet.
  final List<PageStamp> stamps;

  Map<String, dynamic> toJson() => {
    'id': id,
    'originalFile': originalFile,
    'renderedFile': renderedFile,
    'filter': filter.name,
    'rotation': rotation,
    if (crop != null) 'crop': crop,
    if (ocrText != null) 'ocrText': ocrText,
    if (ocrFile != null) 'ocrFile': ocrFile,
    if (aiText != null) 'aiText': aiText,
    if (stamps.isNotEmpty) 'stamps': stamps.map((st) => st.toJson()).toList(),
  };
}

/// Ein Dokument aus einer oder mehreren Seiten.
class ScanDocument {
  ScanDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.folderId,
    List<ScanPage>? pages,
  }) : pages = pages ?? [];

  factory ScanDocument.fromJson(Map<String, dynamic> json) => ScanDocument(
    id: json['id'] as String,
    name: json['name'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    folderId: json['folderId'] as String?,
    pages: (json['pages'] as List<dynamic>? ?? [])
        .map((e) => ScanPage.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  final String id;
  String name;
  final DateTime createdAt;
  DateTime updatedAt;

  /// Ordner, in dem das Dokument liegt; `null` = Hauptebene.
  String? folderId;
  final List<ScanPage> pages;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    if (folderId != null) 'folderId': folderId,
    'pages': pages.map((p) => p.toJson()).toList(),
  };
}

/// Ein Ordner zum Gruppieren von Dokumenten (eine Ebene).
class ScanFolder {
  ScanFolder({required this.id, required this.name, required this.createdAt});

  factory ScanFolder.fromJson(Map<String, dynamic> json) => ScanFolder(
    id: json['id'] as String,
    name: json['name'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  final String id;
  String name;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
  };
}

/// Ein auf die Seite gelegtes Bild (z. B. eine Unterschrift). Position und
/// Breite sind relativ (0–1) zur fertigen Seite; die Höhe ergibt sich aus
/// dem Seitenverhältnis des Bildes. [file] ist relativ zum Dokumentverzeichnis.
class PageStamp {
  const PageStamp({required this.file, required this.x, required this.y, required this.width});

  factory PageStamp.fromJson(Map<String, dynamic> json) => PageStamp(
    file: json['file'] as String,
    x: (json['x'] as num).toDouble(),
    y: (json['y'] as num).toDouble(),
    width: (json['w'] as num).toDouble(),
  );

  final String file;
  final double x;
  final double y;
  final double width;

  Map<String, dynamic> toJson() => {'file': file, 'x': x, 'y': y, 'w': width};
}
