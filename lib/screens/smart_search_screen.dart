import 'package:flutter/material.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/services/ai_service.dart';
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/screens/ai_recipe_detail_screen.dart';

class SmartSearchScreen extends StatefulWidget {
  const SmartSearchScreen({super.key});

  @override
  State<SmartSearchScreen> createState() => _SmartSearchScreenState();
}

class _SmartSearchScreenState extends State<SmartSearchScreen> {
  final AiService _aiService = AiService();
  final SupabaseService _supabaseService = SupabaseService();

  // Official ingredients loaded from Supabase
  List<Map<String, dynamic>> _officialDbIngredients = [];
  bool _isLoadingIngredients = true;

  // Dynamic list of selected ingredients
  final List<String> _activeIngredients = ['Chicken Breast', 'Spinach', 'Tomato'];

  bool _isGenerating = false;
  List<Map<String, dynamic>> _aiRecommendations = [];
  Set<int> _savedAiRecipeIndices = {};

  @override
  void initState() {
    super.initState();
    _loadOfficialIngredients();
  }

  Future<void> _loadOfficialIngredients() async {
    setState(() => _isLoadingIngredients = true);
    try {
      final data = await _supabaseService.getOfficialIngredients();
      if (mounted) {
        setState(() {
          _officialDbIngredients = data;
          _isLoadingIngredients = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading ingredients: $e');
      if (mounted) setState(() => _isLoadingIngredients = false);
    }
  }

  // --- NEW: Dropdown / Searchable Multi-Select Picker (Matches Add Recipe Screen!) ---
  void _showIngredientDropdownPicker() async {
    if (_officialDbIngredients.isEmpty) {
      await _loadOfficialIngredients();
    }
    if (!mounted) return;

    String searchQuery = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredList = _officialDbIngredients.where((ing) {
              final name = (ing['name'] ?? '').toString().toLowerCase();
              return name.contains(searchQuery.toLowerCase().trim());
            }).toList();

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 16,
                right: 16,
                top: 12,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Select Ingredients', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Done', style: TextStyle(color: Color(0xFF78B894), fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Filter ingredients (e.g. "ga" for Garlic)...',
                        prefixIcon: const Icon(Icons.search, color: Color(0xFF78B894)),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                      onChanged: (val) => setModalState(() => searchQuery = val),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filteredList.isEmpty
                          ? const Center(child: Text('No ingredients found.', style: TextStyle(color: Colors.grey)))
                          : ListView.separated(
                        itemCount: filteredList.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final item = filteredList[i];
                          final String name = item['name'] ?? '';
                          final bool isSelected = _activeIngredients.contains(name);

                          return ListTile(
                            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(item['category'] ?? 'Ingredient', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            trailing: Icon(
                              isSelected ? Icons.check_circle : Icons.add_circle_outline,
                              color: isSelected ? const Color(0xFF78B894) : Colors.grey,
                            ),
                            onTap: () {
                              // Update both the modal checkmark AND the screen's chips instantly!
                              setState(() {
                                if (isSelected) {
                                  _activeIngredients.remove(name);
                                } else {
                                  _activeIngredients.add(name);
                                }
                              });
                              setModalState(() {});
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Call Google Gemini API
  Future<void> _generateRecommendations() async {
    if (_activeIngredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least one ingredient!')));
      return;
    }

    setState(() {
      _isGenerating = true;
      _aiRecommendations = [];
      _savedAiRecipeIndices.clear();
    });

    try {
      final results = await _aiService.generateSmartRecipes(_activeIngredients);
      if (mounted) {
        setState(() {
          _aiRecommendations = results;
        });
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'An unexpected error occurred.';
        if (e.toString().contains('503') || e.toString().contains('high demand')) {
          errorMessage = 'The AI Chef is currently very busy helping others! Please wait a few seconds and tap generate again.';
        } else {
          errorMessage = e.toString().replaceAll('Exception: Error: ', '').replaceAll('Exception: ', '');
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage, style: const TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('AI Smart Search', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(20),
          child: Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const Text('Generate healthy meals from what you already have.', style: TextStyle(color: Colors.grey)),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- NEW: Ingredient Dropdown Selector Box ---
              InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: _isLoadingIngredients ? null : _showIngredientDropdownPicker,
                child: InputDecorator(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.kitchen, color: Color(0xFF163329)),
                    suffixIcon: _isLoadingIngredients
                        ? const Padding(
                      padding: EdgeInsets.all(14.0),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF78B894))),
                    )
                        : const Icon(Icons.keyboard_arrow_down, color: Color(0xFF78B894)),
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  child: Text(
                    _isLoadingIngredients ? 'Loading ingredients...' : 'Select ingredients from dropdown...',
                    style: TextStyle(color: Colors.grey[700], fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Active Ingredient Chips
              const Text('YOUR ACTIVE INGREDIENTS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              const SizedBox(height: 12),
              if (_activeIngredients.isEmpty)
                const Text('No ingredients selected. Tap the box above to add some!', style: TextStyle(color: Colors.grey, fontSize: 13))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _activeIngredients.map((ingredient) {
                    return Chip(
                      label: Text(ingredient, style: const TextStyle(color: Color(0xFF163329), fontWeight: FontWeight.w600)),
                      backgroundColor: const Color(0xFFE2F0E8),
                      deleteIcon: const Icon(Icons.close, size: 16, color: Color(0xFF163329)),
                      onDeleted: () {
                        setState(() => _activeIngredients.remove(ingredient));
                      },
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.transparent)),
                    );
                  }).toList(),
                ),

              const SizedBox(height: 24),

              // The "Generate AI" Action Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF163329),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  onPressed: _isGenerating ? null : _generateRecommendations,
                  icon: _isGenerating
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.auto_awesome, color: Colors.white),
                  label: Text(_isGenerating ? 'AI is Cooking...' : 'Generate AI Recommendations', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),

              const SizedBox(height: 32),
              const Text('AI Recommended for You', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              if (_aiRecommendations.isEmpty && !_isGenerating)
                const Padding(
                  padding: EdgeInsets.only(top: 32.0),
                  child: Center(child: Text('Select ingredients and tap generate to see AI magic!', style: TextStyle(color: Colors.grey))),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _aiRecommendations.length,
                  itemBuilder: (context, index) {
                    final recipe = _aiRecommendations[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: FeaturedRecipeCard(
                        title: recipe['title'] ?? 'AI Recipe',
                        subtitle: recipe['description'] ?? '',
                        image: recipe['image_url'] ?? 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=600&q=80',
                        score: recipe['health_score'] ?? '90/100',
                        time: recipe['prep_time'] ?? '15 min',
                        calories: recipe['calories'],
                        tag: recipe['tag'] ?? 'AI Generated',
                        isLarge: true,
                        isSaved: _savedAiRecipeIndices.contains(index),
                        onFavoriteTap: () async {
                          if (_savedAiRecipeIndices.contains(index)) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Already saved to your Organizer!')));
                            return;
                          }
                          setState(() => _savedAiRecipeIndices.add(index));
                          try {
                            await _supabaseService.saveAiRecipeToDatabase(recipe);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved to Organizer!'), backgroundColor: Color(0xFF78B894)));
                            }
                          } catch (e) {
                            setState(() => _savedAiRecipeIndices.remove(index));
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving: $e'), backgroundColor: Colors.red));
                            }
                          }
                        },
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => AiRecipeDetailScreen(recipeData: recipe)));
                        },
                      ),
                    );
                  },
                ),

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }
}