import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/features/posts/widgets/link_card.dart';

final _tokens = RegExp(r'(@[a-z0-9._]{3,30})|(https?://[^\s]+)');

/// Caption text with highlighted @mentions and tappable URLs. Long captions
/// collapse behind "more" when [maxLines] is set.
class RichCaption extends StatefulWidget {
  final String text;
  final double fontSize;
  final int? maxLines;

  const RichCaption(
    this.text, {
    super.key,
    this.fontSize = 15,
    this.maxLines,
  });

  @override
  State<RichCaption> createState() => _RichCaptionState();
}

class _RichCaptionState extends State<RichCaption> {
  final _recognizers = <TapGestureRecognizer>[];
  bool _expanded = false;

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  List<InlineSpan> _spans(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final spans = <InlineSpan>[];
    var last = 0;
    for (final match in _tokens.allMatches(widget.text)) {
      if (match.start > last) {
        spans.add(TextSpan(text: widget.text.substring(last, match.start)));
      }
      final token = match.group(0)!;
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: token,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );
      } else {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => openUrl(context, token);
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: token,
            recognizer: recognizer,
            style: const TextStyle(color: AppColors.accent),
          ),
        );
      }
      last = match.end;
    }
    if (last < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(last)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: widget.fontSize,
      height: 1.4,
      color: context.foreground,
    );
    final span = TextSpan(style: style, children: _spans(context));
    final maxLines = widget.maxLines;
    if (maxLines == null || _expanded) return Text.rich(span);

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: span,
          maxLines: maxLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        if (!painter.didExceedMaxLines) return Text.rich(span);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              span,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
            ),
            GestureDetector(
              onTap: () => setState(() => _expanded = true),
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'more',
                  style: TextStyle(color: context.muted, fontSize: 14),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
