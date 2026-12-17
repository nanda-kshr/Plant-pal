import 'package:flutter/material.dart';

/// Smooth combined slide + fade route transition.
Route<T> smoothSlideRoute<T>(
  Widget page, {
  bool fromLeft = false,
  Duration duration = const Duration(milliseconds: 320),
}) {
  final beginOffset = Offset(fromLeft ? -0.18 : 0.18, 0.0);
  return PageRouteBuilder<T>(
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
