import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

typedef SpanTap = void Function(String text);

class HighlightConfig {
  SpanTap spanTap;
  TextStyle? style;

  HighlightConfig(this.spanTap, this.style);
}

class HighlightText extends StatefulWidget {
  final String text;
  final Map<RegExp, HighlightConfig> highlightMap;
  final TextStyle? style;
  final int? maxLines;

  const HighlightText({super.key, required this.text, this.maxLines, required this.highlightMap, this.style});

  @override
  State<StatefulWidget> createState() {
    return HighlightTextState();
  }
}

class _Hit {
  final int start, end;
  final String text;
  final SpanTap tap;
  final TextStyle? style;

  _Hit(this.start, this.end, this.text, this.tap, this.style);
}

class HighlightTextState extends State<HighlightText> {
  @override
  Widget build(BuildContext context) {
    // 1. 收集所有命中区间
    final hits = <_Hit>[];
    for (final entry in widget.highlightMap.entries) {
      for (final m in entry.key.allMatches(widget.text)) {
        if (m.start != m.end) {
          // 跳过空匹配
          hits.add(_Hit(m.start, m.end, widget.text.substring(m.start, m.end), entry.value.spanTap, entry.value.style));
        }
      }
    }
    if (hits.isEmpty) return Text(widget.text, style: widget.style);

    // 2. 按起点排序，去重叠（先到先得，避免嵌套区间打架）
    hits.sort((a, b) => a.start.compareTo(b.start));
    final merged = <_Hit>[];
    for (final h in hits) {
      final last = merged.isEmpty ? null : merged.last;
      if (last != null && h.start < last.end) continue; // 与上一个重叠，丢弃
      merged.add(h);
    }

    // 3. 按区间拼 spans
    final spans = <TextSpan>[];
    int cursor = 0;
    for (final h in merged) {
      if (h.start > cursor) {
        spans.add(TextSpan(text: widget.text.substring(cursor, h.start), style: widget.style));
      }
      spans.add(TextSpan(text: h.text, style: h.style, recognizer: TapGestureRecognizer()..onTap = () => h.tap(h.text)));
      cursor = h.end;
    }
    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor), style: widget.style));
    }
    return RichText(
      maxLines: widget.maxLines,
      overflow: TextOverflow.fade,
      text: TextSpan(style: widget.style, children: spans),
    );
  }
}
