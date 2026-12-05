import 'package:flutter/material.dart';
import 'package:musly/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:musly/services/tv_detection_service.dart';
import 'package:musly/widgets/common/album_artwork.dart';

class MediaCard extends StatefulWidget {
  final String? coverArt;
  final Widget? artwork;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onPlayPressed;
  final double size;
  final bool isRound;

  /// Fork: borderless "Featured Playlists"-style card (no card background or
  /// inner padding; artwork fills [size] with 10px radius and a soft shadow).
  final bool flat;

  const MediaCard({
    super.key,
    this.coverArt,
    this.artwork,
    required this.title,
    this.subtitle,
    this.onTap,
    this.onPlayPressed,
    this.size = 180,
    this.isRound = false,
    this.flat = false,
  });

  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    bool isTv = false;
    try {
      isTv = Provider.of<TvDetectionService>(context).isTvMode;
    } catch (_) {}

    final flat = widget.flat;
    final radius = widget.isRound ? 999.0 : (flat ? 10.0 : 4.0);
    final artSize = flat ? widget.size : widget.size - 24;
    final active = _isHovered || _isFocused;
    final List<BoxShadow> artShadow = active
        ? [
            BoxShadow(
              color: isTv
                  ? Colors.white.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.3),
              blurRadius: isTv ? 24 : 16,
              offset: Offset(0, isTv ? 0 : 8),
            ),
          ]
        : flat
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ]
            : const [];

    return RepaintBoundary(
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) {
          setState(() => _isFocused = focused);
          if (focused && isTv) {
            Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 300));
          }
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (widget.onTap != null) {
                widget.onTap!();
              } else if (widget.onPlayPressed != null) {
                widget.onPlayPressed!();
              }
              return null;
            },
          ),
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: widget.size,
              padding: flat ? EdgeInsets.zero : const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: flat
                    ? Colors.transparent
                    : (isDark ? AppTheme.darkCard : AppTheme.lightCard),
                borderRadius: BorderRadius.circular(flat ? 10 : 8),
                border: flat
                    ? null
                    : isTv && _isFocused
                        ? Border.all(color: Colors.white, width: 3.0)
                        : Border.all(color: Colors.transparent, width: 3.0),
              ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedScale(
                  scale: (_isHovered || _isFocused) ? 1.04 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      border: flat && isTv && _isFocused
                          ? Border.all(color: Colors.white, width: 3.0)
                          : null,
                      boxShadow: artShadow,
                    ),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: widget.artwork ??
                              AlbumArtwork(
                                coverArt: widget.coverArt,
                                size: artSize,
                                borderRadius: radius,
                              ),
                        ),
                        if (_isHovered && widget.onPlayPressed != null)
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: _PlayButton(
                              onPressed: widget.onPlayPressed!,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: flat ? 8 : 12),
                Text(
                  widget.title,
                  style: flat
                      ? TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black87,
                        )
                      : theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (widget.subtitle != null) ...[
                  if (!flat) const SizedBox(height: 4),
                  Text(
                    widget.subtitle!,
                    style: flat
                        ? TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white54 : Colors.black54,
                          )
                        : theme.textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? AppTheme.darkSecondaryText
                                : AppTheme.lightSecondaryText,
                          ),
                    maxLines: flat ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatefulWidget {
  final VoidCallback onPressed;

  const _PlayButton({required this.onPressed});

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacityAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppTheme.brandGreen,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onPressed,
              customBorder: const CircleBorder(),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
