import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class UnitBox extends StatelessWidget {
  const UnitBox(this.unit, {super.key});

  final String unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFDDE9DE)),
      ),
      child: Text(
        unit,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF25352A),
        ),
      ),
    );
  }
}