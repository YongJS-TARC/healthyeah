import 'package:flutter/material.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/screens/chatbot_screen.dart';

class RecipeDetailScreen extends StatelessWidget {
  const RecipeDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            backgroundColor: Colors.white,
            iconTheme: const IconThemeData(color: Colors.black),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network('https://images.unsplash.com/photo-1512058564366-18510be2db19?ixlib=rb-4.0.3&auto=format&fit=crop&w=800&q=80', fit: BoxFit.cover),
                  Positioned(
                    top: 50, right: 16,
                    child: CircleAvatar(
                      backgroundColor: Colors.white,
                      child: IconButton(icon: const Icon(Icons.favorite_border, color: Colors.grey), onPressed: () {}),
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
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Healthy Taco Salad', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                      HealthBadge(score: 'Score: A+', isText: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    children: [
                      Icon(Icons.timer, size: 16, color: Colors.grey), SizedBox(width: 4),
                      Text('Prep time: 15 min', style: TextStyle(color: Colors.grey)),
                      SizedBox(width: 16),
                      Icon(Icons.verified_user, size: 16, color: Color(0xFF78B894)), SizedBox(width: 4),
                      Text('Hypertension Approved', style: TextStyle(color: Color(0xFF78B894), fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(16)),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        MacroItem(value: '24g', label: 'Carbs', icon: Icons.pie_chart_outline),
                        MacroItem(value: '32g', label: 'Protein', icon: Icons.fitness_center),
                        MacroItem(value: '380', label: 'Calories', icon: Icons.local_fire_department_outlined),
                        MacroItem(value: '12g', label: 'Fats', icon: Icons.water_drop_outlined),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(30)),
                    child: Row(
                      children: [
                        Expanded(child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(color: const Color(0xFF78B894), borderRadius: BorderRadius.circular(30)),
                          child: const Center(child: Text('Ingredients', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                        )),
                        const Expanded(child: Center(child: Text('Instructions', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const IngredientTile(name: 'Lean Minced Beef / Chicken Breast', amount: '150g'),
                  const IngredientTile(name: 'Romaine Lettuce Leaves', amount: '2 cups'),
                  const IngredientTile(name: 'Organic Cherry Tomatoes', amount: '1 cup'),

                  const SizedBox(height: 100), // Space for FAB
                ],
              ),
            ),
          )
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF163329),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatbotScreen())),
        icon: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 20),
        label: const Text('Ask AI Chef', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }
}