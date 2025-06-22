import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:zic_flutter/core/models/community.dart';
import 'package:zic_flutter/core/app_theme.dart';
import 'package:zic_flutter/core/providers/community_posts_provider.dart';
import 'package:zic_flutter/core/providers/user_provider.dart';
import 'package:zic_flutter/screens/post/create_post/create_post.dart';
import 'package:zic_flutter/widgets/post_items/feed_posts_list.dart';

class CommunityProfileScreen extends ConsumerStatefulWidget {
  final Community community;

  const CommunityProfileScreen({super.key, required this.community});

  @override
  ConsumerState<CommunityProfileScreen> createState() =>
      _CommunityProfileScreenState();
}

class _CommunityProfileScreenState extends ConsumerState<CommunityProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        floatingActionButton: _buildFloatingActionButton(ref),
        body: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(joinedCommunitiesProvider);
            ref.invalidate(joinedCommunitiesPostsProvider);
            ref.invalidate(communityPostsProvider(widget.community.id));
          },
          child: CustomScrollView(
            slivers: [
              // Header cu banner și titlu
              SliverAppBar(
                //title: Text(widget.community.name),
                floating: true,
                expandedHeight: 200,
                flexibleSpace: FlexibleSpaceBar(
                  background:
                      widget.community.bannerUrl.isNotEmpty
                          ? Image.network(
                            widget.community.bannerUrl,
                            fit: BoxFit.cover,
                          )
                          : Container(
                            color: AppTheme.foregroundColor(
                              context,
                            ).withValues(alpha: 0.1),
                            child: Icon(
                              TablerIcons.users_group,
                              size: 64,
                              color: AppTheme.foregroundColor(context),
                            ),
                          ),
                ),
                pinned: true,
                leading: IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: AppTheme.foregroundColor(
                      context,
                    ).withValues(alpha: 0.3),
                  ),
                  icon: Icon(
                    TablerIcons.arrow_left,
                    color: AppTheme.backgroundColor(context),
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
                actions: [
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.foregroundColor(
                        context,
                      ).withValues(alpha: 0.3),
                    ),
                    icon: Icon(
                      TablerIcons.share,
                      color: AppTheme.backgroundColor(context),
                    ),
                    onPressed: () {
                      // TODO: Implement share functionality
                    },
                  ),
                  PopupMenuButton(
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.foregroundColor(
                        context,
                      ).withValues(alpha: 0.3),
                      foregroundColor: AppTheme.backgroundColor(context),
                    ),
                    itemBuilder:
                        (context) => [
                          const PopupMenuItem(
                            value: 'invite',
                            child: Text('Invite friends'),
                          ),
                          const PopupMenuItem(
                            value: 'settings',
                            child: Text('Community settings'),
                          ),
                        ],
                  ),
                ],
              ),

              // Conținut principal
              SliverList(
                delegate: SliverChildListDelegate([
                  // Titlu și descriere
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Text(
                          widget.community.name,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),

                        _buildDescription(context),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: _buildActionButtons(context, ref),
                  ),

                  // Tab bar
                  TabBar(
                    controller: _tabController,
                    tabs: const [Tab(text: 'Posts'), Tab(text: 'About')],
                    labelColor: AppTheme.foregroundColor(context),
                    indicatorColor: AppTheme.foregroundColor(context),
                    //indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: AppTheme.foregroundColor(
                      context,
                    ).withValues(alpha: 0.5).withValues(alpha: 0.1),
                    unselectedLabelColor:
                        AppTheme.isDark(context)
                            ? AppTheme.foregroundColor(
                              context,
                            ).withValues(alpha: 0.5)
                            : AppTheme.foregroundColor(
                              context,
                            ).withValues(alpha: 0.5),
                  ),

                  // Tab bar view
                  SizedBox(
                    height:
                        MediaQuery.of(
                          context,
                        ).size.height, // Adjust height as needed
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        // Posts tab
                        _buildPostsTab(),

                        // About tab
                        _buildAboutTab(),
                      ],
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Add this state variable to your state class
  bool _isDescriptionExpanded = false;

  Widget _buildDescription(BuildContext context) {
    final description = widget.community.description;
    final shouldCollapse = description.length > 100 && !_isDescriptionExpanded;

    return GestureDetector(
      onTap: () {
        if (description.length > 100) {
          setState(() {
            _isDescriptionExpanded = !_isDescriptionExpanded;
          });
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            shouldCollapse
                ? '${description.substring(0, 100)}...'
                : description,
            style: TextStyle(
              fontSize: 16,
              height: 1.4,
              color: AppTheme.foregroundColor(context).withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActionButton(WidgetRef ref) {
    final userAsync = ref.read(userProvider);
    final currentUser = userAsync.value;
    if (currentUser == null) return const SizedBox();

    final isMember = widget.community.members.any((m) => m == currentUser.id);
    final isAdmin = widget.community.admins.any((a) => a == currentUser.id);

    if (isMember || isAdmin) {
      return FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (context) => CreatePost(initialAudience: widget.community.id),
            ),
          );
        },
        child: const Icon(TablerIcons.plus),
      );
    }
    return const SizedBox();
  }

  Widget _buildActionButtons(BuildContext context, WidgetRef ref) {
    final userAsync = ref.read(userProvider);
    final currentUser = userAsync.value;
    if (currentUser == null) {
      return Center(
        child: Text(
          'Please log in to join the community.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    //final isMember = widget.community.members.any((m) => m == currentUser.id);

    return Row(
      children: [
        Text(
          '${widget.community.members.length} Members',
          style: TextStyle(
            fontSize: 16,
            color: AppTheme.foregroundColor(context).withValues(alpha: 0.8),
          ),
        ),

        const Spacer(),

        IconButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.foregroundColor(context),
            foregroundColor: AppTheme.backgroundColor(context),
          ),
          onPressed: () {},
          icon: const Icon(TablerIcons.user_plus),
        ),

        const SizedBox(width: 8),

        IconButton(
          //add border
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.foregroundColor(
              context,
            ).withValues(alpha: 0.1),
            foregroundColor: AppTheme.foregroundColor(context),
          ),
          onPressed: () {},
          icon: Icon(TablerIcons.door_exit),
        ),
      ],
    );
  }

  Widget _buildPostsTab() {
    final userAsync = ref.read(userProvider);
    final currentUser = userAsync.value;
    if (currentUser == null) {
      return Center(
        child: Text(
          'Please log in to view posts.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return ListView(
      children: [
        FeedPostsList(userId: currentUser.id, feedType: widget.community.id),
      ],
    );
  }

  Widget _buildAboutTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Community Info Section
          _buildCommunityInfoSection(),
          const SizedBox(height: 24),

          // Divider
          Divider(
            color:
                AppTheme.isDark(context)
                    ? AppTheme.foregroundColor(context).withValues(alpha: 0.5)
                    : AppTheme.foregroundColor(context).withValues(alpha: 0.8),
            thickness: 0.2,
          ),

          // 2. Rules Section
          _buildRulesSection(),
          const SizedBox(height: 24),

          Divider(
            color:
                AppTheme.isDark(context)
                    ? AppTheme.foregroundColor(context).withValues(alpha: 0.5)
                    : AppTheme.foregroundColor(context).withValues(alpha: 0.8),
            thickness: 0.2,
          ),

          // 3. Admins Section
          _buildAdminsSection(),
          const SizedBox(height: 16),

          Divider(
            color: AppTheme.foregroundColor(context).withValues(alpha: 0.2),
            thickness: 0.2,
          ),

          // 4. Members Section
          _buildMembersSection(),
        ],
      ),
    );
  }

  Widget _buildCommunityInfoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Community Info',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),

        // Description
        Text(
          widget.community.description,
          style: TextStyle(
            fontSize: 16,
            color: AppTheme.foregroundColor(context).withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(height: 16),

        if (widget.community.onlyAdminsCanPost)
          Row(
            children: [
              Icon(
                TablerIcons.shield,
                size: 20,
                color: AppTheme.foregroundColor(context).withValues(alpha: 0.8),
              ),
              const SizedBox(width: 8),
              Text(
                'Only admins can post',
                style: TextStyle(
                  fontSize: 16,
                  color: AppTheme.foregroundColor(
                    context,
                  ).withValues(alpha: 0.8),
                ),
              ),
            ],
          ),

        if (widget.community.onlyAdminsCanPost) const SizedBox(height: 20),

        if (widget.community.allowAnonymousPosts)
          Row(
            children: [
              Icon(
                TablerIcons.spy,
                size: 20,
                color: AppTheme.foregroundColor(context).withValues(alpha: 0.8),
              ),
              const SizedBox(width: 8),
              Text(
                'Anonymous posts are enabled',
                style: TextStyle(
                  fontSize: 16,
                  color: AppTheme.foregroundColor(
                    context,
                  ).withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        if (widget.community.allowAnonymousPosts) const SizedBox(height: 20),

        // Created at
        Row(
          children: [
            Icon(
              TablerIcons.calendar,
              size: 20,
              color: AppTheme.foregroundColor(context).withValues(alpha: 0.8),
            ),
            const SizedBox(width: 8),
            Text(
              'Created at ${_formatDate(widget.community.createdAt)}',
              style: TextStyle(
                fontSize: 16,
                color: AppTheme.foregroundColor(context).withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRulesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rules',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),

        if (widget.community.rules.isEmpty)
          Text('No rules specified yet.', style: TextStyle(fontSize: 18)),

        if (widget.community.rules.isNotEmpty)
          Column(
            children:
                widget.community.rules
                    .asMap()
                    .entries
                    .map(
                      (entry) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppTheme.foregroundColor(
                                  context,
                                ).withValues(alpha: 0.3),
                              ),
                              child: Center(
                                child: Text(
                                  '${entry.key + 1}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                entry.value,
                                style: TextStyle(
                                  fontSize: 16,
                                  color: AppTheme.foregroundColor(
                                    context,
                                  ).withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
          ),
      ],
    );
  }

  Widget _buildAdminsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Admins',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        InkWell(
          onTap: () {
            // TODO: Navigate to admins list screen
          },

          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              children: [
                Text(
                  '${widget.community.admins.length} admins',
                  style: TextStyle(fontSize: 16),
                ),
                const Spacer(),
                const Icon(TablerIcons.chevron_right),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMembersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Members',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        InkWell(
          onTap: () {
            // TODO: Navigate to members list screen
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              children: [
                Text(
                  '${widget.community.members.length} members',
                  style: TextStyle(fontSize: 16),
                ),
                const Spacer(),
                const Icon(TablerIcons.chevron_right),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'unknown date';
    final formatter = DateFormat('MMMM d, y');
    return formatter.format(date);
  }
}
