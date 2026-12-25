import 'dart:math' as math;
import 'package:flutter/material.dart';

class ThreeDotsLoader extends StatefulWidget {
  const ThreeDotsLoader({
    super.key,
    this.color = Colors.white,
    this.size = 8.0,
    this.spacing = 4.0,
    this.duration = const Duration(milliseconds: 1200),
  });

  final Color color;
  final double size;
  final double spacing;
  final Duration duration;

  @override
  State<ThreeDotsLoader> createState() => _ThreeDotsLoaderState();
}

class _ThreeDotsLoaderState extends State<ThreeDotsLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            // Calculate a staggered delay for each dot
            final double phase = (index / 3.0);
            final double progress = (_controller.value + phase) % 1.0;
            
            // Map the periodic progression to a smooth sine wave
            final double angle = progress * 2.0 * math.pi;
            final double sineValue = math.sin(angle);
            
            // Adjust scale and opacity smoothly based on the sine wave
            final double scale = 1.0 + (sineValue * 0.25);
            final double opacity = 0.65 + (sineValue * 0.35);

            return Opacity(
              opacity: opacity.clamp(0.3, 1.0),
              child: Transform.scale(
                scale: scale.clamp(0.6, 1.4),
                child: child,
              ),
            );
          },
          child: Container(
            width: widget.size,
            height: widget.size,
            margin: EdgeInsets.symmetric(horizontal: widget.spacing),
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
          ),
        );
      }),
    );
  }
}
