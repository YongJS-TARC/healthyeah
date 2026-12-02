import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;

class AiService {
  // 1. Your Custom Trained Python FastAPI Server URL (no trailing slash!)
  static const String _customAiBaseUrl = 'https://healthyeah-ai-api.onrender.com';

  Future<void> wakeUpServer() async {
    try {
      await http.get(Uri.parse('$_customAiBaseUrl/')).timeout(const Duration(seconds: 75));
    } catch (_) {}
  }

  // 2. Gemini API Key (kept for the Multimodal Manglish Chatbot)
  static const String _apiKey = 'AQ.Ab8RN6LIC3C9Mq2S6DpPtdLwxZ5G7WEZre8zB8wGX1aJMRFdOA';

  // ==========================================
  // 1. CUSTOM TRAINED AI: 62K FRIDGE RECOMMENDER
  // ==========================================
  Future<List<Map<String, dynamic>>> generateSmartRecipes(List<String> ingredients) async {
    if (ingredients.isEmpty) return [];

    try {
      final response = await http
          .post(
        Uri.parse('$_customAiBaseUrl/recommend'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'ingredients': ingredients,
          'halal_only': true,
          'healthy_only': true,
          'top_k': 5,
        }),
      )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(response.body);
        return jsonList.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Custom AI Server returned ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Custom AI Recommender Error: $e');
      throw Exception('Could not reach Custom AI Server. Make sure the server is running!');
    }
  }

  // ==========================================
  // 2. CUSTOM TRAINED AI: HEALTH-LEVEL CLASSIFIER
  // ==========================================
  Future<Map<String, dynamic>?> predictRecipeHealth(String title, List<String> ingredientNames) async {
    try {
      final response = await http
          .post(
        Uri.parse('$_customAiBaseUrl/predict-health'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'title': title,
          'ingredients': ingredientNames,
        }),
      )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Health Classifier Offline/Error: $e');
    }
    return null; // Fails gracefully if server is unreachable
  }

  // ==========================================
  // 3. CHATBOT (MULTIMODAL DIETARY ASSISTANT)
  // ==========================================
  Future<Map<String, dynamic>> chatWithDietitian(String userMessage, {File? imageFile}) async {
    try {
      final model = GenerativeModel(
        model: 'gemini-3.5-flash-lite',
        apiKey: _apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          maxOutputTokens: 1200,
          temperature: 0.4,
        ),
      );

      final prompt = '''
      You are "Chef & Dietary Assistant" for the "Health Yeah!" app, specializing in Malaysian cuisine, obesity, and hypertension.
      The user is speaking to you. You MUST understand Malaysian English (Manglish) like "ah", "lah", "resipi".
      
      User Message: "$userMessage"
      ${imageFile != null ? 'NOTE: The user also attached an image. Examine the food, ingredients, or nutrition label in the image carefully!' : ''}
      
      Task:
      1. Intent Check: Is the message (and/or attached image) related to food, recipes, diet, ingredients, nutrition labels, or cooking? If NOT, set "is_food_related" to false.
      2. Sentiment Check: Evaluate user sentiment (Positive, Neutral, Negative). If Negative/frustrated, apologize empathetically and offer a simpler option.
      3. Response: Answer their question (or analyze the food/ingredients in the photo for calories, sodium, and healthiness).
      4. Recipe: Optionally, suggest ONE healthy recipe that fits their query or the ingredients shown in the photo.
      
      Respond STRICTLY with this JSON structure:
      {
        "is_food_related": true or false,
        "sentiment": "Positive" | "Neutral" | "Negative",
        "reply": "Your conversational response here.",
        "recipe_card": {
          "title": "String",
          "description": "String",
          "score": "95/100",
          "time": "25",
          "calories": "320",
          "sodium": "200",
          "tags": "Low Sodium",
          "image_url": "https://images.unsplash.com/photo-1490645935967-10de6ba17061?w=500&q=80",
          "ingredients": [ {"name": "String", "amount": "String"} ],
          "steps": [ "Step 1 text", "Step 2 text" ]
        }
      }
      ''';

      final List<Content> contents;
      if (imageFile != null) {
        final bytes = await imageFile.readAsBytes();
        final ext = imageFile.path.toLowerCase();
        final mimeType = ext.endsWith('.png') ? 'image/png' : 'image/jpeg';
        contents = [
          Content.multi([
            TextPart(prompt),
            DataPart(mimeType, bytes),
          ])
        ];
      } else {
        contents = [Content.text(prompt)];
      }

      final response = await model.generateContent(contents);
      String responseText = response.text ?? '{}';

      int startIndex = responseText.indexOf('{');
      int endIndex = responseText.lastIndexOf('}');
      if (startIndex != -1 && endIndex != -1) {
        responseText = responseText.substring(startIndex, endIndex + 1);
      }

      return jsonDecode(responseText);
    } catch (e) {
      debugPrint('Chatbot Error: $e');
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }
}