import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/portfolio.dart';
import '../../providers/portfolio_provider.dart';
import '../../utils/image_utils.dart';

const int _maxImages = 10;
const double _maxWidth = 640;
const Color _gold = Color(0xFFF2B93B);

// ═══════════════════════════ MAIN SCREEN ═══════════════════════════════════

class FundiPortfolioScreen extends StatefulWidget {
  const FundiPortfolioScreen({super.key});

  @override
  State<FundiPortfolioScreen> createState() => _FundiPortfolioScreenState();
}

class _FundiPortfolioScreenState extends State<FundiPortfolioScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PortfolioProvider>().loadPortfolio();
    });
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppTheme.error : AppTheme.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openForm({PortfolioItem? item}) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _PortfolioFormPage(item: item),
      ),
    );
    if (ok == null || !mounted) return;

    final l10n = AppLocalizations.of(context)!;
    if (ok) {
      _snack(item != null ? l10n.postUpdated : l10n.postCreated);
    } else {
      _snack(context.read<PortfolioProvider>().error ?? l10n.failedToSavePost, error: true);
    }
  }

  Future<void> _openViewer(PortfolioItem item) async {
    final action = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => _PortfolioViewerPage(item: item)),
    );
    if (!mounted || action == null) return;
    if (action == 'edit') _openForm(item: item);
    if (action == 'delete') _deleteItem(item);
  }

  Future<void> _deleteItem(PortfolioItem item) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(l10n.deletePostTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(l10n.deletePostConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.error),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<PortfolioProvider>();
    final ok = await provider.deletePortfolio(item.id);
    if (!mounted) return;
    if (ok) {
      _snack(l10n.postDeleted);
    } else {
      _snack(provider.error ?? l10n.deleteFailed, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<PortfolioProvider>();
    final theme = Theme.of(context);
    final items = provider.items;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppTheme.primary,
          onRefresh: () => context.read<PortfolioProvider>().loadPortfolio(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // ── Header ───────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      _SoftIconButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        tooltip: l10n.back,
                        onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.home),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 5,
                        height: 28,
                        decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.myPortfolio,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                      _SoftIconButton(
                        icon: Icons.refresh_rounded,
                        tooltip: l10n.refresh,
                        loading: provider.isLoading,
                        onTap: provider.isLoading
                            ? null
                            : () => context.read<PortfolioProvider>().loadPortfolio(),
                      ),
                      const SizedBox(width: 8),
                      _SoftIconButton(
                        icon: Icons.add_rounded,
                        tooltip: l10n.addPost,
                        filled: true,
                        onTap: () => _openForm(),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Content ──────────────────────────────────────
              if (provider.isLoading && items.isEmpty)
                const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
              else if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyState(onCreate: () => _openForm()),
                )
              else ...[
                  // counter row
                  SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: _maxWidth),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                          child: Row(
                            children: [
                              const Icon(Icons.grid_on_rounded, size: 18, color: AppTheme.primary),
                              const SizedBox(width: 8),
                              Text(
                                '${items.length}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: _maxWidth),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 2,
                            mainAxisSpacing: 2,
                          ),
                          itemCount: items.length,
                          itemBuilder: (_, i) => _GridTile(
                            item: items[i],
                            onTap: () => _openViewer(items[i]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────── SOFT ICON BUTTON ─────────────

class _SoftIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool filled;
  final bool loading;

  const _SoftIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.filled = false,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : AppTheme.primary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? AppTheme.primary : AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: loading
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : Icon(icon, size: 22, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────── EMPTY STATE ─────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyState({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.primary, width: 2),
              ),
              child: const Icon(Icons.photo_library_outlined, size: 44, color: AppTheme.primary),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.noPostsYet,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.uploadPhotosToShowcase,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                minimumSize: const Size(160, 52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.createPost),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────── GRID TILE ─────────────

class _GridTile extends StatelessWidget {
  final PortfolioItem item;
  final VoidCallback onTap;

  const _GridTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cover = item.images.isNotEmpty ? item.images.first.url : null;
    final multiple = item.images.length > 1;

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
            child: cover == null
                ? Icon(Icons.image_outlined, color: theme.hintColor)
                : Image.network(
              ImageUtils.getFullImageUrl(cover),
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              },
              errorBuilder: (_, __, ___) => Icon(Icons.broken_image, color: theme.hintColor),
            ),
          ),
          if (multiple)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.collections_rounded, size: 12, color: Colors.white),
                    const SizedBox(width: 3),
                    Text(
                      '${item.images.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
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
}

// ═══════════════════════════ VIEWER PAGE ═══════════════════════════════════
// Pops with 'edit' or 'delete' so the main screen runs the action.

class _PortfolioViewerPage extends StatefulWidget {
  final PortfolioItem item;
  const _PortfolioViewerPage({required this.item});

  @override
  State<_PortfolioViewerPage> createState() => _PortfolioViewerPageState();
}

class _PortfolioViewerPageState extends State<_PortfolioViewerPage> {
  final _pageC = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageC.dispose();
    super.dispose();
  }

  String _ago(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inDays > 7) return '${t.day}/${t.month}/${t.year}';
    if (d.inDays > 0) return '${d.inDays}d';
    if (d.inHours > 0) return '${d.inHours}h';
    if (d.inMinutes > 0) return '${d.inMinutes}m';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final images = widget.item.images;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          l10n.myPortfolio,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          PopupMenuButton<String>(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (v) => Navigator.pop(context, v),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  leading: const Icon(Icons.edit_outlined, color: AppTheme.primary),
                  title: Text(l10n.editImages),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppTheme.error),
                  title: Text(l10n.deletePost, style: const TextStyle(color: AppTheme.error)),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pageC,
                      itemCount: images.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        child: Image.network(
                          ImageUtils.getFullImageUrl(images[i].url),
                          fit: BoxFit.cover,
                          width: double.infinity,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return const Center(child: CircularProgressIndicator());
                          },
                          errorBuilder: (_, __, ___) => Center(
                            child: Text(l10n.imageNotAvailable, textAlign: TextAlign.center),
                          ),
                        ),
                      ),
                    ),
                    if (images.length > 1)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_page + 1}/${images.length}',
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
              const SizedBox(height: 12),
              if (images.length > 1)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < images.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: _page == i ? 8 : 6,
                        height: _page == i ? 8 : 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _page == i
                              ? AppTheme.primary
                              : theme.colorScheme.onSurface.withValues(alpha: 0.25),
                        ),
                      ),
                  ],
                ),
              if (widget.item.createdAt != null) ...[
                const SizedBox(height: 10),
                Text(
                  _ago(widget.item.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════ CREATE / EDIT PAGE ════════════════════════════
// Create: uploads are published right away. Edit: add new photos / remove
// existing photos; the status is never touched from the app.

class _Pic {
  final String? url; // existing (network)
  final int? id; // existing image id
  final String? path; // new (local file)
  const _Pic.existing(this.url, this.id) : path = null;
  const _Pic.local(this.path)
      : url = null,
        id = null;
  bool get isNew => path != null;
}

class _PortfolioFormPage extends StatefulWidget {
  final PortfolioItem? item;
  const _PortfolioFormPage({this.item});

  @override
  State<_PortfolioFormPage> createState() => _PortfolioFormPageState();
}

class _PortfolioFormPageState extends State<_PortfolioFormPage> {
  final _picker = ImagePicker();
  final _pageC = PageController();

  late final List<PortfolioImage> _existing =
  List<PortfolioImage>.of(widget.item?.images ?? const []);
  final List<String> _new = [];
  final List<int> _deletedIds = [];

  int _index = 0;
  bool _saving = false;

  bool get _isEdit => widget.item != null;
  int get _total => _existing.length + _new.length;

  List<_Pic> get _pics => [
    ..._existing.map((e) => _Pic.existing(e.url, e.id)),
    ..._new.map((e) => _Pic.local(e)),
  ];

  @override
  void dispose() {
    _pageC.dispose();
    super.dispose();
  }

  void _warn(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _addPhotos() async {
    final room = _maxImages - _total;
    if (room <= 0) return;
    // Resized so each photo stays under the server's 5 MB limit.
    final files = await _picker.pickMultiImage(
      imageQuality: 85,
      maxWidth: 1920,
      maxHeight: 1920,
    );
    if (files.isEmpty || !mounted) return;
    setState(() => _new.addAll(files.take(room).map((f) => f.path)));
  }

  void _removeAt(int i) {
    setState(() {
      if (i < _existing.length) {
        _deletedIds.add(_existing[i].id);
        _existing.removeAt(i);
      } else {
        _new.removeAt(i - _existing.length);
      }
      if (_index >= _total) _index = _total == 0 ? 0 : _total - 1;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_total == 0) {
      _warn(l10n.addAtLeastOnePhoto);
      return;
    }

    setState(() => _saving = true);
    final provider = context.read<PortfolioProvider>();

    final ok = _isEdit
        ? await provider.updatePortfolio(
      widget.item!.id,
      newImagePaths: List<String>.of(_new),
      deleteImageIds: List<int>.of(_deletedIds),
    )
        : await provider.addPortfolio(List<String>.of(_new));

    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
      return;
    }
    // Stay on the form so the selected photos are not lost.
    setState(() => _saving = false);
    _warn(provider.error ?? l10n.failedToSavePost);
  }

  Widget _pic(_Pic p) {
    if (p.isNew) return Image.file(File(p.path!), fit: BoxFit.cover);
    return Image.network(
      ImageUtils.getFullImageUrl(p.url ?? ''),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image)),
    );
  }

  Widget _preview(ThemeData theme, List<_Pic> pics) {
    final l10n = AppLocalizations.of(context)!;

    if (pics.isEmpty) {
      return InkWell(
        onTap: _addPhotos,
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            color: AppTheme.primary.withValues(alpha: 0.06),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_photo_alternate_outlined, size: 56, color: AppTheme.primary),
                const SizedBox(height: 8),
                Text(
                  l10n.tapToSelectImages,
                  style: theme.textTheme.titleMedium?.copyWith(color: AppTheme.primary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageC,
            itemCount: pics.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => SizedBox.expand(child: _pic(pics[i])),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: GestureDetector(
              onTap: () => _removeAt(_index),
              child: const CircleAvatar(
                radius: 16,
                backgroundColor: Colors.black54,
                child: Icon(Icons.delete_outline_rounded, size: 18, color: Colors.white),
              ),
            ),
          ),
          if (pics.length > 1)
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  '${_index + 1}/${pics.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _strip(List<_Pic> pics) {
    return SizedBox(
      height: 76,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (var i = 0; i < pics.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () {
                  setState(() => _index = i);
                  if (_pageC.hasClients) {
                    _pageC.animateToPage(
                      i,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    );
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: i == _index ? AppTheme.primary : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: _pic(pics[i]),
                  ),
                ),
              ),
            ),
          if (_total < _maxImages)
            InkWell(
              onTap: _addPhotos,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.add_photo_alternate_rounded, color: AppTheme.primary),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final pics = _pics;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: l10n.cancel,
          onPressed: _saving ? null : () => Navigator.pop(context),
        ),
        title: Text(
          _isEdit ? l10n.editPost : l10n.newPortfolioPost,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _saving
                ? const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
                : TextButton(
              onPressed: _total == 0 ? null : _save,
              child: Text(
                _isEdit ? l10n.saveChanges : l10n.post,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _preview(theme, pics),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text(
                          l10n.photos,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        Text('($_total/$_maxImages)', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _strip(pics),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}