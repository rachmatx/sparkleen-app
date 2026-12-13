import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Diminta oleh tampilan di dalam tab (mis. segmen Pesanan) saat pengguna
/// terus menggeser melewati ujung kontennya sendiri, agar shell pindah ke tab
/// di sebelahnya. [step] bernilai -1 (tab kiri) atau 1 (tab kanan).
class SwipeTabRequest extends Notification {
  const SwipeTabRequest(this.step);
  final int step;
}

/// Kontainer cabang [StatefulShellRoute] yang bisa digeser ke kiri/kanan.
///
/// Setiap cabang tetap hidup (state, posisi gulir, dan data tidak hilang)
/// seperti `IndexedStack` bawaan go_router, tetapi halaman ikut jari saat
/// digeser dan bergeser halus saat tab di navbar ditekan.
class SwipeBranchContainer extends StatefulWidget {
  const SwipeBranchContainer({
    super.key,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.children,
  });

  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final List<Widget> children;

  @override
  State<SwipeBranchContainer> createState() => _SwipeBranchContainerState();
}

class _SwipeBranchContainerState extends State<SwipeBranchContainer> {
  late final PageController _controller = PageController(
    initialPage: widget.currentIndex,
  );

  /// Selama animasi dari tap navbar, halaman di antaranya (mis. Pesanan saat
  /// Beranda → Profil) tidak boleh ikut memicu perpindahan cabang.
  bool _animating = false;
  int _visibleIndex = 0;

  @override
  void initState() {
    super.initState();
    _visibleIndex = widget.currentIndex;
  }

  @override
  void didUpdateWidget(SwipeBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != _visibleIndex) _showPage(widget.currentIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _showPage(int index) async {
    _visibleIndex = index;
    if (!_controller.hasClients) return;
    final current = _controller.page?.round() ?? index;
    if (current == index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(index);
      return;
    }
    _animating = true;
    try {
      await _controller.animateToPage(
        index,
        duration: Duration(milliseconds: 240 + 60 * (current - index).abs()),
        curve: Curves.easeOutCubic,
      );
    } finally {
      if (mounted) _animating = false;
    }
  }

  void _onPageChanged(int index) {
    if (_animating || index == _visibleIndex) return;
    _visibleIndex = index;
    HapticFeedback.selectionClick();
    widget.onIndexChanged(index);
  }

  bool _onSwipeRequest(SwipeTabRequest request) {
    final target = (_visibleIndex + request.step).clamp(
      0,
      widget.children.length - 1,
    );
    if (target != _visibleIndex) {
      HapticFeedback.selectionClick();
      widget.onIndexChanged(target);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<SwipeTabRequest>(
      onNotification: _onSwipeRequest,
      child: PageView(
        key: const Key('shell-page-view'),
        controller: _controller,
        onPageChanged: _onPageChanged,
        // Tab tetangga ikut dibangun lebih dulu, jadi saat digeser datanya
        // sudah tampil (bukan kerangka loading).
        allowImplicitScrolling: true,
        // Clamping: tidak ada pantulan kosong di tab paling kiri/kanan.
        physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
        children: [
          // Tab aktif dan tetangganya tetap "hidup" (animasi + langganan
          // Riverpod) karena bisa terlihat saat digeser; tab yang jauh
          // dijeda seperti IndexedStack bawaan.
          for (final (index, child) in widget.children.indexed)
            TickerMode(
              enabled: (index - widget.currentIndex).abs() <= 1,
              child: child,
            ),
        ],
      ),
    );
  }
}

/// Bungkus `PageView` di dalam tab. Bila pengguna menggeser terus melewati
/// halaman pertama/terakhir, kirim [SwipeTabRequest] ke shell sehingga gestur
/// geser terasa menyambung: Aktif ← Beranda, Semua → Profil.
class EdgeSwipeHandoff extends StatefulWidget {
  const EdgeSwipeHandoff({super.key, required this.child, this.threshold = 56});

  final Widget child;

  /// Jarak overscroll (logical px) sebelum shell diminta pindah tab.
  final double threshold;

  @override
  State<EdgeSwipeHandoff> createState() => _EdgeSwipeHandoffState();
}

class _EdgeSwipeHandoffState extends State<EdgeSwipeHandoff> {
  double _overscroll = 0;
  bool _fired = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.horizontal) {
      return false;
    }
    if (notification is ScrollStartNotification ||
        notification is ScrollEndNotification) {
      _overscroll = 0;
      _fired = false;
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null &&
        !_fired) {
      // Arah berbalik: mulai hitung ulang.
      if (_overscroll != 0 &&
          _overscroll.sign != notification.overscroll.sign) {
        _overscroll = 0;
      }
      _overscroll += notification.overscroll;
      if (_overscroll.abs() >= widget.threshold) {
        _fired = true;
        // Indeks logis: lewat halaman terakhir = tab berikutnya (juga RTL,
        // karena PageView shell ikut dibalik).
        SwipeTabRequest(_overscroll > 0 ? 1 : -1).dispatch(context);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: widget.child,
    );
  }
}

/// Latar aksi yang terlihat di balik kartu saat kartu digeser (`Dismissible`).
class SwipeActionBackground extends StatelessWidget {
  const SwipeActionBackground({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.foreground,
    this.alignEnd = false,
    this.radius = 24,
  });

  final IconData icon;
  final String label;
  final Color color, foreground;
  final bool alignEnd;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final content = [
      Icon(icon, color: foreground, size: 22),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
        ),
      ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Row(
          mainAxisAlignment: alignEnd
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: alignEnd ? content.reversed.toList() : content,
        ),
      ),
    );
  }
}
