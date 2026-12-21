import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/config/app_config.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/media_stage.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

/// The same swipe-only media surface is used by every PostCard.
class PostMediaCarousel extends StatefulWidget {
  final int postId;
  final List<String> imageUrls;
  final String? locationName;
  final AuthController? authController;
  const PostMediaCarousel(
      {super.key,
      required this.postId,
      required this.imageUrls,
      this.locationName,
      this.authController});
  @override
  State<PostMediaCarousel> createState() => _PostMediaCarouselState();
}

class _PostMediaCarouselState extends State<PostMediaCarousel> {
  late PageController _pages;
  int _index = 0;
  int? _viewer;
  bool get _safe =>
      widget.authController == null ||
      (widget.authController!.isAuthenticated &&
          widget.authController!.currentUser?.id == _viewer);
  @override
  void initState() {
    super.initState();
    _pages = PageController(keepPage: false);
    _viewer = widget.authController?.currentUser?.id;
    widget.authController?.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(PostMediaCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authController != widget.authController) {
      oldWidget.authController?.removeListener(_sessionChanged);
      widget.authController?.addListener(_sessionChanged);
    }
    if (oldWidget.postId != widget.postId ||
        oldWidget.authController != widget.authController) {
      _viewer = widget.authController?.currentUser?.id;
      _index = 0;
      _pages.dispose();
      _pages = PageController(keepPage: false);
    } else if (!listEquals(oldWidget.imageUrls, widget.imageUrls)) {
      final previous = _index < oldWidget.imageUrls.length
          ? oldWidget.imageUrls[_index]
          : null;
      final retained =
          previous == null ? -1 : widget.imageUrls.indexOf(previous);
      _index = retained >= 0 ? retained : 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients && widget.imageUrls.isNotEmpty) {
          _pages.jumpToPage(_index);
        }
      });
    }
  }

  @override
  void dispose() {
    widget.authController?.removeListener(_sessionChanged);
    _pages.dispose();
    super.dispose();
  }

  void _view() {
    if (!_safe || widget.imageUrls.isEmpty) return;
    final images = List<String>.of(widget.imageUrls);
    Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => _PostImageViewer(
            imageUrls: images,
            initialIndex: _index,
            authController: widget.authController,
            onPageChanged: (index) {
              if (!mounted || !_safe || !listEquals(images, widget.imageUrls)) {
                return;
              }
              setState(() => _index = index);
              if (_pages.hasClients) _pages.jumpToPage(index);
            })));
  }

  @override
  Widget build(BuildContext context) {
    if (!_safe || widget.imageUrls.isEmpty) return const SizedBox.shrink();
    final count = widget.imageUrls.length;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
              key: ValueKey('media-frame-${widget.postId}'),
              height: 220,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                PageView.builder(
                    key: ValueKey('media-pages-${widget.postId}'),
                    controller: _pages,
                    itemCount: count,
                    onPageChanged: (index) => setState(() => _index = index),
                    itemBuilder: (context, index) => Semantics(
                        button: true,
                        label: 'Mở ảnh ${index + 1} trong $count ảnh',
                        child: GestureDetector(
                            onTap: _view,
                            child: _NetworkPhoto(
                                url: widget.imageUrls[index],
                                fit: BoxFit.cover)))),
                if (count > 1)
                  Positioned(
                      top: 10,
                      right: 10,
                      child: IgnorePointer(
                          child: _ImageCounter(
                              label: '${_index + 1}/$count',
                              counterKey:
                                  ValueKey('media-counter-${widget.postId}')))),
                if (widget.locationName?.isNotEmpty == true)
                  Positioned(
                      bottom: 12,
                      right: 12,
                      left: 12,
                      child: IgnorePointer(
                          child: Align(
                              alignment: Alignment.centerRight,
                              child:
                                  _MediaLocation(name: widget.locationName!)))),
              ]))),
      if (count > 1)
        Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Row(
                key: ValueKey('media-dots-${widget.postId}'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                    count,
                    (index) => Semantics(
                        label: 'Ảnh ${index + 1}',
                        selected: index == _index,
                        child: Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: index == _index
                                    ? CommunityTheme.brandBlue
                                    : CommunityTheme.of(context)
                                        .borderColor)))))),
    ]);
  }
}

class _NetworkPhoto extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final bool fullscreen;
  const _NetworkPhoto(
      {required this.url, required this.fit, this.fullscreen = false});
  @override
  Widget build(BuildContext context) {
    final resolved = Uri.parse(url).hasScheme
        ? url
        : '${AppConfig.apiBaseUrl.replaceAll('/api/v1', '')}$url';
    final edge = fullscreen
        ? 2400
        : (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(320, 1600);
    return Image(
        image: ResizeImage(NetworkImage(resolved),
            width: edge, height: edge, policy: ResizeImagePolicy.fit),
        fit: fit,
        gaplessPlayback: false,
        frameBuilder: (context, image, frame, synchronous) => frame != null ||
                synchronous
            ? image
            : ColoredBox(
                color: fullscreen
                    ? Colors.black
                    : CommunityTheme.of(context).borderSoftColor,
                child: Center(
                    child: Icon(Icons.image_outlined,
                        semanticLabel: 'Đang tải ảnh',
                        color: CommunityTheme.of(context).textSecondaryColor))),
        errorBuilder: (_, __, ___) => ColoredBox(
            color: fullscreen
                ? Colors.black
                : CommunityTheme.of(context).borderSoftColor,
            child: Center(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.broken_image_outlined,
                          color: fullscreen
                              ? Colors.white70
                              : CommunityTheme.of(context).textSecondaryColor),
                      const SizedBox(height: 8),
                      Text('Không thể tải ảnh',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: fullscreen
                                  ? Colors.white70
                                  : CommunityTheme.of(context)
                                      .textSecondaryColor)),
                    ])))));
  }
}

