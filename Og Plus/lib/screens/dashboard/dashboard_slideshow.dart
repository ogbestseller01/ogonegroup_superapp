import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/banner.dart';

class DashboardSlideshow extends StatefulWidget {
  final List<BannerItem> banners;
  final double hPad;
  final bool loading;

  const DashboardSlideshow({
    super.key,
    required this.banners,
    this.hPad = 20,
    this.loading = false,
  });

  @override
  State<DashboardSlideshow> createState() => _DashboardSlideshowState();
}

class _DashboardSlideshowState extends State<DashboardSlideshow>
    with SingleTickerProviderStateMixin {
  static const double _gap = 6;
  static const double _vPad = 8;
  static const double _radius = 18;

  // Banner shape (width / height). The real value is read from the first image.
  static const double _defaultRatio = 2.0;
  static const double _minRatio = 1.6;
  static const double _maxRatio = 3.0;

  // 1.0 = full image. Lower = shorter banner, trims a little top and bottom.
  static const double _heightFactor = 0.86;

  static const Duration _autoPlayEvery = Duration(seconds: 5);
  static const Duration _slideDuration = Duration(milliseconds: 500);
  static const Curve _slideCurve = Curves.easeOutCubic;

  PageController? _ctrl;
  double _fraction = 0;
  int _page = 0;
  bool _holding = false;

  double _ratio = _defaultRatio;
  String? _ratioUrl;
  ImageStream? _ratioStream;
  ImageStreamListener? _ratioListener;

  late final AnimationController _progress;

  bool get _canAutoPlay => widget.banners.length > 1;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(vsync: this, duration: _autoPlayEvery)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _next();
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveRatio();
    _restart();
  }

  @override
  void didUpdateWidget(covariant DashboardSlideshow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_page >= widget.banners.length) {
      _page = widget.banners.isEmpty ? 0 : widget.banners.length - 1;
    }
    _resolveRatio();
    if (oldWidget.banners.length != widget.banners.length) _restart();
  }

  @override
  void dispose() {
    _stopRatioListener();
    _progress.dispose();
    _ctrl?.dispose();
    super.dispose();
  }

  // ── Image shape ──────────────────────────────────────────────

  void _resolveRatio() {
    final url = widget.banners.isEmpty ? null : widget.banners.first.image;
    if (url == _ratioUrl) return;
    _stopRatioListener();
    _ratioUrl = url;
    if (url == null) return;

    final listener = ImageStreamListener(
          (info, sync) {
        final ratio = (info.image.width / info.image.height)
            .clamp(_minRatio, _maxRatio)
            .toDouble();
        info.dispose();
        if (!mounted || ratio == _ratio) return;
        if (sync) {
          _ratio = ratio;
        } else {
          setState(() => _ratio = ratio);
        }
      },
      onError: (_, __) {}, // the card shows the broken-image state
    );
    _ratioListener = listener;
    _ratioStream = NetworkImage(url)
        .resolve(createLocalImageConfiguration(context))
      ..addListener(listener);
  }

  void _stopRatioListener() {
    final listener = _ratioListener;
    if (listener != null) _ratioStream?.removeListener(listener);
    _ratioStream = null;
    _ratioListener = null;
  }

  // ── Auto play ────────────────────────────────────────────────

  void _restart() {
    _progress.stop();
    _progress.value = 0;
    if (!_canAutoPlay || _holding) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _progress.forward();
  }

  void _pause() {
    _holding = true;
    _progress.stop();
  }

  void _resume() {
    _holding = false;
    _restart();
  }

  void _next() {
    if (!mounted) return;
    final c = _ctrl;
    if (c == null || !c.hasClients || widget.banners.isEmpty) return;
    _goTo((_page + 1) % widget.banners.length);
  }

  void _goTo(int index) {
    final c = _ctrl;
    if (c == null || !c.hasClients) return;
    c.animateToPage(index, duration: _slideDuration, curve: _slideCurve);
  }

  // Sized from the space the widget really has, not the whole screen.
  PageController _controllerFor(double width) {
    final fraction = ((width - 2 * widget.hPad + 2 * _gap) / width)
        .clamp(0.6, 1.0)
        .toDouble();

    if (_ctrl == null || fraction != _fraction) {
      final old = _ctrl;
      _fraction = fraction;
      _ctrl = PageController(viewportFraction: fraction, initialPage: _page);
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
    return _ctrl!;
  }

  Future<void> _openLink(String? url) async {
    if (url == null || url.trim().isEmpty) return;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;

    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _showLinkError();
    } catch (_) {
      if (mounted) _showLinkError();
    }
  }

  void _showLinkError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open link')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = (width - 2 * widget.hPad) / _ratio * _heightFactor;

        // Loading skeleton
        if (widget.loading && widget.banners.isEmpty) {
          return _placeholder(height, Colors.grey.shade200);
        }

        // No banners
        if (widget.banners.isEmpty) {
          return _placeholder(
            height,
            Colors.grey.shade100,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.image_not_supported_outlined,
                    color: Colors.grey.shade400, size: 24),
                const SizedBox(width: 8),
                Text(
                  'Banner not found',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          );
        }

        return _slider(_controllerFor(width), height);
      },
    );
  }

  Widget _placeholder(double height, Color color, {Widget? child}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.hPad, vertical: _vPad),
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(_radius),
        ),
        child: child,
      ),
    );
  }

  Widget _slider(PageController ctrl, double height) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          height: height + 2 * _vPad,
          child: Listener(
            onPointerDown: (_) => _pause(),
            onPointerUp: (_) => _resume(),
            onPointerCancel: (_) => _resume(),
            child: PageView.builder(
              controller: ctrl,
              clipBehavior: Clip.none,
              physics: const BouncingScrollPhysics(),
              itemCount: widget.banners.length,
              onPageChanged: (i) {
                setState(() => _page = i);
                if (!_holding) HapticFeedback.selectionClick();
                _restart();
              },
              itemBuilder: (_, i) => AnimatedBuilder(
                animation: ctrl,
                builder: (_, child) {
                  final page = (ctrl.hasClients && ctrl.position.haveDimensions)
                      ? (ctrl.page ?? _page.toDouble())
                      : _page.toDouble();
                  final d = (page - i).abs().clamp(0.0, 1.0);
                  return Opacity(
                    opacity: 1 - (0.35 * d),
                    child: Transform.scale(
                      scale: 1 - (0.05 * d),
                      child: child,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _gap,
                    vertical: _vPad,
                  ),
                  child: _BannerCard(
                    banner: widget.banners[i],
                    radius: _radius,
                    onTap: () => _openLink(widget.banners[i].link),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.banners.length > 1)
          _PageDots(
            count: widget.banners.length,
            current: _page,
            progress: _progress,
            onSelect: _goTo,
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Banner card (image only)
// ─────────────────────────────────────────────────────────────
class _BannerCard extends StatelessWidget {
  final BannerItem banner;
  final double radius;
  final VoidCallback onTap;

  const _BannerCard({
    required this.banner,
    required this.radius,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);

    return Semantics(
      button: banner.hasLink,
      label: banner.hasLink ? 'Open banner link' : 'Banner',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 14,
              spreadRadius: -4,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: corners,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Colors.grey.shade200),
              Image.network(
                banner.image,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.grey.shade300,
                  child: const Icon(Icons.broken_image_outlined, size: 40),
                ),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
              ),
              // Tap ripple drawn above the image so it can be seen.
              if (banner.hasLink)
                Material(
                  color: Colors.transparent,
                  child: InkWell(onTap: onTap),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Dots
// ─────────────────────────────────────────────────────────────
class _PageDots extends StatelessWidget {
  final int count;
  final int current;
  final Animation<double> progress;
  final ValueChanged<int> onSelect;

  const _PageDots({
    required this.count,
    required this.current,
    required this.progress,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final idle = isDark ? Colors.white24 : Colors.black12;
    final track =
    isDark ? Colors.white30 : Colors.black.withValues(alpha: 0.14);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final on = i == current;
        return Semantics(
          button: true,
          selected: on,
          label: '${i + 1} / $count',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(i);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                width: on ? 22 : 6,
                height: 6,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: on ? track : idle,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: on
                    ? AnimatedBuilder(
                  animation: progress,
                  builder: (_, __) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress.value.clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFFFFC61F),
                              Color(0xFFF5A90E),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
                    : null,
              ),
            ),
          ),
        );
      }),
    );
  }
}