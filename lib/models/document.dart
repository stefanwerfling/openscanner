/// Filter that can be applied to a scanned page. Display names are
/// localized, see `PageFilterLabel`.
enum PageFilter {
  original,
  enhanced,
  grayscale,
  blackWhite;

  static PageFilter fromName(String? name) =>
      PageFilter.values.firstWhere((f) => f.name == name, orElse: () => PageFilter.original);
}

/// A single page of a document.
///
/// [originalFile] is the unmodified image from the scanner, [renderedFile]
/// the image computed from it with filter and rotation. Both paths are
/// relative to the document directory.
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

  /// Rotation in clockwise quarter turns (0–3).
  int rotation;

  /// Crop as 8 relative coordinates (top left, top right, bottom right,
  /// bottom left) on the original. `null` = whole image.
  List<double>? crop;

  /// Most recently recognized text (for full-text search).
  String? ocrText;

  /// File with the line positions from text recognition (for searchable
  /// PDFs), relative to the document directory.
  String? ocrFile;

  /// Text from the (optional) AI recognition.
  String? aiText;

  /// Overlaid images (e.g. signatures), composited after the filter.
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

/// A document consisting of one or more pages.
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

  /// Folder containing the document; `null` = top level.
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

/// A folder for grouping documents (one level).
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

/// An image placed on the page (e.g. a signature). Position and width are
/// relative (0–1) to the finished page; the height follows from the image's
/// aspect ratio. [file] is relative to the document directory.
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
