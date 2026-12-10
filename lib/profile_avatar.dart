import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ProfileAvatar extends StatelessWidget {
  final String imageUrl;
  final String frame;
  final double radius;

  const ProfileAvatar({
    super.key,
    required this.imageUrl,
    required this.frame,
    this.radius = 35,
  });

  @override
  Widget build(BuildContext context) {
    Widget avatar;
    if (imageUrl.isEmpty) {
      avatar = CircleAvatar(
        radius: radius,
        backgroundColor: Colors.grey.shade200,
        child: Icon(Icons.person, size: radius, color: Colors.grey.shade400),
      );
    } else {
      ImageProvider imageProvider;
      if (kIsWeb) {
        imageProvider = NetworkImage(imageUrl);
      } else if (imageUrl.startsWith('http')) {
        imageProvider = NetworkImage(imageUrl);
      } else {
        imageProvider = FileImage(File(imageUrl));
      }

      avatar = CircleAvatar(
        radius: radius,
        backgroundImage: imageProvider,
      );
    }

    switch (frame) {
      case 'gold':
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFFFFF176), Color(0xFFFFB300), Color(0xFFFF6F00)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.orangeAccent,
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
          child: avatar,
        );
      case 'silver':
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFFF5F5F5), Color(0xFFBDBDBD), Color(0xFF757575)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x669E9E9E),
                blurRadius: 6,
                spreadRadius: 1,
              ),
            ],
          ),
          child: avatar,
        );
      case 'bronze':
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFFE09F60), Color(0xFFCD7F32), Color(0xFF8B4513)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: avatar,
        );
      case 'neon':
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFF00F5FF), Color(0xFF7C3AED), Color(0xFFFF00E5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x8800F5FF),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: avatar,
        );
      case 'minimal':
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF5442F5), width: 2.5),
          ),
          child: avatar,
        );
      case 'emerald':
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFF6EE7B7), Color(0xFF10B981), Color(0xFF047857)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x8010B981),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: avatar,
        );
      case 'diamond':
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFFE0F2FE), Color(0xFF38BDF8), Color(0xFF818CF8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x8838BDF8),
                blurRadius: 10,
                spreadRadius: 1.5,
              ),
            ],
          ),
          child: avatar,
        );
      case 'legendary':
        return Container(
          padding: const EdgeInsets.all(4.5),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                Color(0xFFFFD700),
                Color(0xFFEC4899),
                Color(0xFF8B5CF6),
                Color(0xFF06B6D4),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x99EC4899),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: avatar,
        );
      case 'none':
      default:
        return avatar;
    }
  }
}
