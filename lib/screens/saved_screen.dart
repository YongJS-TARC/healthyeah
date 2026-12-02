import 'package:flutter/material.dart';
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/screens/community_recipe_detail_screen.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  final _supabaseService = SupabaseService();

  bool _isLoading = true;
  List<Map<String, dynamic>> _savedRecipes = [];
  List<Map<String, dynamic>> _libraries = [];
  int? _selectedLibraryId;

  @override
  void initState() {
    super.initState();
    _loadData();
    SupabaseService.recipeDataNotifier.addListener(_silentRefresh);
  }

  @override
  void dispose() {
    SupabaseService.recipeDataNotifier.removeListener(_silentRefresh);
    super.dispose();
  }

  void _silentRefresh() {
    _loadData(showLoader: false);
  }

  Future<void> _loadData({bool showLoader = true}) async {
    if (showLoader) setState(() => _isLoading = true);

    try {
      final recipes = await _supabaseService.getSavedRecipes();
      final libraries = await _supabaseService.getUserLibraries();

      if (mounted) {
        setState(() {
          _savedRecipes = recipes;
          _libraries = libraries;
        });
      }
    } catch (e) {
      debugPrint("Error loading saved data: $e");
    } finally {
      if (mounted && showLoader) setState(() => _isLoading = false);
    }
  }

  Future<void> _unsaveRecipe(int recipeId) async {
    await _supabaseService.toggleSaveRecipe(recipeId);
    _silentRefresh();
  }

  // --- 1. MANAGE LIBRARIES DIALOG ---
  void _showManageLibrariesDialog() {
    final TextEditingController nameController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text('Manage Libraries', style: TextStyle(fontWeight: FontWeight.bold)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameController,
                          decoration: const InputDecoration(hintText: 'New Library Name...', isDense: true),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle, color: Color(0xFF78B894)),
                        onPressed: () async {
                          if (nameController.text.isNotEmpty) {
                            await _supabaseService.createLibrary(nameController.text.trim());
                            nameController.clear();
                            Navigator.pop(ctx);
                            _silentRefresh();
                          }
                        },
                      )
                    ],
                  ),
                  const Divider(height: 32),
                  if (_libraries.isEmpty) const Text('No libraries yet.', style: TextStyle(color: Colors.grey)),
                  ..._libraries.map((lib) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(lib['name']),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        await _supabaseService.deleteLibrary(lib['library_id']);
                        if (_selectedLibraryId == lib['library_id']) _selectedLibraryId = null;
                        Navigator.pop(ctx);
                        _silentRefresh();
                      },
                    ),
                  )),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close', style: TextStyle(color: Color(0xFF163329))),
              )
            ],
          );
        },
      ),
    );
  }

  // --- 2. MOVE RECIPE TO LIBRARY BOTTOM SHEET ---
  void _showMoveToLibrarySheet(int recipeId, int? currentLibraryId) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Categorize Recipe', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.apps),
                title: const Text('All Recipes (Remove from Library)'),
                trailing: currentLibraryId == null ? const Icon(Icons.check, color: Color(0xFF78B894)) : null,
                onTap: () async {
                  await _supabaseService.updateRecipeLibrary(recipeId, null);
                  Navigator.pop(ctx);
                },
              ),
              const Divider(),
              ..._libraries.map((lib) => ListTile(
                leading: const Icon(Icons.folder_outlined, color: Color(0xFF163329)),
                title: Text(lib['name']),
                trailing: currentLibraryId == lib['library_id'] ? const Icon(Icons.check, color: Color(0xFF78B894)) : null,
                onTap: () async {
                  await _supabaseService.updateRecipeLibrary(recipeId, lib['library_id']);
                  Navigator.pop(ctx);
                },
              )),
              if (_libraries.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text('You have no libraries. Tap "Manage" to create one!', style: TextStyle(color: Colors.grey)),
                )
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredRecipes = _selectedLibraryId == null
        ? _savedRecipes
        : _savedRecipes.where((r) => r['library_id'] == _selectedLibraryId).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F8),
      // Clean AppBar replacing the old profile header!
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9F8),
        elevation: 0,
        title: const Text(
          'My Digital Organizer',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        actions: [
          TextButton(
            onPressed: _showManageLibrariesDialog,
            child: Text(
              'Manage',
              style: TextStyle(
                color: Theme.of(context).primaryColor,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF78B894)))
          : RefreshIndicator(
        color: const Color(0xFF78B894),
        onRefresh: () => _loadData(showLoader: false),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),

              // Library Tabs
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _selectedLibraryId = null),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedLibraryId == null ? const Color(0xFF163329) : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _selectedLibraryId == null ? const Color(0xFF163329) : Colors.grey.shade300),
                        ),
                        child: Text('All', style: TextStyle(color: _selectedLibraryId == null ? Colors.white : Colors.black87, fontWeight: FontWeight.w600)),
                      ),
                    ),
                    ..._libraries.map((lib) {
                      bool isSelected = _selectedLibraryId == lib['library_id'];
                      return GestureDetector(
                        onTap: () => setState(() => _selectedLibraryId = lib['library_id']),
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFF163329) : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: isSelected ? const Color(0xFF163329) : Colors.grey.shade300),
                          ),
                          child: Text(lib['name'], style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: FontWeight.w600)),
                        ),
                      );
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Grid View
              filteredRecipes.isEmpty
                  ? Container(
                height: 400,
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.folder_open, size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      _selectedLibraryId == null ? 'No saved recipes yet.' : 'This library is empty.',
                      style: const TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ],
                ),
              )
                  : GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.85,
                ),
                itemCount: filteredRecipes.length,
                itemBuilder: (context, index) {
                  final savedRow = filteredRecipes[index];
                  final recipe = savedRow['recipes'] ?? {};

                  String author = 'Anonymous';
                  final usersData = recipe['users'];
                  if (usersData is Map) {
                    author = usersData['username'] ?? 'Anonymous';
                  } else if (usersData is List && usersData.isNotEmpty) {
                    author = usersData[0]['username'] ?? 'Anonymous';
                  }

                  final safeImageUrl = recipe['image_url'] ?? 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?q=80&w=200&auto=format&fit=crop';
                  final safeId = recipe['recipe_id'];
                  final currentLibId = savedRow['library_id'];

                  return GestureDetector(
                    onTap: () async {
                      if (safeId != null) {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => CommunityRecipeDetailScreen(recipeId: safeId)));
                        _silentRefresh();
                      }
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.08), blurRadius: 10, spreadRadius: 1)],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              SafeNetworkImage(imageUrl: safeImageUrl, height: 110, width: double.infinity, fit: BoxFit.cover),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () {
                                    if (safeId != null) _unsaveRecipe(safeId);
                                  },
                                  child: const CircleAvatar(radius: 14, backgroundColor: Colors.white, child: Icon(Icons.favorite, size: 16, color: Colors.red)),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: GestureDetector(
                                  onTap: () => _showMoveToLibrarySheet(safeId, currentLibId),
                                  child: const CircleAvatar(radius: 14, backgroundColor: Colors.white, child: Icon(Icons.create_new_folder, size: 16, color: Color(0xFF163329))),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(recipe['title'] ?? 'Unknown Recipe', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Text('By $author', style: const TextStyle(color: Colors.grey, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }
}