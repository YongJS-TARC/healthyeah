import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // NEW: Added to check logged-in user
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/screens/chatbot_screen.dart';

class CommunityRecipeDetailScreen extends StatefulWidget {
  final int recipeId;

  const CommunityRecipeDetailScreen({super.key, required this.recipeId});

  @override
  State<CommunityRecipeDetailScreen> createState() => _CommunityRecipeDetailScreenState();
}

class _CommunityRecipeDetailScreenState extends State<CommunityRecipeDetailScreen> {
  final _supabaseService = SupabaseService();
  bool _isLoading = true;
  bool _isSaved = false;
  bool _showIngredients = true;

  Map<String, dynamic>? _recipeData;
  List<dynamic> _ingredients = [];
  List<dynamic> _steps = [];
  List<Map<String, dynamic>> _reviews = [];

  @override
  void initState() {
    super.initState();
    _loadFullRecipe();
  }

  Future<void> _loadFullRecipe() async {
    setState(() => _isLoading = true);
    try {
      final data = await _supabaseService.getRecipeDetails(widget.recipeId);
      final reviews = await _supabaseService.getRecipeReviews(widget.recipeId);
      final isSaved = await _supabaseService.isRecipeSaved(widget.recipeId);

      setState(() {
        _recipeData = data['recipe'];
        _ingredients = data['ingredients'] ?? [];
        _reviews = reviews;
        _isSaved = isSaved;

        if (_recipeData!['instructions'] != null && _recipeData!['instructions'].toString().isNotEmpty) {
          try {
            _steps = jsonDecode(_recipeData!['instructions']);
          } catch (e) {
            _steps = [];
          }
        }
      });
    } catch (e) {
      debugPrint("Error loading recipe: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleSave() async {
    try {
      setState(() => _isSaved = !_isSaved);
      await _supabaseService.toggleSaveRecipe(widget.recipeId);
    } catch (e) {
      setState(() => _isSaved = !_isSaved);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving: $e')));
    }
  }

  void _showAddReviewDialog() {
    int _selectedRating = 5;
    final _commentController = TextEditingController();
    bool _isSubmitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text('Add Review'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // FIX: Wrapped in FittedBox to prevent the yellow/black overflow error!
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) => IconButton(
                      icon: Icon(index < _selectedRating ? Icons.star : Icons.star_border, color: Colors.amber, size: 32),
                      onPressed: () => setStateDialog(() => _selectedRating = index + 1),
                    )),
                  ),
                ),
                TextField(
                  controller: _commentController,
                  decoration: const InputDecoration(hintText: 'What did you think of this recipe?', border: OutlineInputBorder()),
                  maxLines: 3,
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF78B894)),
                onPressed: _isSubmitting ? null : () async {
                  setStateDialog(() => _isSubmitting = true);
                  try {
                    await _supabaseService.submitReview(widget.recipeId, _selectedRating, _commentController.text.trim());
                    Navigator.pop(ctx);
                    _loadFullRecipe();
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                    setStateDialog(() => _isSubmitting = false);
                  }
                },
                child: _isSubmitting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white)) : const Text('Submit', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _recipeData == null) {
      return const Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator(color: Color(0xFF78B894))));
    }

    final recipe = _recipeData!;

    // --- NEW: Security Check to hide review button ---
    final String currentUserId = Supabase.instance.client.auth.currentUser?.id ?? '';
    final String authorId = recipe['author_id'] ?? '';
    final bool isAuthor = currentUserId == authorId; // Check if the logged in user is the author!

    // Bulletproof Author Extraction
    String author = 'Anonymous Chef';
    final usersData = recipe['users'];
    if (usersData != null) {
      if (usersData is Map) {
        author = usersData['username'] ?? 'Anonymous Chef';
      } else if (usersData is List && usersData.isNotEmpty) {
        author = usersData[0]['username'] ?? 'Anonymous Chef';
      }
    }

    final String safeImageUrl = recipe['image_url'] ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=500&auto=format&fit=crop';

    int sodium = recipe['sodium_level'] ?? 0;
    bool isHypertensionApproved = sodium <= 300;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          CustomScrollView(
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
                              child: IconButton(
                                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                                  onPressed: () => Navigator.pop(context)
                              ),
                            ),
                            CircleAvatar(
                              backgroundColor: Colors.white,
                              child: IconButton(
                                  icon: Icon(
                                      _isSaved ? Icons.favorite : Icons.favorite_border,
                                      color: _isSaved ? Colors.red : Colors.grey
                                  ),
                                  onPressed: _toggleSave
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
                            Expanded(child: Text(recipe['title'] ?? 'Untitled Recipe', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
                            HealthBadge(score: '${recipe['health_score'] ?? 0}', isText: true),
                          ]
                      ),
                      const SizedBox(height: 12),

                      Text('By $author', style: const TextStyle(color: Colors.grey, fontSize: 16)),
                      const SizedBox(height: 8),

                      Row(
                        children: [
                          Text('Prep time: ${recipe['prep_time'] ?? 0} min', style: const TextStyle(color: Colors.grey, fontSize: 14)),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8.0),
                            child: Icon(Icons.circle, size: 4, color: Colors.grey),
                          ),
                          Text(
                              isHypertensionApproved ? 'Hypertension Approved' : 'High Sodium Warning',
                              style: TextStyle(color: isHypertensionApproved ? const Color(0xFF2E7D32) : Colors.red, fontWeight: FontWeight.bold, fontSize: 14)
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(16)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            MacroItem(value: '${recipe['prep_time'] ?? 0}m', label: 'Prep Time', icon: Icons.timer),
                            MacroItem(value: '${recipe['calories'] ?? 0}', label: 'Calories', icon: Icons.local_fire_department_outlined),
                            MacroItem(value: '${recipe['sodium_level'] ?? 0}mg', label: 'Sodium', icon: Icons.water_drop_outlined),
                            MacroItem(value: getLetterGrade(recipe['health_score']), label: 'Score', icon: Icons.health_and_safety_outlined),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30), border: Border.all(color: Colors.grey.shade300)),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _showIngredients = true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                      color: _showIngredients ? const Color(0xFF78B894) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(30)
                                  ),
                                  child: Center(child: Text('Ingredients', style: TextStyle(color: _showIngredients ? Colors.white : Colors.black87, fontWeight: FontWeight.bold))),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _showIngredients = false),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                      color: !_showIngredients ? const Color(0xFF78B894) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(30)
                                  ),
                                  child: Center(child: Text('Instructions', style: TextStyle(color: !_showIngredients ? Colors.white : Colors.black87, fontWeight: FontWeight.bold))),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      if (_showIngredients) ...[
                        if (_ingredients.isEmpty) const Text('No ingredients listed.', style: TextStyle(color: Colors.grey)),
                        ..._ingredients.map((ing) {
                          final rawQty = ing['quantity'];
                          final String unitStr = (ing['unit'] ?? '').toString().trim();
                          // Avoid ugly "1.0 120g" when unit already starts with a number
                          final bool unitStartsWithDigit = RegExp(r'^\d').hasMatch(unitStr);
                          final String amountText = (rawQty == 1 && unitStartsWithDigit)
                              ? unitStr
                              : '${rawQty ?? ''} $unitStr'.trim();

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle_outline, color: Color(0xFF78B894), size: 20),
                                const SizedBox(width: 10),
                                // Left side: guaranteed 5 parts width so name never squishes vertically!
                                Expanded(
                                  flex: 5,
                                  child: Text(
                                    ing['ingredients']?['name'] ?? 'Unknown Ingredient',
                                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Right side: wrapped in Expanded + Flexible so long amounts wrap cleanly!
                                Expanded(
                                  flex: 4,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      const Icon(Icons.remove_circle_outline, color: Colors.grey, size: 20),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          amountText,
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
                                ),
                              ],
                            ),
                          );
                        }),
                      ] else ...[
                        if (_steps.isEmpty) const Text('No steps provided.', style: TextStyle(color: Colors.grey)),
                        ..._steps.asMap().entries.map((entry) {
                          int index = entry.key;
                          Map<String, dynamic> step = entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Step ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF78B894))),
                                const SizedBox(height: 4),
                                Text(step['instruction'] ?? ''),
                                if (step['image_url'] != null) ...[
                                  const SizedBox(height: 8),
                                  ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(step['image_url'], height: 150, width: double.infinity, fit: BoxFit.cover)),
                                ]
                              ],
                            ),
                          );
                        }),
                      ],

                      const Divider(height: 48, thickness: 1),

                      // --- UPDATED: Reviews & Ratings ---
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Reviews & Ratings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),

                          // If the user created this recipe, show a message instead of the review button!
                          if (isAuthor)
                            const Text('Your Recipe', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic, fontSize: 14))
                          else
                            TextButton.icon(
                                onPressed: _showAddReviewDialog,
                                icon: const Icon(Icons.add_comment, color: Color(0xFF78B894)),
                                label: const Text('Add Review', style: TextStyle(color: Color(0xFF78B894)))
                            ),
                        ],
                      ),

                      if (_reviews.isEmpty)
                        const Padding(padding: EdgeInsets.all(16.0), child: Text('No reviews yet. Be the first!', style: TextStyle(color: Colors.grey))),

                      ..._reviews.map((review) => Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(review['users']?['username'] ?? 'User', style: const TextStyle(fontWeight: FontWeight.bold)),
                                Row(children: List.generate(5, (i) => Icon(i < (review['rating'] ?? 0) ? Icons.star : Icons.star_border, color: Colors.amber, size: 16))),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(review['comment'] ?? '', style: const TextStyle(color: Colors.black87)),
                          ],
                        ),
                      )),

                      const SizedBox(height: 100), // Spacing for floating button
                    ],
                  ),
                ),
              )
            ],
          ),

          Positioned(
            bottom: 24, right: 24,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF163329),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatbotScreen())),
              icon: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 20),
              label: const Text('Ask AI Chef', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          )
        ],
      ),
    );
  }
}