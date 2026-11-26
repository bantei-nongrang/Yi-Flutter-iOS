import 'package:material_ui/material_ui.dart';

/// A lightweight overlay for a screen's primary vertical scroll controller.
///
/// Place it as a child of the same [Stack] that contains the scrollable. The
/// widget only rebuilds when the visibility threshold is crossed.
class ScrollToTopButton extends StatefulWidget {
  const ScrollToTopButton({
    super.key,
    required this.controller,
    this.threshold = 500,
    this.bottomOffset = 16,
  });

  final ScrollController controller;
  final double threshold;
  final double bottomOffset;

  @override
  State<ScrollToTopButton> createState() => _ScrollToTopButtonState();
}

class _ScrollToTopButtonState extends State<ScrollToTopButton> {
  bool _isVisible = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
  }

  @override
  void didUpdateWidget(covariant ScrollToTopButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;

    oldWidget.controller.removeListener(_onScroll);
    widget.controller.addListener(_onScroll);
    _onScroll();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!widget.controller.hasClients) return;

    final shouldShow = widget.controller.offset >= widget.threshold;
    if (shouldShow == _isVisible || !mounted) return;
    setState(() => _isVisible = shouldShow);
  }

  Future<void> _scrollToTop() async {
    if (!widget.controller.hasClients) return;
    await widget.controller.animateTo(
      0,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomRight,
      child: SafeArea(
        minimum: EdgeInsets.only(right: 16, bottom: widget.bottomOffset),
        child: IgnorePointer(
          ignoring: !_isVisible,
          child: AnimatedOpacity(
            opacity: _isVisible ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: Material(
              color: Colors.white,
              elevation: 5,
              shadowColor: Colors.black26,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: _scrollToTop,
                customBorder: const CircleBorder(),
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(Icons.keyboard_arrow_up_rounded, size: 25),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
