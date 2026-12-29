import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Reusable Smart Photo & Video layer for Home Screen Promo Banners.
/// Supports:
/// - Auto smart-fit (`smart_cover`, `contain_blur` blurred backdrop for mismatched aspect ratios, `fill`)
/// - 6 cinematic animations (`none`, `ken_burns`, `pan_lr`, `float_pulse`, `parallax_zoom`, `shimmer_glow`)
/// - Looping muted inline video playback
/// - Adjustable blend opacity + readability scrim
class KaraBannerMediaLayer extends StatefulWidget {
  final String url;
  final String mediaType; // 'image' | 'video'
  final String fitMode; // 'smart_cover' | 'contain_blur' | 'fill'
  final String animMode; // 'none' | 'ken_burns' | 'pan_lr' | 'float_pulse' | 'parallax_zoom' | 'shimmer_glow'
  final double opacity;
  final double progress; // 0..1 repeating animation tick from parent banner

  const KaraBannerMediaLayer({
    super.key,
    required this.url,
    required this.mediaType,
    this.fitMode = 'contain_blur',
    this.animMode = 'ken_burns',
    this.opacity = 0.78,
    this.progress = 0.0,
  });

  @override
  State<KaraBannerMediaLayer> createState() => _KaraBannerMediaLayerState();
}

class _KaraBannerMediaLayerState extends State<KaraBannerMediaLayer> {
  VideoPlayerController? _vc;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    if (widget.mediaType == 'video' && widget.url.isNotEmpty) {
      _initVideo();
    }
  }

  @override
  void didUpdateWidget(covariant KaraBannerMediaLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.mediaType != widget.mediaType) {
      _disposeVideo();
      if (widget.mediaType == 'video' && widget.url.isNotEmpty) {
        _initVideo();
      }
    }
  }

  Future<void> _initVideo() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null) return;
    try {
      final ctrl = VideoPlayerController.networkUrl(uri);
      _vc = ctrl;
      await ctrl.initialize();
      await ctrl.setVolume(0);
      await ctrl.setLooping(true);
      await ctrl.play();
      if (mounted && _vc == ctrl) {
        setState(() => _ready = true);
      }
    } catch (_) {
      if (mounted) setState(() => _ready = false);
    }
  }

  void _disposeVideo() {
    _vc?.dispose();
    _vc = null;
    _ready = false;
  }

  @override
  void dispose() {
    _disposeVideo();
    super.dispose();
  }

  Widget _mediaCore({required BoxFit fit}) {
    // Never distort or stretch aspect ratio: always map fill -> cover.
    final safeFit = fit == BoxFit.fill ? BoxFit.cover : fit;
    if (widget.mediaType == 'video') {
      final vc = _vc;
      if (!_ready || vc == null) return const SizedBox.shrink();
      final ar = vc.value.aspectRatio > 0 ? vc.value.aspectRatio : 16 / 9;
      return SizedBox.expand(
        child: ClipRect(
          child: FittedBox(
            fit: safeFit,
            alignment: Alignment.center,
            child: SizedBox(
              width: ar * 200,
              height: 200,
              child: VideoPlayer(vc),
            ),
          ),
        ),
      );
    }
    return SizedBox.expand(
      child: ClipRect(
        child: Image.network(
          widget.url,
          fit: safeFit,
          alignment: Alignment.center,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.url.trim().isEmpty || widget.mediaType == 'none') {
      return const SizedBox.shrink();
    }
    final t = Curves.easeInOutSine.transform(widget.progress.clamp(0.0, 1.0));
    double scale = 1.0;
    double dx = 0.0;
    double dy = 0.0;

    // Gentle, safe cinematic motion that never slices off text or subjects.
    switch (widget.animMode) {
      case 'ken_burns':
        scale = 1.00 + t * 0.04;
        dx = -2.0 + t * 4.0;
        dy = -1.0 + t * 2.0;
        break;
      case 'pan_lr':
        scale = 1.04;
        dx = -5.0 + t * 10.0;
        break;
      case 'float_pulse':
        scale = 1.0 + math.sin(t * math.pi) * 0.025;
        dy = math.sin(t * math.pi * 2) * 2.0;
        break;
      case 'parallax_zoom':
        scale = 1.01 + t * 0.03;
        dx = 3.0 - t * 6.0;
        dy = -1.5 + t * 3.0;
        break;
      default:
        scale = 1.0;
    }

    final isContainBlur = widget.fitMode == 'contain_blur' || widget.fitMode == 'fill';
    final Widget content = isContainBlur
        ? Stack(
            fit: StackFit.expand,
            children: [
              // Animated blurred ambient backdrop fills the full banner edge-to-edge
              ClipRect(
                child: Transform.translate(
                  offset: Offset(dx * 2.0, dy * 1.5),
                  child: Transform.scale(
                    scale: 1.18 + (scale - 1.0),
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: _mediaCore(fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
              Container(color: Colors.black.withValues(alpha: 0.16)),
              // Crisp full-frame foreground: 100% of image visible, ZERO cropping, ZERO clipping!
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                child: Center(
                  child: _mediaCore(fit: BoxFit.contain),
                ),
              ),
            ],
          )
        : ClipRect(
            child: Transform.translate(
              offset: Offset(dx * 0.25, dy * 0.25),
              child: Transform.scale(
                scale: 1.0 + (scale - 1.0) * 0.3,
                child: _mediaCore(fit: BoxFit.cover),
              ),
            ),
          );

    return Positioned.fill(
      child: RepaintBoundary(
        child: Opacity(
          opacity: widget.opacity.clamp(0.15, 1.0),
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              // Subtle shimmer light sweep when shimmer_glow is selected
              if (widget.animMode == 'shimmer_glow')
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-1.6 + t * 3.2, -0.6),
                        end: Alignment(-0.8 + t * 3.2, 0.6),
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.22),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              // Readability scrim so banner title/CTA stay razor-sharp
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [
                      Colors.black.withValues(alpha: 0.56),
                      Colors.black.withValues(alpha: 0.22),
                      Colors.black.withValues(alpha: 0.08),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
