import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Widget lật trang sách **cuộn giấy thật (Page Curl)** lấy cảm hứng từ **Apple Books**:
/// - Trang giấy uốn theo đường gấp hình trụ đi sát theo ngón tay khi kéo (`drag`).
/// - Hiển thị mặt sau của chính tờ giấy đang lật (chữ soi gương mờ xuyên giấy,
///   sắc giấy dịu theo chế độ Sáng / Sepia / Tối, viền sáng mép giấy).
/// - Bóng đổ động chạy dọc hai bên nếp gấp (lên trang dưới và trang hiện tại).
/// - Thả tay quá ngưỡng hoặc vuốt nhanh sẽ cuộn tiếp; kéo ngược lại sẽ trải phẳng về trang cũ.
/// - Đồng bộ hai chiều với `PageController` để giữ tương thích mục lục, thanh tiến độ và kiểm thử.
class BookPageTurnView extends StatefulWidget {
  const BookPageTurnView({
    super.key,
    required this.controller,
    required this.itemCount,
    required this.itemBuilder,
    required this.onPageChanged,
    this.onTapCenter,
    this.contentSignature,
  });

  final PageController controller;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int> onPageChanged;
  final VoidCallback? onTapCenter;

  /// Chữ ký trạng thái nội dung (cỡ chữ, màu nền, highlight, từ karaoke đang đọc)
  /// để chỉ dựng lại trang khi thực sự có thay đổi hiển thị.
  final Object? contentSignature;

  @override
  State<BookPageTurnView> createState() => _BookPageTurnViewState();
}

