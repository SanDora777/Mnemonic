import 'package:flutter/material.dart';
import 'package:mnemonika/app/core/ui_feedback.dart';

class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const TapScale({super.key, required this.child, this.onTap});

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  double _scale = 1;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.98),
      onTapCancel: () => setState(() => _scale = 1),
      onTapUp: (_) => setState(() => _scale = 1),
      onTap: widget.onTap == null
          ? null
          : () {
              uiTapClick(UiClickSound.soft);
              widget.onTap!();
            },
      child: AnimatedScale(
        duration: const Duration(milliseconds: 110),
        scale: _scale,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class AnimatedScoreText extends StatefulWidget {
  final int value;
  final TextStyle style;

  const AnimatedScoreText({super.key, 
    required this.value,
    required this.style,
  });

  @override
  State<AnimatedScoreText> createState() => _AnimatedScoreTextState();
}

class _AnimatedScoreTextState extends State<AnimatedScoreText> {
  int _old = 0;

  @override
  void initState() {
    super.initState();
    _old = widget.value;
  }

  @override
  void didUpdateWidget(covariant AnimatedScoreText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _old = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: _old.toDouble(), end: widget.value.toDouble()),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        return Text(v.round().toString(), style: widget.style);
      },
    );
  }
}

// --- ВИДЖЕТ ПЕРЕКЛЮЧЕНИЯ ТЕМЫ ---
