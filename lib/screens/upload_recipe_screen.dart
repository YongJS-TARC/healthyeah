import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/services/ai_service.dart';

final List<double> quantityOptions = [0.25, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 10.0];

final List<String> cuisineOptions = [
  'Malaysian',
  'Malay',
  'Chinese',
  'Indian',
  'Western',
  'Asian Fusion',
  'Other',
];

class RecipeIngredient {
  Map<String, dynamic>? metadata;
  double quantity = 1.0;
}

class RecipeStep {
  final TextEditingController controller;
  File? imageFile;
  String? existingImageUrl;

  RecipeStep({String initialText = '', this.existingImageUrl})
      : controller = TextEditingController(text: initialText);
}

class UploadRecipeScreen extends StatefulWidget {
  final Map<String, dynamic>? recipeToEdit;

  const UploadRecipeScreen({super.key, this.recipeToEdit});

  @override
  State<UploadRecipeScreen> createState() => _UploadRecipeScreenState();
}

class _UploadRecipeScreenState extends State<UploadRecipeScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _prepTimeController = TextEditingController();

  String _selectedCuisine = 'Malaysian';
  bool _isVegetarian = false;
  bool _isVegan = false;
  File? _mainImage;
  List<RecipeIngredient> _ingredients = [RecipeIngredient()];
  List<RecipeStep> _steps = [RecipeStep()];

  final _supabaseService = SupabaseService();
  bool _isLoading = false;
  bool _isDbLoading = true;

  List<Map<String, dynamic>> _officialDbIngredients = [];

  @override
  void initState() {
    super.initState();
    _loadNutritionalDatabase();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _prepTimeController.dispose();
    for (var step in _steps) {
      step.controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadNutritionalDatabase() async {
    try {
      final data = await _supabaseService.getOfficialIngredients();
      setState(() => _officialDbIngredients = data);

      if (widget.recipeToEdit != null) {
        _titleController.text = widget.recipeToEdit!['title'] ?? '';
        _descriptionController.text = widget.recipeToEdit!['description'] ?? '';
        _prepTimeController.text = (widget.recipeToEdit!['prep_time'] ?? 15).toString();
        _isVegetarian = widget.recipeToEdit!['is_vegetarian'] == true;
        _isVegan = widget.recipeToEdit!['is_vegan'] == true;

        final dbCuisine = widget.recipeToEdit!['cuisine'] ?? 'Malaysian';
        _selectedCuisine = cuisineOptions.contains(dbCuisine) ? dbCuisine : 'Other';

        if (widget.recipeToEdit!['instructions'] != null) {
          final List<dynamic> parsedSteps = jsonDecode(widget.recipeToEdit!['instructions']);
          if (parsedSteps.isNotEmpty) {
            for (var s in _steps) {
              s.controller.dispose();
            }
            _steps = parsedSteps.map((s) {
              return RecipeStep(
                initialText: s['instruction'] ?? '',
                existingImageUrl: s['image_url'],
              );
            }).toList();
          }
        }

        final details = await _supabaseService.getRecipeDetails(widget.recipeToEdit!['recipe_id']);
        final List<dynamic> fetchedIngs = details['ingredients'] ?? [];

        if (fetchedIngs.isNotEmpty) {
          _ingredients = fetchedIngs.map((ing) {
            final recipeIng = RecipeIngredient();
            recipeIng.quantity = (ing['quantity'] as num).toDouble();
            try {
              recipeIng.metadata = _officialDbIngredients.firstWhere(
                    (dbRow) => dbRow['name'] == ing['ingredients']['name'],
              );
            } catch (e) {
              if (_officialDbIngredients.isNotEmpty) {
                recipeIng.metadata = _officialDbIngredients.first;
              }
            }
            return recipeIng;
          }).toList();
        }
      }
    } catch (e) {
      debugPrint("Error: $e");
    } finally {
      if (mounted) setState(() => _isDbLoading = false);
    }
  }

  // --- NEW: Camera or Gallery Selector (Used by BOTH Cover Photo & Step Photos) ---
  Future<File?> _pickImageWithChoice(String prefix) async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Add Photo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Color(0xFF163329)),
                title: const Text('Take a Picture (Camera)'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Color(0xFF78B894)),
                title: const Text('Upload from Gallery'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return null;

    // imageQuality: 85 compresses large phone camera photos so they upload quickly!
    final pickedFile = await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (pickedFile != null) {
      final safePath = '${File(pickedFile.path).parent.path}/safe_${prefix}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      return await File(pickedFile.path).copy(safePath);
    }
    return null;
  }

  Future<void> _pickMainImage() async {
    final file = await _pickImageWithChoice('main');
    if (file != null) setState(() => _mainImage = file);
  }

  Future<void> _pickStepImage(int index) async {
    final file = await _pickImageWithSourceForStep(index);
    if (file != null) setState(() => _steps[index].imageFile = file);
  }

  Future<File?> _pickImageWithSourceForStep(int index) {
    return _pickImageWithChoice('step_$index');
  }

  // --- NEW: Searchable Ingredient Picker Bottom Sheet ---
  void _showIngredientSearchSheet(int index) {
    String searchQuery = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Moves sheet cleanly above the keyboard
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
                height: MediaQuery.of(context).size.height * 0.55,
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
                    const SizedBox(height: 16),
                    const Text('Search Ingredient', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    TextField(
                      autofocus: true, // Opens keyboard immediately for fast typing!
                      decoration: InputDecoration(
                        hintText: 'Type keyword (e.g. "ga" for Garlic)...',
                        prefixIcon: const Icon(Icons.search, color: Color(0xFF78B894)),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                      onChanged: (val) {
                        setModalState(() => searchQuery = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filteredList.isEmpty
                          ? const Center(child: Text('No matching ingredients found.', style: TextStyle(color: Colors.grey)))
                          : ListView.separated(
                        itemCount: filteredList.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final item = filteredList[i];
                          final isAlreadySelected = _ingredients[index].metadata?['ingredient_id'] == item['ingredient_id'];

                          return ListTile(
                            title: Text(item['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              '${item['calories_per_unit']} kcal • ${item['sodium_per_unit']}mg sodium per ${item['unit']}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            trailing: isAlreadySelected
                                ? const Icon(Icons.check_circle, color: Color(0xFF78B894))
                                : const Icon(Icons.add_circle_outline, color: Colors.grey),
                            onTap: () {
                              setState(() => _ingredients[index].metadata = item);
                              Navigator.pop(ctx);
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

  int get _calculatedCalories {
    double total = 0;
    for (var ing in _ingredients) {
      if (ing.metadata != null) total += (ing.metadata!['calories_per_unit'] as num) * ing.quantity;
    }
    return total.round();
  }

  int get _calculatedSodium {
    double total = 0;
    for (var ing in _ingredients) {
      if (ing.metadata != null) total += (ing.metadata!['sodium_per_unit'] as num) * ing.quantity;
    }
    return total.round();
  }

  bool _isRecipeHealthy() {
    return _calculatedCalories <= 600 && _calculatedSodium <= 500;
  }

  void _showHealthError() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Health Check Failed', style: TextStyle(color: Colors.red)),
        content: const Text('Recipe exceeds safe limits for Calories (>600) or Sodium (>500mg). Reduce portions!'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Revise'))],
      ),
    );
  }

  Future<void> _submitRecipe() async {
    if (_titleController.text.isEmpty || _prepTimeController.text.isEmpty ||
        (_mainImage == null && widget.recipeToEdit == null)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(
          'Please fill all required fields and add a cover photo.')));
      return;
    }

    if (_ingredients.any((ing) => ing.metadata == null)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select an ingredient for all rows.')));
      return;
    }

    final seenIds = <int>{};
    for (var ing in _ingredients) {
      final int id = ing.metadata!['ingredient_id'];
      if (seenIds.contains(id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Duplicate ingredient: ${ing
                .metadata!['name']}. Please combine them into one row!'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      seenIds.add(id);
    }

    if (!_isRecipeHealthy()) {
      _showHealthError();
      return;
    }

    setState(() => _isLoading = true);

    try {
      // --- Verify recipe using your custom-trained Health Classifier ---
      final ingredientNames = _ingredients
          .map((i) => i.metadata!['name'].toString())
          .toList();
      final aiHealth = await AiService().predictRecipeHealth(
        _titleController.text.trim(),
        ingredientNames,
      );

      if (aiHealth != null && aiHealth['health_level'] == 'unhealthy') {
        if (mounted) {
          final double confidence =
              (aiHealth['confidence'] as num?)?.toDouble() ?? 0.0;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text(
                'AI Health Check Warning',
                style: TextStyle(color: Colors.red),
              ),
              content: Text(
                'Our trained AI model classified this recipe as UNHEALTHY (${(confidence * 100).toStringAsFixed(0)}% confidence). Please adjust your recipe title or ingredients!',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Revise'),
                ),
              ],
            ),
          );
        }
        return; // Block unhealthy upload (finally block below resets _isLoading)
      }
      // ------------------------------------------------------------------

      final int prepTime = int.tryParse(_prepTimeController.text) ?? 15;

      final List<Map<String, dynamic>> ingredientData = _ingredients.map((ing) => {
        'ingredient_id': ing.metadata!['ingredient_id'],
        'name': ing.metadata!['name'],
        'quantity': ing.quantity,
        'unit': ing.metadata!['unit'],
      }).toList();

      final List<Map<String, dynamic>> stepData = [];
      for (var step in _steps) {
        String? stepImgUrl = step.existingImageUrl;
        if (step.imageFile != null) {
          stepImgUrl = await _supabaseService.uploadImage(step.imageFile);
        }
        stepData.add({
          'instruction': step.controller.text.trim(),
          'image_url': stepImgUrl,
        });
      }

      if (widget.recipeToEdit != null) {
        await _supabaseService.updateRecipe(
          recipeId: widget.recipeToEdit!['recipe_id'],
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          prepTime: prepTime,
          calories: _calculatedCalories,
          sodium: _calculatedSodium,
          cuisine: _selectedCuisine,
          isVegetarian: _isVegetarian,
          isVegan: _isVegan,
          mainImage: _mainImage,
          existingImageUrl: widget.recipeToEdit!['image_url'],
          ingredients: ingredientData,
          steps: stepData,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Recipe Updated!'),
              backgroundColor: Color(0xFF78B894),
            ),
          );
        }
      } else {
        await _supabaseService.uploadCommunityRecipe(
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          prepTime: prepTime,
          calories: _calculatedCalories,
          sodium: _calculatedSodium,
          cuisine: _selectedCuisine,
          isVegetarian: _isVegetarian,
          isVegan: _isVegan,
          mainImage: _mainImage,
          ingredients: ingredientData,
          steps: stepData,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Recipe Uploaded!'),
              backgroundColor: Color(0xFF78B894),
            ),
          );
        }
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isHealthy = _isRecipeHealthy();
    if (_isDbLoading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: Color(0xFF78B894))));

    final bool hasCoverImage = _mainImage != null || widget.recipeToEdit?['image_url'] != null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.recipeToEdit != null ? 'Edit Recipe' : 'Upload Recipe', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cover Photo Picker (Camera or Gallery)
            GestureDetector(
              onTap: _pickMainImage,
              child: Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(16),
                  image: _mainImage != null
                      ? DecorationImage(image: FileImage(_mainImage!), fit: BoxFit.cover)
                      : (widget.recipeToEdit?['image_url'] != null
                      ? DecorationImage(image: NetworkImage(widget.recipeToEdit!['image_url']), fit: BoxFit.cover)
                      : null),
                ),
                child: !hasCoverImage
                    ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo, size: 40, color: Colors.grey),
                    SizedBox(height: 8),
                    Text('Tap to take photo or upload from gallery', style: TextStyle(color: Colors.grey)),
                  ],
                )
                    : Align(
                  alignment: Alignment.bottomRight,
                  child: Container(
                    margin: const EdgeInsets.all(12),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.camera_alt, color: Colors.white, size: 16),
                        SizedBox(width: 4),
                        Text('Change Photo', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            const Text('Basic Information', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: _titleController, decoration: const InputDecoration(labelText: 'Recipe Title', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(flex: 2, child: TextField(controller: _descriptionController, decoration: const InputDecoration(labelText: 'Short Description', border: OutlineInputBorder()))),
                const SizedBox(width: 16),
                Expanded(flex: 1, child: TextField(controller: _prepTimeController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Time (min)', border: OutlineInputBorder()))),
              ],
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              value: _selectedCuisine,
              decoration: const InputDecoration(
                labelText: 'Cuisine Type',
                prefixIcon: Icon(Icons.restaurant_menu, color: Color(0xFF78B894)),
                border: OutlineInputBorder(),
              ),
              items: cuisineOptions.map((String cuisine) {
                return DropdownMenuItem<String>(value: cuisine, child: Text(cuisine));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCuisine = val);
              },
            ),

            const SizedBox(height: 16),
            // --- NEW: Vegetarian & Vegan Dietary Toggles ---
            Wrap(
              spacing: 12,
              children: [
                FilterChip(
                  label: const Text('Vegetarian'),
                  selected: _isVegetarian || _isVegan,
                  selectedColor: const Color(0xFFE2F0E8),
                  checkmarkColor: const Color(0xFF163329),
                  onSelected: (val) {
                    setState(() {
                      _isVegetarian = val;
                      if (!val) _isVegan = false; // Turning off Vegetarian also turns off Vegan
                    });
                  },
                ),
                FilterChip(
                  label: const Text('Vegan'),
                  selected: _isVegan,
                  selectedColor: const Color(0xFFE2F0E8),
                  checkmarkColor: const Color(0xFF163329),
                  onSelected: (val) {
                    setState(() {
                      _isVegan = val;
                      if (val) _isVegetarian = true; // Vegan is automatically Vegetarian
                    });
                  },
                ),
              ],
            ),

            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isHealthy ? const Color(0xFFE2F0E8) : Colors.red.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isHealthy ? const Color(0xFF78B894) : Colors.red, width: 2),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(isHealthy ? Icons.health_and_safety : Icons.warning, color: isHealthy ? const Color(0xFF2E7D32) : Colors.red),
                      const SizedBox(width: 8),
                      Text(isHealthy ? 'Recipe is Healthy!' : 'Warning: Unhealthy limits!', style: TextStyle(fontWeight: FontWeight.bold, color: isHealthy ? const Color(0xFF2E7D32) : Colors.red)),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(children: [
                        const Text('Calories', style: TextStyle(color: Colors.grey)),
                        Text('$_calculatedCalories kcal', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _calculatedCalories <= 600 ? Colors.black : Colors.red)),
                        const Text('Max: 600', style: TextStyle(fontSize: 10, color: Colors.grey)),
                      ]),
                      Column(children: [
                        const Text('Sodium', style: TextStyle(color: Colors.grey)),
                        Text('$_calculatedSodium mg', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _calculatedSodium <= 500 ? Colors.black : Colors.red)),
                        const Text('Max: 500', style: TextStyle(fontSize: 10, color: Colors.grey)),
                      ]),
                    ],
                  )
                ],
              ),
            ),

            const SizedBox(height: 32),
            const Text('Smart Ingredients', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Text('Tap Ingredient to search by keyword (e.g. "ga" for Garlic).', style: TextStyle(color: Colors.grey, fontSize: 12)),

            ...List.generate(_ingredients.length, (index) => Padding(
              padding: const EdgeInsets.only(top: 16.0),
              child: Row(
                children: [
                  // --- NEW: Tappable Searchable Ingredient Selector ---
                  Expanded(
                    flex: 4,
                    child: InkWell(
                      onTap: () => _showIngredientSearchSheet(index),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Ingredient',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _ingredients[index].metadata != null ? _ingredients[index].metadata!['name'] : 'Search...',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _ingredients[index].metadata != null ? Colors.black87 : Colors.grey[600],
                                ),
                              ),
                            ),
                            const Icon(Icons.search, size: 16, color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<double>(
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Qty', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 12)),
                      value: _ingredients[index].quantity,
                      items: quantityOptions.map((val) => DropdownMenuItem<double>(value: val, child: Text(val.toString(), style: const TextStyle(fontSize: 13)))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _ingredients[index].quantity = val);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  Expanded(
                    flex: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(4), border: Border.all(color: Colors.grey.shade400)),
                      child: Text(
                        _ingredients[index].metadata != null ? _ingredients[index].metadata!['unit'] : '-',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(Icons.remove_circle, color: Colors.red),
                    onPressed: () => setState(() => _ingredients.removeAt(index)),
                  ),
                ],
              ),
            )),
            TextButton.icon(
              onPressed: () => setState(() => _ingredients.add(RecipeIngredient())),
              icon: const Icon(Icons.add, color: Color(0xFF78B894)),
              label: const Text('Add Ingredient', style: TextStyle(color: Color(0xFF78B894))),
            ),

            const SizedBox(height: 32),
            const Text('Steps', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ...List.generate(_steps.length, (index) => Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Step ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF78B894))),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                        onPressed: () {
                          _steps[index].controller.dispose();
                          setState(() => _steps.removeAt(index));
                        },
                      ),
                    ],
                  ),
                  TextField(
                    controller: _steps[index].controller,
                    maxLines: 2,
                    decoration: const InputDecoration(hintText: 'Describe this step...', border: InputBorder.none),
                  ),
                  const SizedBox(height: 8),

                  // Step Photo Picker (Camera or Gallery)
                  GestureDetector(
                    onTap: () => _pickStepImage(index),
                    child: Container(
                      height: 100,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        image: _steps[index].imageFile != null
                            ? DecorationImage(image: FileImage(_steps[index].imageFile!), fit: BoxFit.cover)
                            : (_steps[index].existingImageUrl != null
                            ? DecorationImage(image: NetworkImage(_steps[index].existingImageUrl!), fit: BoxFit.cover)
                            : null),
                      ),
                      child: (_steps[index].imageFile == null && _steps[index].existingImageUrl == null)
                          ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined, color: Colors.grey),
                          SizedBox(width: 8),
                          Text('Take Photo or Upload Step Image', style: TextStyle(color: Colors.grey, fontSize: 13)),
                        ],
                      )
                          : null,
                    ),
                  )
                ],
              ),
            )),
            TextButton.icon(
              onPressed: () => setState(() => _steps.add(RecipeStep())),
              icon: const Icon(Icons.add, color: Color(0xFF78B894)),
              label: const Text('Add Step', style: TextStyle(color: Color(0xFF78B894))),
            ),

            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: isHealthy ? const Color(0xFF163329) : Colors.grey, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: _isLoading || !isHealthy ? null : _submitRecipe,
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : Text(widget.recipeToEdit != null ? 'Update Recipe' : 'Publish Recipe', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }
}