import 'package:flutter/material.dart';

/// Displays the official Varso website logo.
class VarsoLogo extends StatelessWidget {
  final double? width;
  final double? height;

  const VarsoLogo({super.key, this.width, this.height});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/varso_logo.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Varso - The Heritage Jewellery',
    );
  }
}
