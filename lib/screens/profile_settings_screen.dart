import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/screens/welcome_screen.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _supabaseService = SupabaseService();
  final _usernameController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;

  String _email = '';
  String? _existingAvatarUrl;
  File? _newAvatarFile;

  String _selectedHealthGoal = 'General Healthy Eating';
  String _selectedDiet = 'None';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _supabaseService.getUserProfile();
      if (profile != null) {
        setState(() {
          _usernameController.text = profile['username'] ?? 'User';
          _email = profile['email'] ?? '';
          _selectedHealthGoal = profile['health_goal'] ?? 'General Healthy Eating';
          _selectedDiet = profile['dietary_preference'] ?? 'None';
          _existingAvatarUrl = profile['avatar_url'];
        });
      }
    } catch (e) {
      debugPrint("Error loading profile: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickAvatar() async {
    final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() => _newAvatarFile = File(pickedFile.path));
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);
    try {
      String? newAvatarUrl;
      if (_newAvatarFile != null) {
        newAvatarUrl = await _supabaseService.uploadAvatar(_newAvatarFile!);
      }

      await _supabaseService.updateUserProfile(
        username: _usernameController.text.trim(),
        healthGoal: _selectedHealthGoal,
        dietaryPreference: _selectedDiet,
        avatarUrl: newAvatarUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings Saved!'), backgroundColor: Color(0xFF78B894)));
        Navigator.pop(context, true); // Return true to refresh the main profile screen
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _logout() async {
    await _supabaseService.signOut();
    if (mounted) {
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const WelcomeScreen()), (route) => false);
    }
  }

  Widget _buildGoalCard(String title, String subtitle, IconData icon) {
    bool isSelected = _selectedHealthGoal == title;
    return GestureDetector(
      onTap: () => setState(() => _selectedHealthGoal = title),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFE2F0E8) : Colors.white,
            border: Border.all(color: isSelected ? const Color(0xFF78B894) : Colors.grey.shade300),
            borderRadius: BorderRadius.circular(16)
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? const Color(0xFF78B894) : Colors.grey),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? const Color(0xFF163329) : Colors.black)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            if (isSelected) const Icon(Icons.check_circle, color: Color(0xFF78B894))
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator(color: Color(0xFF78B894))));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Settings', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          _isSaving
              ? const Padding(padding: EdgeInsets.all(16.0), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Color(0xFF78B894), strokeWidth: 2)))
              : TextButton(onPressed: _saveSettings, child: const Text('Save', style: TextStyle(color: Color(0xFF78B894), fontWeight: FontWeight.bold, fontSize: 16)))
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Editable Avatar
            GestureDetector(
              onTap: _pickAvatar,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage: _newAvatarFile != null
                        ? FileImage(_newAvatarFile!) as ImageProvider
                        : (_existingAvatarUrl != null ? NetworkImage(_existingAvatarUrl!) : null),
                    child: (_newAvatarFile == null && _existingAvatarUrl == null) ? const Icon(Icons.person, size: 50, color: Colors.grey) : null,
                  ),
                  Positioned(
                    bottom: 0, right: 0,
                    child: Container(padding: const EdgeInsets.all(6), decoration: const BoxDecoration(color: Color(0xFF163329), shape: BoxShape.circle), child: const Icon(Icons.camera_alt, color: Colors.white, size: 16)),
                  )
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Editable Username
            TextField(controller: _usernameController, decoration: const InputDecoration(labelText: 'Username', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            Text(_email, style: const TextStyle(color: Colors.grey)),

            const SizedBox(height: 32),
            const Align(alignment: Alignment.centerLeft, child: Text('PRIMARY HEALTH FOCUS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2))),
            const SizedBox(height: 16),
            _buildGoalCard('Hypertension Control', 'Manage and stabilize blood pressure naturally.', Icons.favorite),
            _buildGoalCard('Obesity Management', 'Healthy, sustainable weight loss tailored to you.', Icons.monitor_weight),
            _buildGoalCard('General Healthy Eating', 'Optimize daily vitality through balanced meals.', Icons.eco),

            const SizedBox(height: 24),
            const Align(alignment: Alignment.centerLeft, child: Text('DIETARY PREFERENCES', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2))),
            const SizedBox(height: 16),

            // FIX: Replaced 'Row' with 'Wrap' and removed the SizedBoxes.
            // Wrap automatically handles spacing and pushes overflowing chips to the next line!
            Wrap(
              spacing: 8.0, // Horizontal space between chips
              runSpacing: 8.0, // Vertical space if they wrap to a second line
              children: [
                ChoiceChip(
                  label: const Text('None'),
                  selected: _selectedDiet == 'None',
                  onSelected: (val) => setState(() => _selectedDiet = 'None'),
                  selectedColor: const Color(0xFF163329),
                  labelStyle: TextStyle(color: _selectedDiet == 'None' ? Colors.white : Colors.black),
                ),
                ChoiceChip(
                  label: const Text('Low-Sodium'),
                  selected: _selectedDiet == 'Low-Sodium',
                  onSelected: (val) => setState(() => _selectedDiet = 'Low-Sodium'),
                  selectedColor: const Color(0xFF163329),
                  labelStyle: TextStyle(color: _selectedDiet == 'Low-Sodium' ? Colors.white : Colors.black),
                ),
                ChoiceChip(
                  label: const Text('Low-Calorie'),
                  selected: _selectedDiet == 'Low-Calorie',
                  onSelected: (val) => setState(() => _selectedDiet = 'Low-Calorie'),
                  selectedColor: const Color(0xFF163329),
                  labelStyle: TextStyle(color: _selectedDiet == 'Low-Calorie' ? Colors.white : Colors.black),
                ),
              ],
            ),

            const SizedBox(height: 48),
            SizedBox(
              width: double.infinity, height: 50,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: _logout, icon: const Icon(Icons.logout, color: Colors.red), label: const Text('Log Out', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}