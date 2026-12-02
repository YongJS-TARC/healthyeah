import 'dart:math';
import 'package:flutter/material.dart';
import 'package:healthyeah/services/supabase_service.dart';
import 'package:healthyeah/screens/profile_settings_screen.dart';
import 'package:healthyeah/widgets/shared_widgets.dart';
import 'package:healthyeah/screens/community_recipe_detail_screen.dart';
import 'package:healthyeah/screens/upload_recipe_screen.dart';

class WavyHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    var path = Path();
    path.lineTo(0, size.height - 40);
    path.quadraticBezierTo(size.width / 4, size.height, size.width / 2, size.height - 20);
    path.quadraticBezierTo(size.width * 3 / 4, size.height - 40, size.width, size.height - 20);
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

// --- BONUS: Realistic Fake QR Code Generator (Zero extra packages needed!) ---
class FakeQrPainter extends CustomPainter {
  final String data;
  FakeQrPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    const int gridCount = 21; // Standard Version 1 QR Code grid
    final double cellSize = size.width / gridCount;
    final Paint blackPaint = Paint()..color = const Color(0xFF163329);
    final Paint whitePaint = Paint()..color = Colors.white;

    // White background
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), whitePaint);

    // Deterministic random seeded by the voucher code so each code has its own QR pattern!
    final random = Random(data.hashCode);

    bool isFinderArea(int r, int c) {
      return (r < 8 && c < 8) || (r < 8 && c >= gridCount - 8) || (r >= gridCount - 8 && c < 8);
    }

    // Draw random data modules
    for (int r = 0; r < gridCount; r++) {
      for (int c = 0; c < gridCount; c++) {
        if (!isFinderArea(r, c) && random.nextBool()) {
          canvas.drawRect(
            Rect.fromLTWH(c * cellSize, r * cellSize, cellSize, cellSize),
            blackPaint,
          );
        }
      }
    }

    // Helper to draw the 3 iconic QR corner squares
    void drawFinderPattern(int startRow, int startCol) {
      canvas.drawRect(Rect.fromLTWH(startCol * cellSize, startRow * cellSize, 7 * cellSize, 7 * cellSize), blackPaint);
      canvas.drawRect(Rect.fromLTWH((startCol + 1) * cellSize, (startRow + 1) * cellSize, 5 * cellSize, 5 * cellSize), whitePaint);
      canvas.drawRect(Rect.fromLTWH((startCol + 2) * cellSize, (startRow + 2) * cellSize, 3 * cellSize, 3 * cellSize), blackPaint);
    }

    drawFinderPattern(0, 0);
    drawFinderPattern(0, gridCount - 7);
    drawFinderPattern(gridCount - 7, 0);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _supabaseService = SupabaseService();
  bool _isLoading = true;
  int _selectedTabIndex = 0; // 0 = Activity, 1 = My Recipes, 2 = Rewards

  String _username = '';
  String? _avatarUrl;
  List<Map<String, dynamic>> _userReviews = [];
  List<Map<String, dynamic>> _recentlyViewed = [];
  List<Map<String, dynamic>> _myRecipes = [];
  List<Map<String, dynamic>> _rewards = [];
  List<Map<String, dynamic>> _claimedRewards = [];

  @override
  void initState() {
    super.initState();
    _loadProfileData();
    // Auto-refresh when user posts/edits/deletes recipes anywhere in the app
    SupabaseService.recipeDataNotifier.addListener(_silentRefresh);
  }

  @override
  void dispose() {
    SupabaseService.recipeDataNotifier.removeListener(_silentRefresh);
    super.dispose();
  }

  void _silentRefresh() {
    _loadProfileData(showLoader: false);
  }

  Future<void> _loadProfileData({bool showLoader = true}) async {
    if (showLoader) setState(() => _isLoading = true);
    try {
      final profile = await _supabaseService.getUserProfile();
      final reviews = await _supabaseService.getUserActivityReviews();
      final history = await _supabaseService.getRecentlyViewedRecipes();
      final myRecipes = await _supabaseService.getMyRecipes();
      final rewards = await _supabaseService.getAvailableRewards();
      final claimed = await _supabaseService.getClaimedRewards();

      if (mounted) {
        setState(() {
          if (profile != null) {
            _username = profile['username'] ?? 'USER';
            _avatarUrl = profile['avatar_url'];
          }
          _userReviews = reviews;
          _recentlyViewed = history;
          _myRecipes = myRecipes;
          _rewards = rewards;
          _claimedRewards = claimed;
        });
      }
    } catch (e) {
      debugPrint("Error loading profile: $e");
    } finally {
      if (mounted && showLoader) setState(() => _isLoading = false);
    }
  }

  void _confirmDelete(int recipeId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Recipe?'),
        content: const Text('Are you sure you want to permanently delete this recipe?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await _supabaseService.deleteRecipe(recipeId);
              _silentRefresh();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Recipe Deleted.')));
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  // --- CLAIM REWARD & SHOW QR CODE POPUP ---
  Future<void> _handleRewardTap(Map<String, dynamic> reward, Map<String, dynamic>? existingClaim) async {
    final int requiredCount = reward['required_recipes'] ?? 10;
    final int myCount = _myRecipes.length;

    // 1. If already claimed, just reopen the QR code!
    if (existingClaim != null) {
      _showQrVoucherDialog(reward, existingClaim['voucher_code']);
      return;
    }

    // 2. If locked, tell user how many more recipes they need
    if (myCount < requiredCount) {
      final int remaining = requiredCount - myCount;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Post $remaining more healthy recipe${remaining == 1 ? '' : 's'} to unlock this voucher!'),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    // 3. Unlocked & Ready to Claim!
    try {
      final claimRecord = await _supabaseService.claimReward(reward['reward_id']);
      await _loadProfileData(showLoader: false);
      if (mounted) {
        _showQrVoucherDialog(reward, claimRecord['voucher_code']);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error claiming reward: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _showQrVoucherDialog(Map<String, dynamic> reward, String voucherCode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: const Color(0xFFE2F0E8), borderRadius: BorderRadius.circular(20)),
              child: Text(
                reward['partner_name'] ?? 'Partner Reward',
                style: const TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              reward['title'] ?? 'Reward Voucher',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF163329)),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade300, width: 2),
              ),
              child: CustomPaint(
                size: const Size(170, 170),
                painter: FakeQrPainter(voucherCode),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
              child: SelectableText(
                voucherCode,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.5, color: Color(0xFF163329)),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Show and scan this QR code at the cashier counter to redeem your voucher.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF163329),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator(color: Color(0xFF78B894))));
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // --- WAVY HEADER ---
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              ClipPath(clipper: WavyHeaderClipper(), child: Container(height: 180, width: double.infinity, color: const Color(0xFF13678A))),
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: const Icon(Icons.settings_outlined, color: Colors.white, size: 28),
                    onPressed: () async {
                      final didUpdate = await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSettingsScreen()));
                      if (didUpdate == true) _loadProfileData();
                    },
                  ),
                ),
              ),
              Positioned(
                top: 100,
                child: Container(
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                  child: UserAvatar(avatarUrl: _avatarUrl, username: _username, radius: 46),
                ),
              ),
            ],
          ),

          const SizedBox(height: 60),
          Text(_username.toUpperCase(), style: const TextStyle(color: Colors.black87, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 24),

          // --- STATS ROW ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatItem(_userReviews.length.toString(), 'Ratings'),
              _buildStatItem(_myRecipes.length.toString(), 'My Recipes'),
              _buildStatItem(_claimedRewards.length.toString(), 'Rewards'),
            ],
          ),
          const SizedBox(height: 24),

          // --- 3 DYNAMIC TABS: Activity | My Recipes | Rewards ---
          Row(
            children: [
              _buildTabButton('Activity', 0),
              _buildTabButton('My Recipes', 1),
              _buildTabButton('Rewards', 2),
            ],
          ),
          const Divider(height: 1, color: Colors.black12, thickness: 1),

          // --- TAB CONTENT ---
          Expanded(
            child: RefreshIndicator(
              color: const Color(0xFF78B894),
              onRefresh: () => _loadProfileData(showLoader: false),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: _selectedTabIndex == 0
                    ? _buildActivityContent()
                    : (_selectedTabIndex == 1 ? _buildMyRecipesContent() : _buildRewardsContent()),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildTabButton(String title, int index) {
    final bool isSelected = _selectedTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTabIndex = index),
        child: Container(
          padding: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: isSelected ? const Color(0xFF163329) : Colors.transparent, width: 2),
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: isSelected ? const Color(0xFF163329) : Colors.grey,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String count, String label) {
    return Column(
      children: [
        Text(count, style: const TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
      ],
    );
  }

  Widget _buildActivityContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('My ratings (${_userReviews.length})', style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        if (_userReviews.isEmpty)
          const Text('You have not rated any recipes yet.', style: TextStyle(color: Colors.grey))
        else
          ..._userReviews.map((review) {
            final recipe = review['recipes'] ?? {};
            return Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SafeNetworkImage(imageUrl: recipe['image_url'] ?? '', width: 60, height: 60, fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: -5,
                        left: -5,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: const Color(0xFF78B894), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                          child: const Icon(Icons.thumb_up, color: Colors.white, size: 12),
                        ),
                      )
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(recipe['title'] ?? 'Unknown Recipe', style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Row(children: List.generate(5, (i) => Icon(i < (review['rating'] ?? 0) ? Icons.star : Icons.star_border, color: Colors.amber, size: 14))),
                      ],
                    ),
                  )
                ],
              ),
            );
          }),

        const SizedBox(height: 32),
        const Text('Recently Viewed', style: TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),

        if (_recentlyViewed.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.symmetric(vertical: 32.0), child: Text('You have not viewed any recipes yet.', style: TextStyle(color: Colors.grey, fontSize: 14))))
        else
          ..._recentlyViewed.map((view) {
            final recipe = view['recipes'] ?? {};
            String author = 'Anonymous Chef';
            final usersData = recipe['users'];
            if (usersData is Map) {
              author = usersData['username'] ?? 'Anonymous Chef';
            } else if (usersData is List && usersData.isNotEmpty) {
              author = usersData[0]['username'] ?? 'Anonymous Chef';
            }

            return PopularRecipeTile(
              title: recipe['title'] ?? 'Unknown Recipe',
              score: '${recipe['health_score'] ?? 0}',
              subtitle: recipe['description'] ?? '',
              time: '${recipe['prep_time'] ?? 0} mins',
              tag: 'By $author',
              image: recipe['image_url'] ?? '',
              onTap: () async {
                if (recipe['recipe_id'] != null) {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => CommunityRecipeDetailScreen(recipeId: recipe['recipe_id'])));
                  _silentRefresh();
                }
              },
            );
          }),
        const SizedBox(height: 50),
      ],
    );
  }

  Widget _buildMyRecipesContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Authored Recipes (${_myRecipes.length})', style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),

        if (_myRecipes.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.symmetric(vertical: 32.0), child: Text("You haven't uploaded any recipes yet.", style: TextStyle(color: Colors.grey, fontSize: 14))))
        else
          ..._myRecipes.map((recipe) => Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SafeNetworkImage(imageUrl: recipe['image_url'] ?? '', width: 80, height: 80, fit: BoxFit.cover),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(recipe['title'] ?? 'Unknown Recipe', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () async {
                              final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => UploadRecipeScreen(recipeToEdit: recipe)));
                              if (result == true) _silentRefresh();
                            },
                            child: const Row(children: [Icon(Icons.edit, size: 16, color: Color(0xFF78B894)), SizedBox(width: 4), Text('Edit', style: TextStyle(color: Color(0xFF78B894), fontWeight: FontWeight.bold))]),
                          ),
                          const SizedBox(width: 24),
                          GestureDetector(
                            onTap: () => _confirmDelete(recipe['recipe_id']),
                            child: const Row(children: [Icon(Icons.delete, size: 16, color: Colors.red), SizedBox(width: 4), Text('Delete', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))]),
                          ),
                        ],
                      )
                    ],
                  ),
                )
              ],
            ),
          )),
        const SizedBox(height: 50),
      ],
    );
  }

  // --- NEW: REWARDS TAB CONTENT ---
  Widget _buildRewardsContent() {
    final int myCount = _myRecipes.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Milestone Summary Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFE2F0E8),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFF163329),
                child: Icon(Icons.card_giftcard, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('You have posted $myCount recipe${myCount == 1 ? '' : 's'}!', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF163329))),
                    const SizedBox(height: 2),
                    const Text('Share more healthy recipes to unlock grocery vouchers.', style: TextStyle(color: Color(0xFF2E7D32), fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        const Text('Available Vouchers', style: TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),

        if (_rewards.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.symmetric(vertical: 32.0), child: Text('No rewards available right now.', style: TextStyle(color: Colors.grey))))
        else
          ..._rewards.map((reward) {
            final int rewardId = reward['reward_id'];
            final int requiredCount = reward['required_recipes'] ?? 10;
            final double progress = (myCount / requiredCount).clamp(0.0, 1.0);
            final bool isUnlocked = myCount >= requiredCount;

            // Check if already claimed
            Map<String, dynamic>? claimRecord;
            for (var c in _claimedRewards) {
              if (c['reward_id'] == rewardId) {
                claimRecord = c;
                break;
              }
            }
            final bool isClaimed = claimRecord != null;

            return GestureDetector(
              onTap: () => _handleRewardTap(reward, claimRecord),
              child: Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isClaimed
                        ? const Color(0xFF78B894)
                        : (isUnlocked ? const Color(0xFF163329) : Colors.grey.shade200),
                    width: (isUnlocked || isClaimed) ? 1.5 : 1,
                  ),
                  boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.06), blurRadius: 8, spreadRadius: 1)],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            reward['title'] ?? 'Voucher',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF163329)),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isClaimed
                                ? const Color(0xFFE2F0E8)
                                : (isUnlocked ? const Color(0xFF163329) : Colors.grey.shade100),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isClaimed
                                    ? Icons.qr_code_2
                                    : (isUnlocked ? Icons.lock_open : Icons.lock_outline),
                                size: 14,
                                color: isClaimed
                                    ? const Color(0xFF2E7D32)
                                    : (isUnlocked ? Colors.white : Colors.grey),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isClaimed ? 'View QR' : (isUnlocked ? 'Claim' : 'Locked'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isClaimed
                                      ? const Color(0xFF2E7D32)
                                      : (isUnlocked ? Colors.white : Colors.grey),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(reward['description'] ?? '', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isUnlocked ? const Color(0xFF78B894) : const Color(0xFF13678A),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isClaimed
                          ? 'Redeemed • Code: ${claimRecord['voucher_code']}'
                          : '${myCount.clamp(0, requiredCount)} / $requiredCount recipes posted',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isUnlocked ? const Color(0xFF2E7D32) : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

        const SizedBox(height: 50),
      ],
    );
  }
}