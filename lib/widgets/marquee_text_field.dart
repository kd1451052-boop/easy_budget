import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Displays a single line of text that automatically scrolls horizontally (marquee)
/// ONLY when [animate] is true AND the text is wider than its available box width.
/// Short text that fits inside the box stays completely static.
class AutoScrollMarqueeText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final bool animate;
  final double? maxWidth;

  const AutoScrollMarqueeText({
    super.key,
    required this.text,
    this.style,
    required this.animate,
    this.maxWidth,
  });

  @override
  State<AutoScrollMarqueeText> createState() => _AutoScrollMarqueeTextState();
}

class _AutoScrollMarqueeTextState extends State<AutoScrollMarqueeText> {
  final ScrollController _scrollController = ScrollController();
  int _runToken = 0;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startLoop());
    }
  }

  @override
  void didUpdateWidget(covariant AutoScrollMarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate || widget.text != oldWidget.text) {
      _runToken++;
      if (widget.animate) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _startLoop());
      } else {
        _resetScroll();
      }
    }
  }

  void _resetScroll() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _startLoop() async {
    final int token = ++_runToken;
    while (mounted && widget.animate && token == _runToken) {
      await Future<void>.delayed(const Duration(milliseconds: 550));
      if (!mounted || !widget.animate || token != _runToken) return;
      if (!_scrollController.hasClients) return;

      final double maxExtent = _scrollController.position.maxScrollExtent;
      // Only scroll if the text genuinely overflows the box.
      if (maxExtent <= 2.0) return;

      final int forwardMs = ((maxExtent / 42.0) * 1000).round().clamp(
        900,
        12000,
      );
      try {
        await _scrollController.animateTo(
          maxExtent,
          duration: Duration(milliseconds: forwardMs),
          curve: Curves.linear,
        );
      } catch (_) {
        return;
      }

      if (!mounted || !widget.animate || token != _runToken) return;
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      if (!mounted || !widget.animate || token != _runToken) return;
      if (!_scrollController.hasClients) return;

      final int backMs = ((maxExtent / 90.0) * 1000).round().clamp(400, 3500);
      try {
        await _scrollController.animateTo(
          0.0,
          duration: Duration(milliseconds: backMs),
          curve: Curves.easeOut,
        );
      } catch (_) {
        return;
      }
    }
  }

  @override
  void dispose() {
    _runToken++;
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = widget.style ?? DefaultTextStyle.of(context).style;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : (widget.maxWidth ?? double.infinity);

        if (!availableWidth.isFinite) {
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: effectiveStyle,
          );
        }

        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: effectiveStyle),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();

        final bool overflows = painter.width > availableWidth + 2.0;

        if (!overflows || !widget.animate) {
          return SizedBox(
            width: overflows ? availableWidth : null,
            child: Text(
              widget.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: effectiveStyle,
            ),
          );
        }

        return SizedBox(
          width: availableWidth,
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                widget.text,
                maxLines: 1,
                softWrap: false,
                style: effectiveStyle,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A [TextField] wrapper that automatically scrolls overflowing [labelText] and/or
/// [hintText] horizontally once the user taps/focuses the field, so long placeholder
/// or label text is completely readable without cramping.
/// Short labels and hints that already fit inside the box remain static.
class MarqueeTextField extends StatefulWidget {
  final TextEditingController controller;
  final String? labelText;
  final String? hintText;
  final String? prefixText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool filled;
  final Color? fillColor;
  final bool isDense;
  final EdgeInsetsGeometry? contentPadding;
  final InputBorder? border;

  const MarqueeTextField({
    super.key,
    required this.controller,
    this.labelText,
    this.hintText,
    this.prefixText,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.filled = false,
    this.fillColor,
    this.isDense = false,
    this.contentPadding,
    this.border,
  });

  @override
  State<MarqueeTextField> createState() => _MarqueeTextFieldState();
}

class _MarqueeTextFieldState extends State<MarqueeTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant MarqueeTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  void _onFocusChanged() {
    if (!mounted) return;
    if (_isFocused != _focusNode.hasFocus) {
      setState(() {
        _isFocused = _focusNode.hasFocus;
      });
    }
  }

  void _onTextChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hintColor = theme.hintColor;
    final hintStyle = (theme.textTheme.bodyLarge ?? const TextStyle(fontSize: 16))
        .copyWith(color: hintColor);

    final bool hasLabel =
        widget.labelText != null && widget.labelText!.isNotEmpty;
    final bool hasHint = widget.hintText != null && widget.hintText!.isNotEmpty;
    final bool showCustomHintOverlay =
        hasHint && widget.controller.text.isEmpty && (!hasLabel || _isFocused);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double fieldWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 64;

        final EdgeInsets resolvedPadding =
            (widget.contentPadding ??
                    EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: widget.isDense ? 12 : 16,
                    ))
                .resolve(Directionality.of(context));

        double prefixTextWidth = 0;
        if (widget.prefixText != null && widget.prefixText!.isNotEmpty) {
          final tp = TextPainter(
            text: TextSpan(
              text: widget.prefixText,
              style: theme.textTheme.bodyLarge ?? const TextStyle(fontSize: 16),
            ),
            maxLines: 1,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          prefixTextWidth = tp.width + 2.0;
        }

        final double leftInset =
            (widget.prefixIcon != null ? 48.0 : resolvedPadding.left) +
            prefixTextWidth;
        final double rightInset = widget.suffixIcon != null
            ? 48.0
            : resolvedPadding.right;
        final double labelMaxWidth = _isFocused
            ? ((fieldWidth - 36.0) / 0.75).clamp(80.0, fieldWidth * 1.4)
            : (fieldWidth - (widget.prefixIcon != null ? 64.0 : 32.0)).clamp(
                80.0,
                fieldWidth,
              );

        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              inputFormatters: widget.inputFormatters,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              decoration: InputDecoration(
                label: hasLabel
                    ? AutoScrollMarqueeText(
                        text: widget.labelText!,
                        animate: _isFocused,
                        maxWidth: labelMaxWidth,
                      )
                    : null,
                prefixText: widget.prefixText,
                prefixIcon: widget.prefixIcon,
                suffixIcon: widget.suffixIcon,
                filled: widget.filled,
                fillColor: widget.fillColor,
                isDense: widget.isDense,
                contentPadding: widget.contentPadding,
                border: widget.border,
              ),
            ),
            if (showCustomHintOverlay)
              Positioned.fill(
                child: IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: leftInset,
                      right: rightInset,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AutoScrollMarqueeText(
                        text: widget.hintText!,
                        style: hintStyle,
                        animate: _isFocused,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
