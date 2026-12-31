import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'dart:math' as math;
import 'package:flutter/material.dart';


class OscillatingBackground extends StatefulWidget {
  final Widget child;

  const OscillatingBackground({super.key, required this.child});

  @override
  State<OscillatingBackground> createState() => _OscillatingBackgroundState();
}

class _OscillatingBackgroundState extends State<OscillatingBackground> 
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  // Define your two target colors here
  final Color _colorA = const Color.fromARGB(255, 9, 116, 27);
  final Color _colorB = const Color.fromARGB(255, 205, 133, 63);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat(reverse: true);

    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutSine,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final currentColor = Color.lerp(_colorA, _colorB, _animation.value);

        return Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center, 
              radius: 3.5,
              colors: [
                currentColor!, 
                const Color.fromARGB(255, 255, 255, 255),  
              ],
            ),
          ),
          child: widget.child, 
        );
      },
    );
  }
}