class _BookPageTurnViewState extends State<BookPageTurnView>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  late final AnimationController _animController;

  // Trạng thái cuộn trang:
  // _progress: 0.0 (phẳng hoàn toàn tại _baseIndex) -> 1.0 (cuộn xong sang _targetIndex)
  int? _baseIndex;
  int? _targetIndex;
  bool _isForward = true;
  bool _isDragging = false;
  double _progress = 0.0;
  double _animFrom = 0.0;
  double _animTo = 0.0;
  bool _completeOnEnd = false;
  double _viewportWidth = 390.0;
  bool _pendingCacheClear = false;

  // Cache widget trang để không build lại liên tục trong mỗi khung hình 60/120fps.
  final Map<int, Widget> _pageCache = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.controller.initialPage.clamp(
      0,
      math.max(0, widget.itemCount - 1),
    );
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    )
      ..addListener(_onAnimTick)
      ..addStatusListener(_onAnimStatus);
    widget.controller.addListener(_syncFromExternalController);
  }

  @override
  void didUpdateWidget(covariant BookPageTurnView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromExternalController);
      widget.controller.addListener(_syncFromExternalController);
    }
    if (oldWidget.itemCount != widget.itemCount) {
      _pageCache.clear();
      _pendingCacheClear = false;
      if (_currentIndex >= widget.itemCount && widget.itemCount > 0) {
        _currentIndex = widget.itemCount - 1;
      }
    } else if (widget.contentSignature == null ||
        oldWidget.contentSignature != widget.contentSignature) {
      if (_isDragging || _animController.isAnimating) {
        _pendingCacheClear = true;
      } else {
        _pageCache.clear();
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromExternalController);
    _animController.dispose();
    super.dispose();
  }

  void _syncFromExternalController() {
    if (_isDragging || _animController.isAnimating || _baseIndex != null) {
      return;
    }
    if (!widget.controller.hasClients ||
        !widget.controller.position.hasContentDimensions) {
      return;
    }
    final page = widget.controller.page?.round();
    if (page != null && page != _currentIndex && page >= 0 && page < widget.itemCount) {
      setState(() => _currentIndex = page);
    }
  }

  void _onAnimTick() {
    final curved = Curves.easeInOutCubic.transform(_animController.value);
    setState(() {
      _progress = _animFrom + (_animTo - _animFrom) * curved;
    });
  }

  void _onAnimStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final target = _targetIndex;
    final commit = _completeOnEnd && target != null;
    if (_pendingCacheClear) {
      _pageCache.clear();
      _pendingCacheClear = false;
    }
    setState(() {
      if (commit) {
        _currentIndex = target;
      }
      _baseIndex = null;
      _targetIndex = null;
      _progress = 0.0;
      _isDragging = false;
    });
    if (commit) {
      if (widget.controller.hasClients &&
          widget.controller.position.hasContentDimensions) {
        widget.controller.jumpToPage(target);
      }
      widget.onPageChanged(target);
    }
  }

  void _animateCurl({required int toIndex}) {
    if (widget.itemCount <= 1 ||
        toIndex < 0 ||
        toIndex >= widget.itemCount ||
        toIndex == _currentIndex) {
      return;
    }
    _animController.stop();
    _pageCache.clear();
    setState(() {
      _isForward = toIndex > _currentIndex;
      _baseIndex = _currentIndex;
      _targetIndex = toIndex;
      _progress = 0.0;
      _isDragging = false;
    });
    _animFrom = 0.0;
    _animTo = 1.0;
    _completeOnEnd = true;
    _animController
      ..duration = const Duration(milliseconds: 580)
      ..forward(from: 0.0);
  }

  void _handleDragStart(DragStartDetails details) {
    if (_animController.isAnimating) {
      _animController.stop();
    }
    _pageCache.clear();
    _isDragging = true;
    _baseIndex = _currentIndex;
    _targetIndex = null;
    _progress = 0.0;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_isDragging || _baseIndex == null) return;
    final dx = details.primaryDelta ?? 0.0;
    if (dx == 0) return;

    // Xác định hướng kéo khi bắt đầu nhích ngón tay.
    if (_targetIndex == null) {
      if (dx < 0 && _baseIndex! + 1 < widget.itemCount) {
        _isForward = true;
        _targetIndex = _baseIndex! + 1;
      } else if (dx > 0 && _baseIndex! - 1 >= 0) {
        _isForward = false;
        _targetIndex = _baseIndex! - 1;
      } else {
        return;
      }
    }

    final deltaProgress = (_isForward ? -dx : dx) / _viewportWidth;
    setState(() {
      _progress = (_progress + deltaProgress).clamp(0.0, 1.0);
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging || _targetIndex == null) {
      setState(() {
        _isDragging = false;
        _baseIndex = null;
        _targetIndex = null;
        _progress = 0.0;
      });
      return;
    }

    final vx = details.primaryVelocity ?? 0.0;
    final shouldFlipForward = _isForward && (vx < -280 || _progress > 0.28);
    final shouldFlipBackward = !_isForward && (vx > 280 || _progress > 0.28);
    final commit = shouldFlipForward || shouldFlipBackward;

    _isDragging = false;
    _animFrom = _progress;
    _animTo = commit ? 1.0 : 0.0;
    _completeOnEnd = commit;
    final remaining = (_animTo - _animFrom).abs();
    final ms = (remaining * 420).round().clamp(160, 420);
    _animController
      ..duration = Duration(milliseconds: ms)
      ..forward(from: 0.0);
  }

  Widget _buildCachedPage(BuildContext context, int index) {
    return _pageCache.putIfAbsent(
      index,
      () => RepaintBoundary(
        child: ColoredBox(
          color: context.palette.background,
          child: widget.itemBuilder(context, index),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) {
      return const SizedBox.shrink();
    }
    final palette = context.palette;

    // Giữ PageView ẩn kích thước đồng bộ với widget.controller cho các API bên ngoài.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth <= 0 ? 390.0 : constraints.maxWidth;
        final height = constraints.maxHeight <= 0 ? 700.0 : constraints.maxHeight;
        _viewportWidth = width;

        final isCurling = _baseIndex != null && _targetIndex != null;
        final activeFrontIndex = isCurling
            ? (_isForward ? _baseIndex! : _targetIndex!)
            : _currentIndex;
        final activeUnderIndex = isCurling
            ? (_isForward ? _targetIndex! : _baseIndex!)
            : null;
        // t = 0: trang trên phẳng hoàn toàn ở bên phải; t = 1: trang trên cuộn hết sang trái.
        final t = isCurling ? (_isForward ? _progress : 1.0 - _progress) : 0.0;

        // Vật lý gấp giấy thực tế: kéo mép phải tờ giấy rộng W tới vị trí f ->
        // nếp gấp nằm chính giữa c = (W + f) / 2, mặt sau tờ giấy nằm trong [f, c].
        final fingerX = width * (1.0 - t * 1.15);
        final foldX = ((width + fingerX) * 0.5).clamp(0.0, width);
        final flapWidth = (foldX - fingerX).clamp(0.0, width);
        final curveIntensity = math.sin(t.clamp(0.0, 1.0) * math.pi);

        final paperBackTint = Color.lerp(
          palette.background,
          palette.surfaceElevated,
          0.62,
        )!;

        return Stack(
          fit: StackFit.expand,
          children: [
            // Neo PageController ẩn (zero-cost) để giữ tương thích hoàn toàn.
            IgnorePointer(
              child: Offstage(
                offstage: true,
                child: PageView.builder(
                  controller: widget.controller,
                  itemCount: widget.itemCount,
                  itemBuilder: (_, _) => const SizedBox.shrink(),
                ),
              ),
            ),

            // Khung tương tác chính với hiệu ứng Apple Books Page Curl
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _handleDragStart,
              onHorizontalDragUpdate: _handleDragUpdate,
              onHorizontalDragEnd: _handleDragEnd,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Trang bên dưới (đứng phẳng đón ánh sáng & bóng đổ)
                  if (activeUnderIndex != null) ...[
                    _buildCachedPage(context, activeUnderIndex),
                    IgnorePointer(
                      child: CustomPaint(
                        painter: _UnderPageShadowPainter(
                          foldX: foldX,
                          strength: (curveIntensity * 0.42).clamp(0.0, 0.42),
                        ),
                      ),
                    ),
                  ],

                  // 2. Trang phía trên, cắt theo đúng nếp gấp hình trụ [0, foldX]
                  if (!isCurling)
                    _buildCachedPage(context, activeFrontIndex)
                  else ...[
                    ClipRect(
                      clipper: _LeftOfFoldClipper(foldX: foldX),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildCachedPage(context, activeFrontIndex),
                          // Bóng nhẹ rơi xuống chính trang đang đọc phía trước mặt sau tờ giấy
                          IgnorePointer(
                            child: CustomPaint(
                              painter: _FrontCreaseShadowPainter(
                                foldX: foldX,
                                flapLeft: fingerX,
                                strength: (curveIntensity * 0.24).clamp(
                                  0.0,
                                  0.24,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 3. Mặt sau tờ giấy đang cuộn (soi gương mờ xuyên thấu như giấy thật Apple Books!)
                    if (flapWidth > 0.5 && foldX > 0.5)
                      Positioned(
                        left: fingerX.clamp(-width, width),
                        top: 0,
                        width: flapWidth,
                        height: height,
                        child: IgnorePointer(
                          child: ClipRect(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                // Nền giấy mặt sau
                                ColoredBox(color: paperBackTint),
                                // Chữ mặt trước soi gương mờ xuyên qua thớ giấy
                                Opacity(
                                  opacity: 0.16,
                                  child: OverflowBox(
                                    alignment: Alignment.topLeft,
                                    minWidth: width,
                                    maxWidth: width,
                                    minHeight: height,
                                    maxHeight: height,
                                    child: Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.diagonal3Values(
                                        -1.0,
                                        1.0,
                                        1.0,
                                      ),
                                      child: _buildCachedPage(
                                        context,
                                        activeFrontIndex,
                                      ),
                                    ),
                                  ),
                                ),
                                // Ánh sáng cuộn hình trụ + viền sáng mép giấy thật
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                      colors: [
                                        Colors.black.withValues(
                                          alpha: 0.16 * curveIntensity,
                                        ),
                                        Colors.white.withValues(
                                          alpha: 0.34 * curveIntensity,
                                        ),
                                        Colors.black.withValues(
                                          alpha: 0.08 * curveIntensity,
                                        ),
                                        Colors.black.withValues(
                                          alpha: 0.22 * curveIntensity,
                                        ),
                                      ],
                                      stops: const [0.0, 0.22, 0.72, 1.0],
                                    ),
                                    border: Border(
                                      left: BorderSide(
                                        color: palette.border.withValues(
                                          alpha: 0.65,
                                        ),
                                        width: 1.0,
                                      ),
                                      right: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.55 * curveIntensity,
                                        ),
                                        width: 1.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),

            // Vùng chạm mép trái / phải lật nhanh như Apple Books
            Positioned(
              left: 0,
              top: 70,
              bottom: 110,
              width: math.max(36.0, width * 0.14),
              child: GestureDetector(
                key: const ValueKey('page_turn_prev_zone'),
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (_currentIndex > 0) {
                    _animateCurl(toIndex: _currentIndex - 1);
                  } else {
                    widget.onTapCenter?.call();
                  }
                },
              ),
            ),
            Positioned(
              right: 0,
              top: 70,
              bottom: 110,
              width: math.max(36.0, width * 0.14),
              child: GestureDetector(
                key: const ValueKey('page_turn_next_zone'),
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (_currentIndex + 1 < widget.itemCount) {
                    _animateCurl(toIndex: _currentIndex + 1);
                  } else {
                    widget.onTapCenter?.call();
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LeftOfFoldClipper extends CustomClipper<Rect> {
  const _LeftOfFoldClipper({required this.foldX});

  final double foldX;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, foldX.clamp(0.0, size.width), size.height);

  @override
  bool shouldReclip(covariant _LeftOfFoldClipper oldClipper) =>
      oldClipper.foldX != foldX;
}

class _UnderPageShadowPainter extends CustomPainter {
  const _UnderPageShadowPainter({required this.foldX, required this.strength});

  final double foldX;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0.005) return;
    final shadowWidth = math.max(28.0, size.width * 0.24);
    final rect = Rect.fromLTWH(foldX, 0, shadowWidth, size.height);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.black.withValues(alpha: strength),
          Colors.black.withValues(alpha: strength * 0.35),
          Colors.transparent,
        ],
        stops: const [0.0, 0.32, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _UnderPageShadowPainter oldDelegate) =>
      oldDelegate.foldX != foldX || oldDelegate.strength != strength;
}

class _FrontCreaseShadowPainter extends CustomPainter {
  const _FrontCreaseShadowPainter({
    required this.foldX,
    required this.flapLeft,
    required this.strength,
  });

  final double foldX;
  final double flapLeft;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0.005) return;
    final start = math.max(0.0, flapLeft - 28.0);
    final rect = Rect.fromLTWH(start, 0, math.max(1.0, foldX - start), size.height);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: strength * 0.55),
          Colors.black.withValues(alpha: strength),
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _FrontCreaseShadowPainter oldDelegate) =>
      oldDelegate.foldX != foldX ||
      oldDelegate.flapLeft != flapLeft ||
      oldDelegate.strength != strength;
}
