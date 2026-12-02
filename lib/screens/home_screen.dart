import 'package:flutter/material.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/screens/upload_recipe_screen.dart';
import 'package:healthyeah/screens/community_recipe_detail_screen.dart';
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/screens/all_recipes_screen.dart';
import 'package:healthyeah/screens/main_navigation.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _supabaseService = SupabaseService();
  Future<List<Map<String, dynamic>>>? _communityRecipes;

  Map<String, dynamic>? _userProfile;
  String _selectedCategory = 'All';
  final List<String> _categories = [
    'All',
    'Low Sodium',
    'Low Calorie',
    'Vegetarian',
    'Vegan',
    'Top Rated',
  ];

  // NEW: State for Cuisine Filter
  String _selectedCuisine = 'All Cuisines';
  final List<String> _cuisines = [
    'All Cuisines',
    'Malaysian',
    'Malay',
    'Chinese',
    'Indian',
    'Western',
    'Asian Fusion',
    'Other',
  ];

  Set<int> _savedRecipeIds = {};

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() {
      _communityRecipes = _supabaseService.getCommunityRecipes();
    });

    final profile = await _supabaseService.getUserProfile();
    if (mounted) setState(() => _userProfile = profile);

    final savedList = await _supabaseService.getSavedRecipes();
    if (mounted) {
      setState(() {
        _savedRecipeIds = savedList.map<int>((s) => s['recipe_id'] as int).toSet();
      });
    }
  }

  bool _isRecipeRecommendedForProfile(Map<String, dynamic> recipe) {
    if (_userProfile == null) return true;

    String goal = _userProfile!['health_goal'] ?? '';
    String diet = _userProfile!['dietary_preference'] ?? '';

    int sodium = recipe['sodium_level'] ?? 999;
    int calories = recipe['calories'] ?? 999;

    if (goal == 'Hypertension Control' || diet == 'Low-Sodium') {
      if (sodium > 300) return false;
    }
    if (goal == 'Obesity Management' || diet == 'Low-Calorie') {
      if (calories > 400) return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = _userProfile?['avatar_url'];
    final username = _userProfile?['username'] ?? 'User';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9F8),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Selamat Pagi,', style: TextStyle(color: Colors.grey, fontSize: 14)),
            Text(username, style: const TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Color(0xFF163329), size: 28),
            onPressed: () async {
              final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => const UploadRecipeScreen()));
              if (result == true) _refreshData();
            },
          ),
          GestureDetector(
            onTap: () {
              mainNavKey.currentState?.switchTab(3);
            },
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0, left: 8.0),
              child: UserAvatar(
                avatarUrl: avatarUrl,
                username: username,
                radius: 18,
              ),
            ),
          )
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _communityRecipes,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF78B894)));
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red)));
          }

          final allRecipes = snapshot.data ?? [];

          final recommendedRecipes = allRecipes.where(_isRecipeRecommendedForProfile).toList();
          recommendedRecipes.sort((a, b) => (b['health_score'] ?? 0).compareTo(a['health_score'] ?? 0));
          final featuredRecipes = recommendedRecipes.take(3).toList();

          // 1. Filter by Health Category
          List<Map<String, dynamic>> filteredRecipes = allRecipes;
          if (_selectedCategory == 'Low Sodium') {
            filteredRecipes = filteredRecipes.where((r) => (r['sodium_level'] ?? 999) <= 300).toList();
          } else if (_selectedCategory == 'Low Calorie') {
            filteredRecipes = filteredRecipes.where((r) => (r['calories'] ?? 999) <= 400).toList();
          } else if (_selectedCategory == 'Vegetarian') {
            filteredRecipes = filteredRecipes.where((r) => r['is_vegetarian'] == true || r['is_vegan'] == true).toList();
          } else if (_selectedCategory == 'Vegan') {
            filteredRecipes = filteredRecipes.where((r) => r['is_vegan'] == true).toList();
          } else if (_selectedCategory == 'Top Rated') {
            filteredRecipes = filteredRecipes.where((r) => (r['health_score'] ?? 0) >= 90).toList();
          }

          // 2. NEW: Also filter by Selected Cuisine
          if (_selectedCuisine != 'All Cuisines') {
            filteredRecipes = filteredRecipes.where((r) => (r['cuisine'] ?? 'Malaysian') == _selectedCuisine).toList();
          }

          return RefreshIndicator(
            color: const Color(0xFF78B894),
            onRefresh: _refreshData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Recommended for You', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(
                              builder: (_) => AllRecipesScreen(
                                title: 'Recommended for You',
                                recipes: recommendedRecipes,
                              )
                          ));
                        },
                        child: Text('See All', style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  SizedBox(
                    height: 270, // Increased slightly to cleanly fit the cuisine tag
                    child: featuredRecipes.isEmpty
                        ? const Center(child: Text('No recommended recipes yet.', style: TextStyle(color: Colors.grey)))
                        : ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: featuredRecipes.length,
                      itemBuilder: (context, index) {
                        final recipe = featuredRecipes[index];
                        return Padding(
                          padding: const EdgeInsets.only(right: 16.0),
                          child: FeaturedRecipeCard(
                            title: recipe['title'] ?? 'Unknown Recipe',
                            image: recipe['image_url'] ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=200&auto=format&fit=crop',
                            score: '${recipe['health_score'] ?? 0}/100',
                            time: '${recipe['prep_time'] ?? 0} min',
                            calories: '${recipe['calories'] ?? 0} Kcal',
                            tag: recipe['cuisine'] ?? 'Malaysian', // NEW: Displays Cuisine Tag
                            isSaved: _savedRecipeIds.contains(recipe['recipe_id']),
                            onFavoriteTap: () async {
                              final rawId = recipe['recipe_id'];
                              if (rawId == null) return;
                              final safeId = rawId is int ? rawId : int.tryParse(rawId.toString()) ?? 0;

                              setState(() {
                                if (_savedRecipeIds.contains(safeId)) {
                                  _savedRecipeIds.remove(safeId);
                                } else {
                                  _savedRecipeIds.add(safeId);
                                }
                              });
                              await _supabaseService.toggleSaveRecipe(safeId);
                            },
                            onTap: () {
                              final rawId = recipe['recipe_id'];
                              if (rawId != null) {
                                final safeId = rawId is int ? rawId : int.tryParse(rawId.toString()) ?? 0;
                                Navigator.push(context, MaterialPageRoute(builder: (_) => CommunityRecipeDetailScreen(recipeId: safeId)));
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Health Category Pills
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((category) {
                        return CategoryPill(
                          title: category,
                          isActive: _selectedCategory == category,
                          onTap: () {
                            setState(() {
                              _selectedCategory = category;
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // --- UPDATED: Header with Cuisine Filter Dropdown ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Popular Recipes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedCuisine,
                            isDense: true,
                            icon: const Icon(Icons.keyboard_arrow_down, size: 18, color: Color(0xFF163329)),
                            style: const TextStyle(color: Color(0xFF163329), fontSize: 13, fontWeight: FontWeight.w600),
                            items: _cuisines.map((String cuisine) {
                              return DropdownMenuItem<String>(value: cuisine, child: Text(cuisine));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedCuisine = val);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (filteredRecipes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Center(child: Text('No recipes found for this selection.', style: TextStyle(color: Colors.grey))),
                    )
                  else
                    Column(
                      children: filteredRecipes.map((recipe) {
                        final username = recipe['users']?['username'] ?? 'Anonymous Chef';
                        final cuisine = recipe['cuisine'] ?? 'Malaysian';

                        String dynamicTag = '$cuisine • By $username';
                        if (recipe['is_vegan'] == true) dynamicTag += ' • Vegan';
                        else if (recipe['is_vegetarian'] == true) dynamicTag += ' • Vegetarian';
                        if ((recipe['sodium_level'] ?? 999) <= 300) dynamicTag += ' • Low Sodium';
                        else if ((recipe['calories'] ?? 999) <= 400) dynamicTag += ' • Low Calorie';

                        return PopularRecipeTile(
                          title: recipe['title'] ?? 'Unknown Recipe',
                          score: '${recipe['health_score'] ?? 0}/100',
                          subtitle: recipe['description'] ?? 'No description provided.',
                          time: '${recipe['prep_time'] ?? 0} mins',
                          tag: dynamicTag,
                          image: recipe['image_url'] ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=200&auto=format&fit=crop',
                          onTap: () {
                            final rawId = recipe['recipe_id'];
                            if (rawId == null) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error: This recipe is corrupted.'), backgroundColor: Colors.red));
                              return;
                            }
                            final safeId = rawId is int ? rawId : int.tryParse(rawId.toString()) ?? 0;
                            Navigator.push(context, MaterialPageRoute(builder: (_) => CommunityRecipeDetailScreen(recipeId: safeId)));
                          },
                        );
                      }).toList(),
                    ),

                  const SizedBox(height: 80),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}