class _ImageCounter extends StatelessWidget {
  final String label;
  final Key counterKey;
  const _ImageCounter({required this.label, required this.counterKey});
  @override
  Widget build(BuildContext context) => Container(
      key: counterKey,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .65),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: const TextStyle(
              color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)));
}

class _MediaLocation extends StatelessWidget {
  final String name;
  const _MediaLocation({required this.name});
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .65),
          borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.location_on, size: 13, color: Colors.white),
        const SizedBox(width: 4),
        Flexible(
            child: Text(name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w500))),
      ]));
}

class _PostImageViewer extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final ValueChanged<int> onPageChanged;
  final AuthController? authController;
  const _PostImageViewer(
      {required this.imageUrls,
      required this.initialIndex,
      required this.onPageChanged,
      this.authController});
  @override
  State<_PostImageViewer> createState() => _PostImageViewerState();
}

class _PostImageViewerState extends State<_PostImageViewer> {
  late final PageController _pages;
  late int _index;
  int? _viewer;
  bool _zoomed = false;
  bool get _safe =>
      widget.authController == null ||
      (widget.authController!.isAuthenticated &&
          widget.authController!.currentUser?.id == _viewer);
  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pages = PageController(initialPage: _index, keepPage: false);
    _viewer = widget.authController?.currentUser?.id;
    widget.authController?.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    if (!mounted) return;
    setState(() {});
    if (!_safe) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop();
        }
      });
    }
  }

  @override
  void dispose() {
    widget.authController?.removeListener(_sessionChanged);
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaStage(
      child: Scaffold(
          key: const ValueKey('post-image-viewer'),
          backgroundColor: Colors.black,
          appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              centerTitle: true,
              leading: IconButton(
                  tooltip: 'Đóng ảnh',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop()),
              actions: const [SizedBox(width: 56)],
              title: const Text('Ảnh',
                  style: TextStyle(color: Colors.white, fontSize: 16))),
          body: !_safe
              ? const SizedBox.shrink()
              : SafeArea(
                  child: Stack(fit: StackFit.expand, children: [
                  PageView.builder(
                      key: const ValueKey('viewer-pages'),
                      controller: _pages,
                      physics: _zoomed
                          ? const NeverScrollableScrollPhysics()
                          : const PageScrollPhysics(),
                      itemCount: widget.imageUrls.length,
                      onPageChanged: (index) {
                        setState(() {
                          _index = index;
                          _zoomed = false;
                        });
                        widget.onPageChanged(index);
                      },
                      itemBuilder: (context, index) => _ZoomPhoto(
                          key: ValueKey('$index-${_index == index}'),
                          url: widget.imageUrls[index],
                          onZoom: (zoomed) {
                            if (index == _index && mounted) {
                              setState(() => _zoomed = zoomed);
                            }
                          })),
                  if (widget.imageUrls.length > 1) ...[
                    Positioned(
                        top: 12,
                        right: 16,
                        child: IgnorePointer(
                            child: _ImageCounter(
                                label:
                                    '${_index + 1}/${widget.imageUrls.length}',
                                counterKey: const ValueKey('viewer-counter')))),
                    Positioned(
                        bottom: 16,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                            child: Row(
                                key: const ValueKey('viewer-dots'),
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(
                                    widget.imageUrls.length,
                                    (index) => Semantics(
                                        label: 'Ảnh ${index + 1}',
                                        selected: index == _index,
                                        child: Container(
                                            width: 6,
                                            height: 6,
                                            margin: const EdgeInsets.symmetric(
                                                horizontal: 3),
                                            decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: index == _index
                                                    ? CommunityTheme.brandBlue
                                                    : Colors.white38))))))),
                  ],
                ]))));
}

class _ZoomPhoto extends StatefulWidget {
  final String url;
  final ValueChanged<bool> onZoom;
  const _ZoomPhoto({super.key, required this.url, required this.onZoom});
  @override
  State<_ZoomPhoto> createState() => _ZoomPhotoState();
}

class _ZoomPhotoState extends State<_ZoomPhoto> {
  final _transform = TransformationController();
  bool _zoomed = false;
  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
      transformationController: _transform,
      minScale: 1,
      maxScale: 4,
      panEnabled: _zoomed,
      onInteractionUpdate: (_) {
        final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
        if (zoomed != _zoomed) {
          setState(() => _zoomed = zoomed);
          widget.onZoom(zoomed);
        }
      },
      child: SizedBox.expand(
          child: _NetworkPhoto(
              url: widget.url, fit: BoxFit.contain, fullscreen: true)));
}
