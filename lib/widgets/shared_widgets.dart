import 'package:flutter/material.dart';

// ==========================================
// 1. UNIVERSAL GRADE CONVERTER
// ==========================================
String getLetterGrade(dynamic rawScore) {
  if (rawScore == null) return 'C';

  String scoreStr = rawScore.toString().toUpperCase();

  if (scoreStr.contains('A+')) return 'A+';
  if (scoreStr.contains('A')) return 'A';
  if (scoreStr.contains('B')) return 'B';
  if (scoreStr.contains('C')) return 'C';
  if (scoreStr.contains('D')) return 'D';

  String s = scoreStr;
  if (s.contains('/')) s = s.split('/')[0];
  s = s.replaceAll(RegExp(r'[^0-9]'), '');

  int parsedScore = int.tryParse(s) ?? 0;

  if (parsedScore >= 90) return 'A+';
  if (parsedScore >= 80) return 'A';
  if (parsedScore >= 70) return 'B';
  if (parsedScore >= 60) return 'C';
  return 'D';
}

// ==========================================
// 2. NEW: CRASH-PROOF NETWORK IMAGE WIDGET
// ==========================================
class SafeNetworkImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;

  const SafeNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return _buildFallback();

    return Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: fit,
      // Prevents HandshakeException / 404 from breaking the UI!
      errorBuilder: (context, error, stackTrace) {
        return _buildFallback();
      },
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          width: width,
          height: height,
          color: Colors.grey[100],
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF78B894)),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFallback() {
    return Container(
      width: width,
      height: height,
      color: Colors.grey[200],
      child: const Center(
        child: Icon(Icons.restaurant, color: Colors.grey, size: 28),
      ),
    );
  }
}

// ==========================================
// 3. FEATURED RECIPE CARD
// ==========================================
class FeaturedRecipeCard extends StatelessWidget {
  final String title;
  final String image;
  final String score;
  final String time;
  final String? calories;
  final String? subtitle;
  final String? tag;
  final bool isLarge;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback? onFavoriteTap;

  const FeaturedRecipeCard({
    super.key,
    required this.title,
    required this.image,
    required this.score,
    required this.time,
    this.calories,
    this.subtitle,
    this.tag,
    this.isLarge = false,
    this.isSaved = false,
    required this.onTap,
    this.onFavoriteTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: isLarge ? double.infinity : 240,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 10, spreadRadius: 1)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                // FIX: Uses SafeNetworkImage!
                SafeNetworkImage(
                  imageUrl: image,
                  height: isLarge ? 180 : 140,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
                Positioned(top: 12, left: 12, child: HealthBadge(score: score)),
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: onFavoriteTap,
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: Colors.white,
                      child: Icon(
                        isSaved ? Icons.favorite : Icons.favorite_border,
                        size: 16,
                        color: isSaved ? Colors.red : Colors.grey,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!, style: const TextStyle(color: Colors.grey, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.timer, size: 14, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(time, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                      if (calories != null) ...[
                        const SizedBox(width: 12),
                        const Icon(Icons.local_fire_department, size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(calories!, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                      ]
                    ],
                  ),
                  if (tag != null) ...[
                    const SizedBox(height: 8),
                    Text(tag!, style: const TextStyle(color: Color(0xFF78B894), fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 4. HEALTH BADGE
// ==========================================
class HealthBadge extends StatelessWidget {
  final String score;
  final bool isText;
  const HealthBadge({super.key, required this.score, this.isText = false});

  @override
  Widget build(BuildContext context) {
    final String grade = getLetterGrade(score);
    final String displayText = isText ? 'Score: $grade' : grade;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFFE2F0E8), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_user, size: 14, color: Color(0xFF78B894)),
          const SizedBox(width: 4),
          Text(displayText, style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

// ==========================================
// 5. CATEGORY PILL
// ==========================================
class CategoryPill extends StatelessWidget {
  final String title;
  final bool isActive;
  final VoidCallback? onTap;

  const CategoryPill({super.key, required this.title, this.isActive = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF78B894) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isActive ? const Color(0xFF78B894) : Colors.grey.shade300),
        ),
        child: Text(title, style: TextStyle(color: isActive ? Colors.white : Colors.black87, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

// ==========================================
// 6. POPULAR RECIPE TILE
// ==========================================
class PopularRecipeTile extends StatelessWidget {
  final String title, subtitle, time, tag, image, score;
  final VoidCallback? onTap;

  const PopularRecipeTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.tag,
    required this.image,
    required this.score,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              // FIX: Uses SafeNetworkImage so HandshakeException never breaks the tile!
              child: SafeNetworkImage(imageUrl: image, width: 80, height: 80, fit: BoxFit.cover),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15), overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 8),
                      HealthBadge(score: score),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(time, style: const TextStyle(color: Color(0xFF78B894), fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(tag, style: const TextStyle(color: Colors.grey, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 7. OTHER SHARED WIDGETS
// ==========================================
class ActiveChip extends StatelessWidget {
  final String label;
  const ActiveChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label, style: const TextStyle(color: Color(0xFF163329), fontWeight: FontWeight.w600)),
      backgroundColor: const Color(0xFFE2F0E8),
      deleteIcon: const Icon(Icons.close, size: 16, color: Color(0xFF163329)),
      onDeleted: () {},
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.transparent)),
    );
  }
}

class MacroItem extends StatelessWidget {
  final String value, label;
  final IconData icon;
  const MacroItem({super.key, required this.value, required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.grey, size: 20),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }
}

class IngredientTile extends StatelessWidget {
  final String name, amount;
  const IngredientTile({super.key, required this.name, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, color: Color(0xFF78B894), size: 20),
          const SizedBox(width: 10),
          Expanded(
            flex: 5,
            child: Text(name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.remove_circle_outline, color: Colors.grey, size: 20),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    amount,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.add_circle_outline, color: Color(0xFF78B894), size: 20),
              ],
            ),
          )
        ],
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String username;
  final double radius;

  const UserAvatar({
    super.key,
    required this.avatarUrl,
    required this.username,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    String initial = username.isNotEmpty ? username[0].toUpperCase() : 'U';
    final bool hasAvatar = avatarUrl != null && avatarUrl!.isNotEmpty;

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF0288D1),
      backgroundImage: hasAvatar ? NetworkImage(avatarUrl!) : null,
      // Safely catches avatar network errors without crashing
      onBackgroundImageError: hasAvatar ? (_, __) {} : null,
      child: !hasAvatar
          ? Text(initial, style: TextStyle(color: Colors.white, fontSize: radius * 0.8, fontWeight: FontWeight.w500))
          : null,
    );
  }
}