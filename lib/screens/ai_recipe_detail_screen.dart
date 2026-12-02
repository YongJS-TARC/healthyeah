import 'package:flutter/material.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/services/supabase_service.dart';

class AiRecipeDetailScreen extends StatefulWidget {
  final Map<String, dynamic> recipeData;

  const AiRecipeDetailScreen({super.key, required this.recipeData});

  @override
  State<AiRecipeDetailScreen> createState() => _AiRecipeDetailScreenState();
}

class _AiRecipeDetailScreenState extends State<AiRecipeDetailScreen> {
  final _supabaseService = SupabaseService();
  bool _showIngredients = true;

  bool _isSaved = false;
  bool _isProcessingSave = false; // To show a loading spinner on the heart
  int? _databaseRecipeId; // Will hold the real ID once saved to Supabase

  Future<void> _handleSaveRecipe() async {
    if (_isProcessingSave) return;

    setState(() => _isProcessingSave = true);

    try {
      if (!_isSaved) {
        // 1. Upload to Supabase and bookmark it
        int newId = await _supabaseService.saveAiRecipeToDatabase(widget.recipeData);
        setState(() {
          _databaseRecipeId = newId;
          _isSaved = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Recipe saved to Digital Organizer!'), backgroundColor: Color(0xFF78B894)));
      } else {
        // 2. Un-bookmark it if they changed their mind
        if (_databaseRecipeId != null) {
          await _supabaseService.toggleSaveRecipe(_databaseRecipeId!);
          setState(() => _isSaved = false);
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving recipe: $e'), backgroundColor: Colors.red));
    } finally {
      setState(() => _isProcessingSave = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipeData;

    final String title = recipe['title'] ?? 'AI Recipe';
    final String prepTime = recipe['time'] ?? recipe['prep_time'] ?? '15 min';
    final String healthScore = recipe['score'] ?? recipe['health_score'] ?? '90';
    final String calories = recipe['calories']?.toString() ?? 'N/A';
    final String sodium = recipe['sodium']?.toString() ?? 'N/A';

    final List<dynamic> ingredients = recipe['ingredients'] ?? [];
    final List<dynamic> steps = recipe['steps'] ?? [];

    final String safeImageUrl = recipe['image_url'] ?? 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=500&q=80';

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: Colors.white,
            automaticallyImplyLeading: false,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(safeImageUrl, fit: BoxFit.cover),
                  Positioned(
                    top: 50, left: 16, right: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.white,
                          child: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.black), onPressed: () => Navigator.pop(context)),
                        ),

                        // --- THE SAVING HEART ICON ---
                        CircleAvatar(
                          backgroundColor: Colors.white,
                          child: _isProcessingSave
                              ? const Padding(padding: EdgeInsets.all(10.0), child: CircularProgressIndicator(color: Colors.red, strokeWidth: 2))
                              : IconButton(
                            icon: Icon(_isSaved ? Icons.favorite : Icons.favorite_border, color: _isSaved ? Colors.red : Colors.grey),
                            onPressed: _handleSaveRecipe,
                          ),
                        ),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
                        // FIX: The new HealthBadge automatically formats it!
                        HealthBadge(score: healthScore, isText: true),
                      ]
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Text('Prep time: $prepTime', style: const TextStyle(color: Colors.grey, fontSize: 14)),
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 8.0), child: Icon(Icons.circle, size: 4, color: Colors.grey)),
                      const Text('AI Generated Recipe', style: TextStyle(color: Color(0xFF78B894), fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // 4-Box Macros Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildMacroBox(Icons.timer_outlined, prepTime, 'Time'),
                      _buildMacroBox(Icons.local_fire_department_outlined, calories, 'Calories'),
                      _buildMacroBox(Icons.water_drop_outlined, sodium == 'N/A' ? 'N/A' : '${sodium}mg', 'Sodium'),
                      _buildMacroBox(Icons.health_and_safety_outlined, getLetterGrade(healthScore), 'Score'),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Custom Tabs
                  Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30), border: Border.all(color: Colors.grey.shade300)),
                    child: Row(
                      children: [
                        Expanded(child: GestureDetector(onTap: () => setState(() => _showIngredients = true), child: Container(padding: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(color: _showIngredients ? const Color(0xFF78B894) : Colors.transparent, borderRadius: BorderRadius.circular(30)), child: Center(child: Text('Ingredients', style: TextStyle(color: _showIngredients ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)))))),
                        Expanded(child: GestureDetector(onTap: () => setState(() => _showIngredients = false), child: Container(padding: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(color: !_showIngredients ? const Color(0xFF78B894) : Colors.transparent, borderRadius: BorderRadius.circular(30)), child: Center(child: Text('Instructions', style: TextStyle(color: !_showIngredients ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)))))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Dynamic Content
                  if (_showIngredients) ...[
                    if (ingredients.isEmpty) const Text('No ingredients listed.', style: TextStyle(color: Colors.grey)),
                    ...ingredients.map((ing) => Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline, color: Color(0xFF78B894), size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 5,
                            child: Text(
                              ing['name'] ?? 'Ingredient',
                              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: Text(
                              ing['amount'] ?? '',
                              textAlign: TextAlign.right,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    )),
                  ] else ...[
                    if (steps.isEmpty) const Text('No steps provided.', style: TextStyle(color: Colors.grey)),
                    ...steps.asMap().entries.map((entry) {
                      int index = entry.key;
                      String stepInstruction = entry.value.toString();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Step ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF78B894))),
                            const SizedBox(height: 4),
                            Text(stepInstruction, style: const TextStyle(height: 1.5)),
                          ],
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 100),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildMacroBox(IconData icon, String value, String label) {
    return Container(
      width: 75, padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFF78B894), size: 24), const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
        ],
      ),
    );
  }
}