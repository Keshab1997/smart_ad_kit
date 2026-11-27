import 'package:flutter/material.dart';

import '../backend/ad_backend.dart';
import '../smart_ad_controller.dart';

/// Drop-in adaptive AdMob banner widget that:
/// - automatically collapses when `adsEnabled == false`, `adFree == true`,
///   on unsupported platforms, or if the banner fails to load;
/// - animates in smoothly without jank;
/// - disposes its underlying native banner cleanly on unmount.
class SmartBannerAd extends StatefulWidget {
  const SmartBannerAd({
    super.key,
    required this.controller,
    this.safeAreaBottom = true,
    this.padding = EdgeInsets.zero,
    this.backgroundColor,
    this.collapseAnimationDuration = const Duration(milliseconds: 220),
  });

  final SmartAdController controller;
  final bool safeAreaBottom;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Duration collapseAnimationDuration;

  @override
  State<SmartBannerAd> createState() => _SmartBannerAdState();
}

class _SmartBannerAdState extends State<SmartBannerAd> {
  BannerAdHandle? _handle;
  bool _loading = false;
  int? _loadedWidthDp;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant SmartBannerAd oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _disposeHandle();
      _loadedWidthDp = null;
    }
  }

  void _onControllerChanged() {
    if (!widget.controller.canServeAds) {
      if (_handle != null || _loadedWidthDp != null) {
        _disposeHandle();
        _loadedWidthDp = null;
        if (mounted) setState(() {});
      }
      return;
    }
    if (mounted) setState(() {});
  }

  Future<void> _ensureLoaded(int widthDp) async {
    if (!widget.controller.canServeAds || _loading) return;
    if (_handle != null && _loadedWidthDp == widthDp) return;

    _loading = true;
    _loadedWidthDp = widthDp;
    final previous = _handle;

    final loaded = await widget.controller.loadBanner(widthDp: widthDp);
    _loading = false;

    if (!mounted || !widget.controller.canServeAds) {
      loaded?.dispose();
      previous?.dispose();
      if (_handle == previous) _handle = null;
      return;
    }

    if (loaded != null) {
      previous?.dispose();
      setState(() {
        _handle = loaded;
      });
    }
  }

  void _disposeHandle() {
    _handle?.dispose();
    _handle = null;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _disposeHandle();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.controller.canServeAds) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final rawWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final widthDp = rawWidth.truncate().clamp(320, 1200);

        if (_handle == null && !_loading && _loadedWidthDp != widthDp) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _ensureLoaded(widthDp);
          });
        }

        final handle = _handle;
        Widget child;
        if (handle == null) {
          child = const SizedBox.shrink();
        } else {
          child = Container(
            width: double.infinity,
            color: widget.backgroundColor,
            padding: widget.padding,
            alignment: Alignment.center,
            child: handle.buildWidget(context),
          );
          if (widget.safeAreaBottom) {
            child = SafeArea(top: false, child: child);
          }
        }

        return AnimatedSize(
          duration: widget.collapseAnimationDuration,
          curve: Curves.easeOutCubic,
          child: child,
        );
      },
    );
  }
}
