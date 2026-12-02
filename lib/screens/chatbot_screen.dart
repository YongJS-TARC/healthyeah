import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:healthyeah/services/ai_service.dart';
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/screens/ai_recipe_detail_screen.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final bool isError;
  final File? imageFile;
  final Map<String, dynamic>? recipeCard;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
    this.imageFile,
    this.recipeCard,
  });
}

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _messageController = TextEditingController();
  final AiService _aiService = AiService();
  final SupabaseService _supabaseService = SupabaseService();

  final List<ChatMessage> _messages = [];
  bool _isTyping = false;
  DateTime? _lastApiCallTime;
  File? _selectedImage;

  // --- NEW: 3 Predefined Quick Questions ---
  final List<String> _predefinedQuestions = [
    'Can suggest low salt resipi for dinner ah?',
    'Healthy substitute for soy sauce?',
    'Low-calorie Malaysian breakfast ideas',
  ];

  @override
  void initState() {
    super.initState();
    _messages.add(ChatMessage(
      text: "Hello! I'm your AI Dietary Assistant. Ask me a question, tap a suggestion below, or snap a photo of your food/ingredients!",
      isUser: false,
    ));
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  // --- NEW: Pick Photo from Camera or Gallery ---
  Future<void> _pickChatImage() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Ask AI Chef with a Photo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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

    if (source == null) return;

    // Compress slightly for fast AI upload on mobile data
    final pickedFile = await ImagePicker().pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1024,
    );

    if (pickedFile != null) {
      final safePath = '${File(pickedFile.path).parent.path}/safe_chat_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final safeFile = await File(pickedFile.path).copy(safePath);
      setState(() => _selectedImage = safeFile);
    }
  }

  Future<void> _sendMessage({String? predefinedText}) async {
    if (_isTyping) return; // Prevent overlapping double-sends

    final rawText = (predefinedText ?? _messageController.text).trim();
    final File? imageToSend = _selectedImage;

    if (rawText.isEmpty && imageToSend == null) return;

    final String queryText = rawText.isNotEmpty
        ? rawText
        : 'Can you analyze this food or ingredients and give me healthy advice?';

    if (predefinedText == null) {
      _messageController.clear();
    }

    setState(() {
      _messages.insert(
        0,
        ChatMessage(
          text: queryText,
          isUser: true,
          imageFile: imageToSend,
        ),
      );
      _selectedImage = null;
      _isTyping = true;
    });

    try {
      // Automatic 3-second cooldown delay between prompts
      if (_lastApiCallTime != null) {
        final elapsed = DateTime.now().difference(_lastApiCallTime!);
        const minCooldown = Duration(seconds: 3);
        if (elapsed < minCooldown) {
          await Future.delayed(minCooldown - elapsed);
        }
      }

      final aiData = await _aiService.chatWithDietitian(queryText, imageFile: imageToSend);

      bool isFoodRelated = aiData['is_food_related'] ?? true;
      String reply = aiData['reply'] ?? 'Sorry, I did not understand.';
      String sentiment = aiData['sentiment'] ?? 'Neutral';
      Map<String, dynamic>? recipe = aiData['recipe_card'];

      final String logText = imageToSend != null ? '[Image Attached] $queryText' : queryText;

      if (!isFoodRelated) {
        if (mounted) {
          setState(() {
            _messages.insert(
              0,
              ChatMessage(
                text: "Error: I am a specialized dietary assistant. Please keep your questions and photos related to food, recipes, or health!",
                isUser: false,
                isError: true,
              ),
            );
          });
        }
        await _supabaseService.logChatInteraction(
          userQuery: logText,
          aiResponse: "ERROR: Non-food query rejected.",
          sentimentLabel: "N/A",
        );
      } else {
        if (mounted) {
          setState(() {
            _messages.insert(
              0,
              ChatMessage(
                text: reply,
                isUser: false,
                recipeCard: recipe,
              ),
            );
          });
        }
        await _supabaseService.logChatInteraction(
          userQuery: logText,
          aiResponse: reply,
          sentimentLabel: sentiment,
        );
      }
    } catch (e) {
      String msg = e.toString();
      if (msg.contains('429') || msg.contains('503') || msg.contains('high demand')) {
        msg = 'AI Chef is taking a quick breather. Please wait a few seconds and try again!';
      } else {
        msg = 'System Error: $e';
      }
      if (mounted) {
        setState(() {
          _messages.insert(
            0,
            ChatMessage(
              text: msg,
              isUser: false,
              isError: true,
            ),
          );
        });
      }
    } finally {
      _lastApiCallTime = DateTime.now();
      if (mounted) setState(() => _isTyping = false);
    }
  }

  Widget _buildMessageBubble(ChatMessage message) {
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          padding: const EdgeInsets.all(14),
          margin: const EdgeInsets.only(left: 50, bottom: 16),
          decoration: const BoxDecoration(
            color: Color(0xFF163329),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (message.imageFile != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    message.imageFile!,
                    height: 150,
                    width: 200,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(message.text, style: const TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );
    }

    if (message.isError) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.only(right: 50, bottom: 16),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            border: Border.all(color: Colors.red),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(message.text, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
            ],
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CircleAvatar(radius: 12, backgroundColor: Color(0xFFE2F0E8), child: Icon(Icons.smart_toy, size: 14, color: Color(0xFF78B894))),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                  ),
                ),
                child: Text(message.text, style: const TextStyle(color: Colors.black87, height: 1.4)),
              ),
              if (message.recipeCard != null) ...[
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AiRecipeDetailScreen(recipeData: message.recipeCard!),
                      ),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 10)],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            SafeNetworkImage(
                              imageUrl: message.recipeCard!['image_url'] ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=500',
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                            Positioned(top: 8, left: 8, child: HealthBadge(score: message.recipeCard!['score'] ?? '90/100')),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(message.recipeCard!['title'] ?? 'Recipe', style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text('${message.recipeCard!['tags'] ?? 'Healthy'} • ${message.recipeCard!['time'] ?? '20'} mins', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                )
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black),
        title: const Row(
          children: [
            CircleAvatar(backgroundColor: Color(0xFFE2F0E8), child: Icon(Icons.smart_toy, color: Color(0xFF78B894))),
            SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HEALTH YEAH!', style: TextStyle(color: Color(0xFF78B894), fontSize: 10, fontWeight: FontWeight.bold)),
                Text('Chef & Dietary Assistant', style: TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            )
          ],
        ),
      ),
      body: Column(
        children: [
          // Chat History
          Expanded(
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) => _buildMessageBubble(_messages[index]),
            ),
          ),

          if (_isTyping)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('AI is thinking...', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
              ),
            ),

          // --- NEW: 3 Predefined Quick Questions Bar ---
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            color: const Color(0xFFF7F9F8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: _predefinedQuestions.map((question) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ActionChip(
                      label: Text(question, style: const TextStyle(fontSize: 12, color: Color(0xFF163329), fontWeight: FontWeight.w500)),
                      backgroundColor: const Color(0xFFE2F0E8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide.none),
                      onPressed: _isTyping ? null : () => _sendMessage(predefinedText: question),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // --- NEW: Attached Image Preview (If user picked/took a photo) ---
          if (_selectedImage != null)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(_selectedImage!, width: 65, height: 65, fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedImage = null),
                          child: const CircleAvatar(
                            radius: 11,
                            backgroundColor: Colors.red,
                            child: Icon(Icons.close, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Photo attached! Type a question or tap Send.', style: TextStyle(color: Colors.grey, fontSize: 13)),
                  ),
                ],
              ),
            ),

          // Input Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: Colors.white,
            child: SafeArea(
              child: Row(
                children: [
                  // --- NEW: Camera / Gallery Icon Button ---
                  IconButton(
                    icon: const Icon(Icons.camera_alt_outlined, color: Color(0xFF163329)),
                    onPressed: _isTyping ? null : _pickChatImage,
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(24)),
                      child: TextField(
                        controller: _messageController,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: const InputDecoration(hintText: 'Ask for tips, recipes, or snap a dish...', border: InputBorder.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _isTyping ? null : () => _sendMessage(),
                    child: const CircleAvatar(backgroundColor: Color(0xFF78B894), child: Icon(Icons.send, color: Colors.white, size: 18)),
                  ),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}