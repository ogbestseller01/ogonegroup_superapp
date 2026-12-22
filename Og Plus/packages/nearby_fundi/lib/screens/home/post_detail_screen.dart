// FILE: lib/screens/blog/post_detail_screen.dart
// Post = images by a fundi, with likes and comments.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../services/api_service.dart';
import '../../providers/post_provider.dart';
import '../../models/post.dart';
import '../../config/app_theme.dart';
import '../../widgets/app_network_image.dart';
import '../../l10n/app_localizations.dart';

const double _maxWidth = 560;
const Color _gold = Color(0xFFF2B93B);
const double _mediaRatio = 4 / 5;
const List<Shadow> _shadows = [Shadow(color: Colors.black54, blurRadius: 8)];

class PostDetailScreen extends StatefulWidget {
  final int postId;
  const PostDetailScreen({super.key, required this.postId});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late Future<Post?> _postFuture;
  final TextEditingController _commentController = TextEditingController();
  final PageController _pageController = PageController();
  final ApiService _api = ApiService();

  bool _isSubmittingComment = false;
  bool _heart = false;
  int _imageIndex = 0;

  @override
  void initState() {
    super.initState();
    _postFuture = _fetchPost();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _loadPost() {
    setState(() => _postFuture = _fetchPost());
  }

  Future<Post?> _fetchPost() async {
    try {
      final res = await _api.getPostDetail(widget.postId);
      if (res.success && res.data != null) {
        final post = Post.fromJson(res.data);
        // Drafts are never shown in the app.
        if (post.isDraft) return null;
        return post;
      }
    } catch (_) {}
    return null;
  }

  void _snack(String message, {Color? color, int seconds = 3}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color ?? Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: Duration(seconds: seconds),
      ),
    );
  }

  Future<void> _addComment() async {
    final comment = _commentController.text.trim();
    if (comment.isEmpty) {
      _snack('Please write a comment');
      return;
    }

    setState(() => _isSubmittingComment = true);

    try {
      final res = await _api.commentOnPost(widget.postId, comment);

      if (res.success) {
        _commentController.clear();
        _loadPost();
        if (mounted) {
          // Update just this post in the feed (no full feed reload)
          context.read<PostProvider>().refreshPost(widget.postId);
        }
        _snack('Comment added successfully!', color: Colors.green, seconds: 2);
      } else {
        _snack(res.message ?? 'Failed to add comment', seconds: 4);
      }
    } catch (e) {
      _snack('Error: $e', seconds: 4);
    } finally {
      if (mounted) setState(() => _isSubmittingComment = false);
    }
  }

  Future<void> _toggleLike() async {
    await context.read<PostProvider>().likePost(widget.postId);
    if (mounted) _loadPost();
  }

  void _doubleTapLike(Post post) {
    HapticFeedback.mediumImpact();
    if (!post.likedByUser) _toggleLike();
    setState(() => _heart = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _heart = false);
    });
  }

  // ==============================================================
  // BUILD
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          l10n.blog,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadPost,
          ),
        ],
      ),
      body: FutureBuilder<Post?>(
        future: _postFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || snapshot.data == null) {
            return _buildError(theme, l10n);
          }

          final post = snapshot.data!;

          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPost(theme, post),

                    Divider(
                      height: 24,
                      thickness: 1,
                      color: theme.dividerColor.withValues(alpha: 0.4),
                    ),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        l10n.comments,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    _buildComments(theme, l10n, post),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: _buildCommentInput(theme, l10n),
    );
  }

  // ==============================================================
  // PARTS
  // ==============================================================

  Widget _buildError(ThemeData theme, AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.error.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 56,
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.noContent,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _loadPost,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.retry),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Media with the action rail and author laid over it.
  Widget _buildPost(ThemeData theme, Post post) {
    if (!post.hasImages) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: _buildAuthorRow(theme, post)),
            _buildActionsRow(theme, post),
          ],
        ),
      );
    }

    final count = post.images.length;

    return Stack(
      children: [
        _buildImageGallery(theme, post),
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
        Positioned(right: 6, bottom: 12, child: _buildActionsRow(theme, post)),
        Positioned(
          left: 14,
          right: 76,
          bottom: 18,
          child: _buildAuthorRow(theme, post),
        ),
        if (count > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < count; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: i == _imageIndex ? 7 : 5,
                      height: i == _imageIndex ? 7 : 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _imageIndex ? Colors.white : Colors.white54,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAuthorRow(ThemeData theme, Post post) {
    final onMedia = post.hasImages;
    final fg = onMedia ? Colors.white : theme.colorScheme.onSurface;
    final shadows = onMedia ? _shadows : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          post.technicianName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            color: fg,
            fontWeight: FontWeight.w800,
            shadows: shadows,
          ),
        ),
        Text(
          _formatDate(post.createdAt),
          style: theme.textTheme.bodySmall?.copyWith(
            color: fg.withValues(alpha: 0.8),
            shadows: shadows,
          ),
        ),
      ],
    );
  }

  Widget _buildImageGallery(ThemeData theme, Post post) {
    final multiple = post.images.length > 1;

    return GestureDetector(
      onDoubleTap: () => _doubleTapLike(post),
      child: AspectRatio(
        aspectRatio: _mediaRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: post.images.length,
              onPageChanged: (i) => setState(() => _imageIndex = i),
              itemBuilder: (_, i) => SizedBox.expand(
                child: AppNetworkImage(
                  path: post.images[i],
                  fit: BoxFit.cover,
                  width: double.infinity,
                  fallback: Container(
                    color: theme.colorScheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: Icon(Icons.broken_image,
                        size: 56, color: theme.hintColor),
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _heart ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: AnimatedScale(
                  scale: _heart ? 1.15 : 0.6,
                  duration: const Duration(milliseconds: 250),
                  child: const Icon(
                    Icons.favorite_rounded,
                    size: 96,
                    color: Colors.white,
                    shadows: [Shadow(color: Colors.black38, blurRadius: 16)],
                  ),
                ),
              ),
            ),
            if (multiple)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_imageIndex + 1}/${post.images.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsRow(ThemeData theme, Post post) {
    final liked = post.likedByUser;
    final onMedia = post.hasImages;
    final fg = onMedia ? Colors.white : theme.colorScheme.onSurface;
    final shadows = onMedia ? _shadows : null;
    final countStyle = theme.textTheme.bodySmall?.copyWith(
      color: fg,
      fontWeight: FontWeight.w700,
      shadows: shadows,
    );

    final initial = post.technicianName.trim().isEmpty
        ? '?'
        : post.technicianName.trim()[0].toUpperCase();

    final initialAvatar = Container(
      color: theme.colorScheme.surface,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: AppTheme.primary,
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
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
                  path: post.technicianAvatar,
                  fallback: initialAvatar,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          InkResponse(
            onTap: () {
              HapticFeedback.selectionClick();
              _toggleLike();
            },
            radius: 32,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Column(
                children: [
                  Icon(
                    liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: liked ? Colors.red : fg,
                    size: 34,
                    shadows: shadows,
                  ),
                  const SizedBox(height: 2),
                  Text('${post.likesCount}', style: countStyle),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Column(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: fg,
                  size: 32,
                  shadows: shadows,
                ),
                const SizedBox(height: 2),
                Text('${post.commentsCount}', style: countStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComments(ThemeData theme, AppLocalizations l10n, Post post) {
    if (post.comments.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        alignment: Alignment.center,
        child: Column(
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 44,
              color: theme.hintColor.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.noCommentsYet,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
            ),
          ],
        ),
      );
    }

    return Column(
      children: post.comments.map((comment) {
        final initial = comment.userName.trim().isEmpty
            ? '?'
            : comment.userName.trim()[0].toUpperCase();

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${comment.userName}  ',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          TextSpan(text: comment.comment),
                        ],
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatDate(comment.createdAt),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: theme.hintColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCommentInput(ThemeData theme, AppLocalizations l10n) {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          8 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          border: Border(
            top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.4)),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                ),
                child: TextField(
                  controller: _commentController,
                  enabled: !_isSubmittingComment,
                  decoration: InputDecoration(
                    hintText: l10n.writeComment,
                    hintStyle: TextStyle(color: theme.hintColor, fontSize: 14),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  maxLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _addComment(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _isSubmittingComment
                ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            )
                : IconButton(
              icon: const Icon(Icons.send_rounded, color: AppTheme.primary),
              onPressed: _addComment,
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);

    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }
}