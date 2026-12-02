import 'package:flutter/material.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/screens/community_recipe_detail_screen.dart';

class AllRecipesScreen extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> recipes;

  const AllRecipesScreen({super.key, required this.title, required this.recipes});

  @override
  State<AllRecipesScreen> createState() => _AllRecipesScreenState();
}

class _AllRecipesScreenState extends State<AllRecipesScreen> {
  String _selectedCuisine = 'All';
  final List<String> _cuisines = [
    'All',
    'Malaysian',
    'Malay',
    'Chinese',
    'Indian',
    'Western',
    'Asian Fusion',
    'Other',
  ];

  @override
  Widget build(BuildContext context) {
    // Filter recipes by the selected cuisine pill
    final filteredList = _selectedCuisine == 'All'
        ? widget.recipes
        : widget.recipes.where((r) => (r['cuisine'] ?? 'Malaysian') == _selectedCuisine).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9F8),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        title: Text(widget.title, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // --- NEW: CUISINE FILTER PILLS ---
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: _cuisines.map((cuisine) {
                return CategoryPill(
                  title: cuisine,
                  isActive: _selectedCuisine == cuisine,
                  onTap: () => setState(() => _selectedCuisine = cuisine),
                );
              }).toList(),
            ),
          ),

          // --- FILTERED RECIPES LIST ---
          Expanded(
            child: filteredList.isEmpty
                ? Center(
              child: Text(
                _selectedCuisine == 'All'
                    ? 'No recipes found.'
                    : 'No $_selectedCuisine recipes found.',
                style: const TextStyle(color: Colors.grey),
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: filteredList.length,
              itemBuilder: (context, index) {
                final recipe = filteredList[index];
                final username = recipe['users']?['username'] ?? 'Anonymous Chef';
                final cuisine = recipe['cuisine'] ?? 'Malaysian';

                String dynamicTag = '$cuisine • By $username';
                if ((recipe['sodium_level'] ?? 999) <= 300) dynamicTag += ' • Low Sodium';
                else if ((recipe['calories'] ?? 999) <= 400) dynamicTag += ' • Low Calorie';

                return PopularRecipeTile(
                  title: recipe['title'] ?? 'Unknown Recipe',
                  score: '${recipe['health_score'] ?? 0}',
                  subtitle: recipe['description'] ?? 'No description provided.',
                  time: '${recipe['prep_time'] ?? 0} mins',
                  tag: dynamicTag,
                  image: recipe['image_url'] ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=200&auto=format&fit=crop',
                  onTap: () {
                    final rawId = recipe['recipe_id'];
                    if (rawId != null) {
                      final safeId = rawId is int ? rawId : int.tryParse(rawId.toString()) ?? 0;
                      Navigator.push(context, MaterialPageRoute(builder: (_) => CommunityRecipeDetailScreen(recipeId: safeId)));
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}