import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 展示“思考过程”的加载动画。
/// 默认使用 [ColorScheme.primary] 作为主色。
class ThinkingLoader extends StatefulWidget {
  const ThinkingLoader({
    super.key,
    this.text = '思考中...',
    this.dotCount = 3,
    this.dotSize = 9,
    this.dotSpacing = 6,
    this.color,
    this.showText = true,
    this.style,
  });

  /// 文字内容，传 null 时只显示跳动圆点
  final String text;
  final int dotCount;
  final double dotSize;
  final double dotSpacing;

  /// 覆盖默认的 primary 颜色
  final Color? color;
  final bool showText;
  final TextStyle? style;

  @override
  State<ThinkingLoader> createState() => _ThinkingLoaderState();
}

class _ThinkingLoaderState extends State<ThinkingLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.color ?? theme.colorScheme.primary;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final phase = _controller.value;

          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 三个依次脉冲的圆点
              for (var i = 0; i < widget.dotCount; i++)
                Padding(
                  padding: EdgeInsets.only(right: i == widget.dotCount - 1 ? 0 : widget.dotSpacing),
                  child: _PulsingDot(t: (phase + i / widget.dotCount) % 1.0, size: widget.dotSize, color: color),
                ),

              // 呼吸文字
              if (widget.showText) ...[
                const SizedBox(width: 10),
                Opacity(
                  opacity: 0.55 + 0.45 * (0.5 - 0.5 * math.cos(phase * 2 * math.pi)),
                  child: Text(
                    widget.text,
                    style: widget.style ?? theme.textTheme.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// 单个脉冲圆点
class _PulsingDot extends StatelessWidget {
  const _PulsingDot({required this.t, required this.size, required this.color});

  /// 0.0 ~ 1.0 的相位
  final double t;
  final double size;
  final Color color;

  static const double _minScale = 0.55;
  static const double _maxScale = 1.25;
  static const double _minOpacity = 0.35;

  @override
  Widget build(BuildContext context) {
    final bool rising = t < 0.5;

    final double p = rising ? Curves.easeOutCubic.transform(t / 0.5) : Curves.easeInCubic.transform((t - 0.5) / 0.5);

    final double scale = rising ? _minScale + (_maxScale - _minScale) * p : _maxScale - (_maxScale - _minScale) * p;

    final double opacity = rising ? _minOpacity + (1 - _minOpacity) * p : 1 - (1 - _minOpacity) * p;

    return Opacity(
      opacity: opacity,
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}
