import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart'; // NEW: Required for ValueNotifier
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  final _supabase = Supabase.instance.client;

  // ==========================================
  // --- NEW: GLOBAL EVENT NOTIFIER ---
  // Any screen can listen to this. When it changes, screens will refresh!
  // ==========================================
  static final ValueNotifier<int> recipeDataNotifier = ValueNotifier(0);

  static void notifyDataChanged() {
    recipeDataNotifier.value++;
  }

  // ==========================================
  // 1. AUTHENTICATION
  // ==========================================
  Future<void> signUpUser(String username, String email, String password) async {
    final response = await _supabase.auth.signUp(
        email: email, password: password, data: {'username': username}
    );
    if (response.user != null && response.user!.identities != null && response.user!.identities!.isEmpty) {
      throw const AuthException('This email is already registered. Please log in instead.');
    }
  }

  Future<void> signInUser(String email, String password) async {
    await _supabase.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  // ==========================================
  // 2. PROFILE MANAGEMENT
  // ==========================================
  Future<Map<String, dynamic>?> getUserProfile() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;
    return await _supabase.from('users').select().eq('user_id', userId).maybeSingle();
  }

  Future<String?> uploadAvatar(File imageFile) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;
    final fileExt = imageFile.path.split('.').last;
    final fileName = 'avatar_${userId}_${DateTime.now().millisecondsSinceEpoch}.$fileExt';
    await _supabase.storage.from('avatars').upload(fileName, imageFile);
    return _supabase.storage.from('avatars').getPublicUrl(fileName);
  }

  Future<void> updateUserProfile({required String username, required String healthGoal, required String dietaryPreference, String? avatarUrl}) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not logged in");
    final updates = {'username': username, 'health_goal': healthGoal, 'dietary_preference': dietaryPreference};
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;
    await _supabase.from('users').update(updates).eq('user_id', userId);
  }

  // ==========================================
  // 3. SAVED RECIPES & LIBRARIES
  // ==========================================
  Future<bool> toggleSaveRecipe(int recipeId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not logged in");

    final existing = await _supabase.from('saved_recipes').select().eq('user_id', userId).eq('recipe_id', recipeId).maybeSingle();

    if (existing != null) {
      await _supabase.from('saved_recipes').delete().eq('user_id', userId).eq('recipe_id', recipeId);
      notifyDataChanged(); // RING THE ALARM
      return false;
    } else {
      await _supabase.from('saved_recipes').insert({'user_id': userId, 'recipe_id': recipeId});
      notifyDataChanged(); // RING THE ALARM
      return true;
    }
  }

  Future<bool> isRecipeSaved(int recipeId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return false;
    final existing = await _supabase.from('saved_recipes').select().eq('user_id', userId).eq('recipe_id', recipeId).maybeSingle();
    return existing != null;
  }

  Future<List<Map<String, dynamic>>> getSavedRecipes() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    return await _supabase.from('saved_recipes')
    // --- FIX: Updated syntax to users!author_id(username) to prevent silent crashes! ---
        .select('*, recipes(*, users!author_id(username))')
        .eq('user_id', userId)
        .order('saved_date', ascending: false);
  }

  Future<List<Map<String, dynamic>>> getUserLibraries() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];
    return await _supabase.from('recipe_libraries').select().eq('user_id', userId).order('created_at', ascending: true);
  }

  Future<void> createLibrary(String name) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    await _supabase.from('recipe_libraries').insert({'user_id': userId, 'name': name});
  }

  Future<void> deleteLibrary(int libraryId) async {
    await _supabase.from('recipe_libraries').delete().eq('library_id', libraryId);
  }

  Future<void> updateRecipeLibrary(int recipeId, int? libraryId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    await _supabase.from('saved_recipes').update({'library_id': libraryId}).eq('user_id', userId).eq('recipe_id', recipeId);
    notifyDataChanged(); // RING THE ALARM
  }

  // ==========================================
  // 4. COMMUNITY RECIPES
  // ==========================================
  Future<List<Map<String, dynamic>>> getCommunityRecipes() async {
    return await _supabase.from('recipes').select('*, users!author_id(username)').order('recipe_id', ascending: false);
  }

  Future<List<Map<String, dynamic>>> getOfficialIngredients() async {
    return await _supabase.from('ingredients').select('*').eq('is_official', true).order('name', ascending: true);
  }

  Future<String?> uploadImage(File? imageFile) async {
    if (imageFile == null) return null;
    if (!await imageFile.exists()) throw Exception("An image file was lost from the device cache. Please re-select it.");
    final fileExt = imageFile.path.split('.').last;
    final randomNum = Random().nextInt(100000);
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_$randomNum.$fileExt';
    await _supabase.storage.from('recipe_images').upload(fileName, imageFile);
    return _supabase.storage.from('recipe_images').getPublicUrl(fileName);
  }

  Future<void> uploadCommunityRecipe({
    required String title,
    required String description,
    required int prepTime,
    required int calories,
    required int sodium,
    required String cuisine, // <--- ADD THIS
    required File? mainImage,
    required List<Map<String, dynamic>> ingredients,
    required List<Map<String, dynamic>> steps,
    bool isVegetarian = false, bool isVegan = false,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not logged in");

    int healthScore = 100 - (calories ~/ 20) - (sodium ~/ 15);
    if (healthScore > 100) healthScore = 100;
    if (healthScore < 0) healthScore = 10;

    String mainImageUrl = await uploadImage(mainImage) ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=500&auto=format&fit=crop';
    String instructionsJson = jsonEncode(steps);

    final recipeResponse = await _supabase.from('recipes').insert({
      'title': title,
      'description': description,
      'prep_time': prepTime,
      'calories': calories,
      'sodium_level': sodium,
      'cuisine': cuisine, // <--- ADD THIS
      'health_score': healthScore,
      'author_id': userId,
      'image_url': mainImageUrl,
      'instructions': instructionsJson,
      'is_vegetarian': isVegetarian || isVegan, // Vegan recipes are also vegetarian
      'is_vegan': isVegan,
    }).select('recipe_id').single();

    final int recipeId = recipeResponse['recipe_id'];

    for (var ing in ingredients) {
      await _supabase.from('recipe_ingredients').insert({
        'recipe_id': recipeId, 'ingredient_id': ing['ingredient_id'], 'quantity': ing['quantity'], 'unit': ing['unit'],
      });
    }
    notifyDataChanged();
  }

  // ==========================================
  // 5. RECIPE DETAILS & REVIEWS
  // ==========================================
  Future<Map<String, dynamic>> getRecipeDetails(int recipeId) async {
    final recipe = await _supabase.from('recipes').select('*, users!author_id(username)').eq('recipe_id', recipeId).single();
    final ingredients = await _supabase.from('recipe_ingredients').select('quantity, unit, ingredients(name)').eq('recipe_id', recipeId);
    return {'recipe': recipe, 'ingredients': ingredients};
  }

  Future<List<Map<String, dynamic>>> getRecipeReviews(int recipeId) async {
    return await _supabase.from('recipe_reviews').select('*, users(username)').eq('recipe_id', recipeId).order('created_at', ascending: false);
  }

  Future<void> submitReview(int recipeId, int rating, String comment) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not logged in");
    await _supabase.from('recipe_reviews').insert({'recipe_id': recipeId, 'user_id': userId, 'rating': rating, 'comment': comment});
  }

  // ==========================================
  // 6. CHATBOT LOGGING
  // ==========================================
  Future<void> logChatInteraction({required String userQuery, required String aiResponse, required String sentimentLabel}) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    await _supabase.from('chatbot_logs').insert({'user_id': userId, 'user_query': userQuery, 'ai_response': aiResponse, 'sentiment_label': sentimentLabel});
  }

  // ==========================================
  // 7. DYNAMIC AI RECIPE SAVER
  // ==========================================
  Future<int> saveAiRecipeToDatabase(Map<String, dynamic> recipeData) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not logged in");

    final prepTime = int.tryParse(recipeData['time'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;
    final calories = int.tryParse(recipeData['calories'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ?? 300;
    final sodium = int.tryParse(recipeData['sodium'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ?? 200;
    final score = int.tryParse(recipeData['score'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ?? 90;

    final List<dynamic> rawSteps = recipeData['steps'] ?? [];
    List<Map<String, dynamic>> stepData = rawSteps.map((s) => {'instruction': s.toString(), 'image_url': null}).toList();
    final tagsAndTitle = '${recipeData['title']} ${recipeData['tags']}'.toLowerCase();
    final bool isVegan = tagsAndTitle.contains('vegan');
    final bool isVegetarian = isVegan || tagsAndTitle.contains('vegetarian');

    final recipeResponse = await _supabase.from('recipes').insert({
      'title': recipeData['title'] ?? 'AI Recipe', 'description': recipeData['description'] ?? 'Generated by AI Dietary Assistant',
      'prep_time': prepTime, 'calories': calories, 'sodium_level': sodium, 'health_score': score, 'author_id': userId,
      'image_url': recipeData['image_url'] ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?w=500&q=80',
      'instructions': jsonEncode(stepData),
      'is_vegetarian': isVegetarian, 'is_vegan': isVegan,
    }).select('recipe_id').single();

    final int recipeId = recipeResponse['recipe_id'];
    final List<dynamic> ingredients = recipeData['ingredients'] ?? [];

    for (var ing in ingredients) {
      final ingResponse = await _supabase.from('ingredients').insert({'name': ing['name'] ?? 'AI Ingredient', 'category': 'AI Generated'}).select('ingredient_id').single();
      await _supabase.from('recipe_ingredients').insert({'recipe_id': recipeId, 'ingredient_id': ingResponse['ingredient_id'], 'quantity': 1.0, 'unit': ing['amount'] ?? 'pcs'});
    }

    await _supabase.from('saved_recipes').insert({'user_id': userId, 'recipe_id': recipeId});

    notifyDataChanged(); // RING THE ALARM
    return recipeId;
  }

  // ==========================================
  // 8. RECENTLY VIEWED & MY RECIPES
  // ==========================================
  Future<void> logRecipeView(int recipeId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    await _supabase.from('recently_viewed').upsert({'user_id': userId, 'recipe_id': recipeId, 'viewed_at': DateTime.now().toIso8601String()});
  }

  Future<List<Map<String, dynamic>>> getRecentlyViewedRecipes() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];
    return await _supabase.from('recently_viewed').select('*, recipes(*, users!author_id(username))').eq('user_id', userId).order('viewed_at', ascending: false).limit(10);
  }

  Future<List<Map<String, dynamic>>> getUserActivityReviews() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];
    return await _supabase.from('recipe_reviews').select('*, recipes(title, image_url)').eq('user_id', userId).order('created_at', ascending: false);
  }

  Future<List<Map<String, dynamic>>> getMyRecipes() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];
    return await _supabase.from('recipes').select('*, users!author_id(username)').eq('author_id', userId).order('recipe_id', ascending: false);
  }

  Future<void> deleteRecipe(int recipeId) async {
    await _supabase.from('recipes').delete().eq('recipe_id', recipeId);
    notifyDataChanged(); // RING THE ALARM
  }

  Future<void> updateRecipe({
    required int recipeId,
    required String title,
    required String description,
    required int prepTime,
    required int calories,
    required int sodium,
    required String cuisine, // <--- ADD THIS
    required File? mainImage,
    required String? existingImageUrl,
    required List<Map<String, dynamic>> ingredients,
    required List<Map<String, dynamic>> steps,
    bool isVegetarian = false, bool isVegan = false,
  }) async {
    int healthScore = 100 - (calories ~/ 20) - (sodium ~/ 15);
    if (healthScore > 100) healthScore = 100;
    if (healthScore < 0) healthScore = 10;

    String finalImageUrl = existingImageUrl ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=500&auto=format&fit=crop';
    if (mainImage != null) finalImageUrl = await uploadImage(mainImage) ?? finalImageUrl;

    await _supabase.from('recipes').update({
      'title': title,
      'description': description,
      'prep_time': prepTime,
      'calories': calories,
      'sodium_level': sodium,
      'cuisine': cuisine, // <--- ADD THIS
      'health_score': healthScore,
      'image_url': finalImageUrl,
      'instructions': jsonEncode(steps),
      'is_vegetarian': isVegetarian || isVegan,
      'is_vegan': isVegan,
    }).eq('recipe_id', recipeId);

    await _supabase.from('recipe_ingredients').delete().eq('recipe_id', recipeId);

    for (var ing in ingredients) {
      await _supabase.from('recipe_ingredients').insert({'recipe_id': recipeId, 'ingredient_id': ing['ingredient_id'], 'quantity': ing['quantity'], 'unit': ing['unit']});
    }
    notifyDataChanged();
  }

  // ==========================================
  // 10. REWARDS & VOUCHERS
  // ==========================================

  // Fetch all active rewards created by the Admin
  Future<List<Map<String, dynamic>>> getAvailableRewards() async {
    return await _supabase
        .from('rewards')
        .select('*')
        .eq('is_active', true)
        .order('required_recipes', ascending: true);
  }

  // Fetch rewards already claimed by the logged-in user
  Future<List<Map<String, dynamic>>> getClaimedRewards() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    return await _supabase
        .from('claimed_rewards')
        .select('*')
        .eq('user_id', userId);
  }

  // Claim a reward and generate a unique voucher code
  Future<Map<String, dynamic>> claimReward(int rewardId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not logged in");

    // Generate a unique voucher code (e.g., HY-3-482910)
    final randomCode = Random().nextInt(899999) + 100000;
    final voucherCode = 'HY-$rewardId-$randomCode';

    return await _supabase
        .from('claimed_rewards')
        .insert({
      'user_id': userId,
      'reward_id': rewardId,
      'voucher_code': voucherCode,
    })
        .select()
        .single();
  }
}