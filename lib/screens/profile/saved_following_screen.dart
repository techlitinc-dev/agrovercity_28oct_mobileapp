import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/profile_models.dart';
import '../../services/api_service.dart';
import '../../theme/app_colors.dart';

class SavedFollowingScreen extends StatefulWidget {
  const SavedFollowingScreen({super.key});

  @override
  State<SavedFollowingScreen> createState() => _SavedFollowingScreenState();
}

class _SavedFollowingScreenState extends State<SavedFollowingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;

  List<SavedItem> _savedItems = [];
  List<FollowedUser> _followedUsers = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final saved = await ApiService.getSavedItems();
      final follows = await ApiService.getFollows();
      if (mounted) {
        setState(() {
          _savedItems = saved;
          _followedUsers = follows;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleUnsave(SavedItem item) async {
    final success = await ApiService.unsaveItem(item.kind, item.refId);
    if (success && mounted) {
      setState(() {
        _savedItems.removeWhere((e) => e.refId == item.refId && e.kind == item.kind);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Removed "${item.title}" from saved items on server'),
          backgroundColor: AppColors.textDark,
        ),
      );
    }
  }

  Future<void> _handleUnfollow(FollowedUser user) async {
    final success = await ApiService.unfollowUser(user.userId);
    if (success && mounted) {
      setState(() {
        _followedUsers.removeWhere((e) => e.userId == user.userId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unfollowed ${user.name} on server'),
          backgroundColor: AppColors.textDark,
        ),
      );
    }
  }

  Future<void> _handleSaveSampleArticle() async {
    final success = await ApiService.saveItem(
      kind: 'article',
      refId: 'art_drip_fertigation_${DateTime.now().millisecondsSinceEpoch % 1000}',
      title: 'Automated Drip Fertigation Schedules for Rabi Season',
      snapshot: {
        'author': 'Dr. Arvind Sharma',
        'category': 'Water Management',
        'readTime': '3 min read',
      },
    );
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New article saved to backend /v1/users/me/saved!'),
          backgroundColor: AppColors.primaryGreen,
        ),
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F6F0),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1E5833), size: 26),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Saved & Following',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF1E5833),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark_add_rounded, color: Color(0xFF1E5833)),
            tooltip: 'Save New Item',
            onPressed: _handleSaveSampleArticle,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
          : RefreshIndicator(
              color: AppColors.primaryGreen,
              onRefresh: _loadData,
              child: Column(
                children: [
                  // Tab selector
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x08000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorColor: AppColors.primaryGreen,
                      indicatorWeight: 3,
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelColor: AppColors.primaryGreen,
                      unselectedLabelColor: const Color(0xFF64748B),
                      labelStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                      unselectedLabelStyle:
                          GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
                      tabs: [
                        Tab(text: 'Saved Items (${_savedItems.length})'),
                        Tab(text: 'Following (${_followedUsers.length})'),
                      ],
                    ),
                  ),

                  // Tab Views
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildSavedItemsList(),
                        _buildFollowedUsersList(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSavedItemsList() {
    if (_savedItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bookmark_border_rounded, size: 56, color: Color(0xFFCBD5E1)),
            const SizedBox(height: 12),
            Text(
              'No saved items yet',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _handleSaveSampleArticle,
              icon: const Icon(Icons.add_rounded, color: AppColors.primaryGreen),
              label: const Text('Save Sample Advisory Article',
                  style: TextStyle(color: AppColors.primaryGreen)),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: _savedItems.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _savedItems[index];
        IconData itemIcon = Icons.article_rounded;
        Color itemColor = const Color(0xFF1E7B44);

        if (item.kind == 'mandi-rate') {
          itemIcon = Icons.trending_up_rounded;
          itemColor = const Color(0xFFE65100);
        } else if (item.kind == 'tree') {
          itemIcon = Icons.park_rounded;
          itemColor = const Color(0xFF2E7D32);
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: itemColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(itemIcon, color: itemColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.kind.toUpperCase(),
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                    if (item.snapshot.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.snapshot.entries
                            .take(2)
                            .map((e) => '${e.key}: ${e.value}')
                            .join(' • '),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.bookmark_remove_rounded, color: Color(0xFFDC2626)),
                tooltip: 'Remove from Saved',
                onPressed: () => _handleUnsave(item),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFollowedUsersList() {
    if (_followedUsers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.people_outline_rounded, size: 56, color: Color(0xFFCBD5E1)),
            const SizedBox(height: 12),
            Text(
              'Not following any experts or buyers yet',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: _followedUsers.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final user = _followedUsers[index];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFE8F5E9),
                child: Text(
                  user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E7B44),
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.persona,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  side: const BorderSide(color: Color(0xFFFECACA)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                onPressed: () => _handleUnfollow(user),
                child: Text(
                  'Following',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
