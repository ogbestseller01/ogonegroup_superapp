// FILE: lib/screens/home/blogs_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/post_provider.dart';
import '../../models/post.dart';
import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../config/app_routes.dart';
import '../../widgets/app_network_image.dart';
import '../modals.dart';

const double _maxFeedWidth = 560;
const double _loadMoreThreshold = 400;
const Color _gold = Color(0xFFF2B93B);
const double _mediaRatio = 4 / 5;
const Duration _storyLifetime = Duration(hours: 24);
const List<Shadow> _shadows = [Shadow(color: Colors.black54, blurRadius: 8)];

class BlogsScreen extends StatefulWidget {
  /// If provided, only shows posts from this technician.
  final int? technicianId;

  const BlogsScreen({super.key, this.technicianId});

  @override
  State<BlogsScreen> createState() => _BlogsScreenState();
}

class _BlogsScreenState extends State<BlogsScreen> {
  final TextEditingController _filterController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Applying the filter also triggers a fetch.
        context.read<PostProvider>().setTechnicianFilter(widget.technicianId);
      }
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _filterController.dispose();
    super.dispose();
  }

  /// Loads the next page when the user nears the bottom.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - _loadMoreThreshold) {
      final provider = context.read<PostProvider>();
      if (provider.hasMore && !provider.isLoading) provider.fetchPosts();
    }
  }

  List<Post> _applyFilter(List<Post> posts) {
    final q = _filterQuery.trim().toLowerCase();
    if (q.isEmpty) return posts;
    return posts
        .where((p) => p.technicianName.toLowerCase().contains(q))
        .toList();
  }

  /// Posts published less than 24 hours ago (for the top avatar row only).
  List<Post> _recent(List<Post> posts) {
    final cutoff = DateTime.now().subtract(_storyLifetime);
    return posts
        .where((p) => (p.publishedAt ?? p.createdAt).isAfter(cutoff))
        .toList();
  }

  void _goToTechnicianDetail(int technicianId) {
    if (technicianId <= 0) return;
    Navigator.pushNamed(context, AppRoutes.technicianDetail,
        arguments: technicianId);
  }

  void _openImage(String url, String tag) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (_, __, ___) =>
            _FullscreenImageViewer(imagePath: url, heroTag: tag),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Widget _centered(Widget child) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxFeedWidth),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PostProvider>();
    final posts = provider.posts;
    final filtered = _applyFilter(posts);
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppTheme.primary,
          onRefresh: () => provider.fetchPosts(refresh: true),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics()),
            slivers: [
              _buildAppBar(theme, l10n, provider),
              SliverToBoxAdapter(
                child: _centered(
                    _buildSearchBar(theme, l10n, posts.length, filtered.length)),
              ),
              if (widget.technicianId == null && _recent(posts).isNotEmpty)
                SliverToBoxAdapter(child: _centered(_buildFundiRail(theme, _recent(posts)))),
              if (provider.isLoading && posts.isEmpty)
                const SliverFillRemaining(
                  child: Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  ),
                )
              else if (posts.isEmpty && provider.error != null)
                _state(
                  icon: Icons.cloud_off_rounded,
                  title: provider.error!,
                  action: l10n.retry,
                  onAction: () => provider.fetchPosts(refresh: true),
                )
              else if (posts.isEmpty)
                  _state(
                    icon: Icons.photo_camera_outlined,
                    title: l10n.noBlogPosts,
                    subtitle: l10n.blogEmptySubtitle,
                  )
                else if (filtered.isEmpty)
                    _state(
                      icon: Icons.search_off_rounded,
                      title: l10n.blogNoResults(_filterQuery),
                      action: provider.hasMore ? l10n.loadMorePosts : null,
                      onAction:
                      provider.isLoading ? null : () => provider.fetchPosts(),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                            (_, i) {
                          final post = filtered[i];
                          return _centered(_PostItem(
                            key: ValueKey(post.id),
                            post: post,
                            onImageTap: _openImage,
                            onTechnicianTap: _goToTechnicianDetail,
                            onLike: () =>
                                context.read<PostProvider>().likePost(post.id),
                          ));
                        },
                        childCount: filtered.length,
                      ),
                    ),
              if (provider.isLoading && posts.isNotEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: AppTheme.primary),
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(
      ThemeData theme, AppLocalizations l10n, PostProvider provider) {
    return SliverAppBar(
      pinned: true,
      floating: true,
      elevation: 0,
      scrolledUnderElevation: 1,
      backgroundColor: theme.scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () {
          if (widget.technicianId != null) {
            Navigator.pop(context);
          } else {
            Navigator.pushReplacementNamed(context, AppRoutes.home);
          }
        },
      ),
      titleSpacing: 0,
      title: Text(l10n.blog,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
      actions: [
        IconButton(
          tooltip: l10n.refresh,
          icon: provider.isLoading
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Icon(Icons.refresh_rounded),
          onPressed: provider.isLoading
              ? null
              : () => provider.fetchPosts(refresh: true),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildSearchBar(
      ThemeData theme, AppLocalizations l10n, int total, int shown) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: TextField(
        controller: _filterController,
        onChanged: (v) => setState(() => _filterQuery = v),
        decoration: InputDecoration(
          hintText: l10n.blogSearchHint,
          filled: true,
          fillColor: theme.colorScheme.surface,
          isDense: true,
          prefixIcon: const Icon(Icons.search_rounded, size: 22),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (total > 0)
                Text(
                  '${_filterQuery.isEmpty ? total : shown}',
                  style: TextStyle(
                      color: theme.hintColor, fontWeight: FontWeight.w700),
                ),
              if (_filterQuery.isEmpty)
                const SizedBox(width: 16)
              else
                IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 20),
                  onPressed: () {
                    _filterController.clear();
                    setState(() => _filterQuery = '');
                  },
                ),
            ],
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  /// Fundis with a new post. Tapping one opens their profile.
  Widget _buildFundiRail(ThemeData theme, List<Post> posts) {
    final fundis = <int, Post>{};
    for (final p in posts) {
      if (p.technicianId > 0) fundis.putIfAbsent(p.technicianId, () => p);
    }
    final list = fundis.values.toList();

    return SizedBox(
      height: 98,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: list.length,
        itemBuilder: (_, i) {
          final p = list[i];
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _goToTechnicianDetail(p.technicianId),
            child: SizedBox(
              width: 76,
              child: Column(
                children: [
                  const SizedBox(height: 4),
                  _Avatar(post: p, size: 58),
                  const SizedBox(height: 6),
                  Text(p.technicianName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Shared layout for the empty, error and no-results states.
  Widget _state({
    required IconData icon,
    required String title,
    String? subtitle,
    String? action,
    VoidCallback? onAction,
  }) {
    final theme = Theme.of(context);
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: theme.hintColor),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.hintColor)),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                style:
                FilledButton.styleFrom(backgroundColor: AppTheme.primary),
                onPressed: onAction,
                child: Text(action),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════ AVATAR ═════════════════════════

class _Avatar extends StatelessWidget {
  final Post post;
  final double size;

  const _Avatar({required this.post, required this.size});

  @override
  Widget build(BuildContext context) {
    final name = post.technicianName.trim();
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _gold, width: 2),
      ),
      child: ClipOval(
        child: SizedBox(
          width: size - 8,
          height: size - 8,
          child: AppNetworkImage(
            path: post.technicianAvatar,
            fallback: ColoredBox(
              color: AppTheme.primary,
              child: Center(
                child: Text(
                  name.isEmpty ? 'F' : name[0].toUpperCase(),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════ FEED CARD ═════════════════════════

class _PostItem extends StatefulWidget {
  final Post post;
  final void Function(String url, String tag) onImageTap;
  final void Function(int technicianId) onTechnicianTap;
  final VoidCallback onLike;

  const _PostItem({
    super.key,
    required this.post,
    required this.onImageTap,
    required this.onTechnicianTap,
    required this.onLike,
  });

  @override
  State<_PostItem> createState() => _PostItemState();
}

class _PostItemState extends State<_PostItem> {
  final PageController _pageController = PageController();
  bool _heart = false;
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _doubleTapLike() {
    HapticFeedback.mediumImpact();
    if (!widget.post.likedByUser) widget.onLike();
    setState(() => _heart = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _heart = false);
    });
  }

  void _openPostModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PostModal(post: widget.post),
    );
  }

  String _ago(DateTime t, AppLocalizations l10n) {
    final d = DateTime.now().difference(t);
    if (d.inDays > 7) return '${t.day}/${t.month}/${t.year}';
    if (d.inDays > 0) return l10n.timeDaysAgo(d.inDays);
    if (d.inHours > 0) return l10n.timeHoursAgo(d.inHours);
    if (d.inMinutes > 0) return l10n.timeMinutesAgo(d.inMinutes);
    return l10n.timeJustNow;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final post = widget.post;
    final liked = post.likedByUser;
    final imageCount = post.images.length;
    final onMedia = post.hasImages;
    final fg = onMedia ? Colors.white : theme.colorScheme.onSurface;
    final shadows = onMedia ? _shadows : null;

    final initialAvatar = Container(
      color: theme.colorScheme.surface,
      alignment: Alignment.center,
      child: Text(
        post.technicianName.isNotEmpty
            ? post.technicianName[0].toUpperCase()
            : 'F',
        style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary),
      ),
    );

    Widget action(IconData icon, Color color, int n, VoidCallback onTap) {
      return InkResponse(
        onTap: onTap,
        radius: 32,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Icon(icon, size: 34, color: color, shadows: shadows),
              const SizedBox(height: 2),
              Text(
                '$n',
                style: theme.textTheme.bodySmall?.copyWith(
                    color: fg, fontWeight: FontWeight.w700, shadows: shadows),
              ),
            ],
          ),
        ),
      );
    }

    // Right rail: avatar, like, comment, menu
    final rail = Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => widget.onTechnicianTap(post.technicianId),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _gold, width: 2),
              ),
              child: ClipOval(
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: AppNetworkImage(
                      path: post.technicianAvatar, fallback: initialAvatar),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          action(
            liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            liked ? Colors.red : fg,
            post.likesCount,
                () {
              HapticFeedback.selectionClick();
              widget.onLike();
            },
          ),
          const SizedBox(height: 8),
          action(Icons.chat_bubble_outline_rounded, fg, post.commentsCount,
              _openPostModal),
          const SizedBox(height: 4),
          PopupMenuButton<String>(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            icon: Icon(Icons.more_horiz_rounded, color: fg, shadows: shadows),
            onSelected: (v) {
              if (v == 'profile') widget.onTechnicianTap(post.technicianId);
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(l10n.viewProfile),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    // Name + time
    final author = GestureDetector(
      onTap: () => widget.onTechnicianTap(post.technicianId),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            post.technicianName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
                color: fg, fontWeight: FontWeight.w800, shadows: shadows),
          ),
          Text(
            _ago(post.createdAt, l10n),
            style: theme.textTheme.bodySmall?.copyWith(
                color: fg.withValues(alpha: 0.8), shadows: shadows),
          ),
        ],
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      color: theme.colorScheme.surface,
      child: !post.hasImages
          ? Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [Expanded(child: author), rail],
        ),
      )
          : Stack(
        children: [
          _media(post),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 260,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black54],
                  ),
                ),
              ),
            ),
          ),
          Positioned(right: 6, bottom: 12, child: rail),
          Positioned(left: 14, right: 76, bottom: 18, child: author),
          if (imageCount > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < imageCount; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin:
                        const EdgeInsets.symmetric(horizontal: 2.5),
                        width: _page == i ? 7 : 5,
                        height: _page == i ? 7 : 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                          _page == i ? Colors.white : Colors.white54,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 4:5 carousel: tap for fullscreen, double tap to like.
  Widget _media(Post post) {
    return GestureDetector(
      onDoubleTap: _doubleTapLike,
      child: AspectRatio(
        aspectRatio: _mediaRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: post.images.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) {
                final tag = 'post-image-${post.id}-$i';
                return GestureDetector(
                  onTap: () => widget.onImageTap(post.images[i], tag),
                  child: Hero(
                    tag: tag,
                    child: AppNetworkImage(
                        path: post.images[i], width: double.infinity),
                  ),
                );
              },
            ),
            IgnorePointer(
              child: AnimatedScale(
                scale: _heart ? 1.2 : 0.5,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: AnimatedOpacity(
                  opacity: _heart ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: const Icon(
                    Icons.favorite_rounded,
                    size: 96,
                    color: Colors.white,
                    shadows: [Shadow(color: Colors.black38, blurRadius: 20)],
                  ),
                ),
              ),
            ),
            if (post.images.length > 1)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_page + 1}/${post.images.length}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════ FULLSCREEN IMAGE ═══════════════════════════

class _FullscreenImageViewer extends StatelessWidget {
  final String imagePath;
  final String heroTag;

  const _FullscreenImageViewer(
      {required this.imagePath, required this.heroTag});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Colors.black87,
      body: Stack(
        children: [
          Center(
            child: Hero(
              tag: heroTag,
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4,
                child: AppNetworkImage(
                  path: imagePath,
                  fit: BoxFit.contain,
                  fallback: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.broken_image,
                          size: 60, color: Colors.white54),
                      const SizedBox(height: 8),
                      Text(l10n.imageNotAvailable,
                          style: const TextStyle(color: Colors.white54)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: SafeArea(
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: Colors.black45),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}