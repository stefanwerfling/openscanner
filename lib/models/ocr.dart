/// A recognized line of text with its position relative (0–1) to the page image.
class OcrLine {
  const OcrLine({
    required this.text,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  factory OcrLine.fromJson(Map<String, dynamic> json) => OcrLine(
    text: json['t'] as String,
    left: (json['l'] as num).toDouble(),
    top: (json['y'] as num).toDouble(),
    width: (json['w'] as num).toDouble(),
    height: (json['h'] as num).toDouble(),
  );

  final String text;
  final double left;
  final double top;
  final double width;
  final double height;

  Map<String, dynamic> toJson() => {'t': text, 'l': left, 'y': top, 'w': width, 'h': height};
}

/// Text recognition result for one page.
class PageOcr {
  const PageOcr({required this.text, required this.lines});

  factory PageOcr.fromJson(Map<String, dynamic> json) => PageOcr(
    text: json['text'] as String,
    lines: (json['lines'] as List<dynamic>)
        .map((e) => OcrLine.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  final String text;
  final List<OcrLine> lines;

  Map<String, dynamic> toJson() => {'text': text, 'lines': lines.map((l) => l.toJson()).toList()};
}
