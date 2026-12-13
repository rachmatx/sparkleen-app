import '../../../core/theme/app_icons.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_assets.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/swipe_navigation.dart';
import '../application/pesanan_controller.dart';
import 'widgets/transaksi_card.dart';
import '../../home/presentation/widgets/customer_header.dart';

class PesananPage extends ConsumerStatefulWidget {
  const PesananPage({super.key, this.fullHistory = false});
  final bool fullHistory;

  @override
  ConsumerState<PesananPage> createState() => _PesananPageState();
}

class _PesananPageState extends ConsumerState<PesananPage> {
  final _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (!_pages.hasClients) return;
    final current = _pages.page?.round() ?? 0;
    if (current == index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colors = theme.colorScheme;

    final pages = PageView(
      key: const Key('pesanan-scope-pages'),
      controller: _pages,
      // Clamping agar geser di ujung (Aktif/Semua) bisa diteruskan ke tab.
      physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
      onPageChanged: (_) => HapticFeedback.selectionClick(),
      children: [
        for (final scope in PesananScope.values)
          _ScopeOrderList(scope: scope, fullHistory: widget.fullHistory),
      ],
    );

    return AppBackdrop(
      child: Scaffold(
        appBar: widget.fullHistory
            ? AppBar(title: const Text('Riwayat pesanan'))
            : null,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.fullHistory)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: CustomerHeader(),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.fullHistory ? 'Semua pesanan' : 'Pesanan',
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pantau perjalanan cucianmu.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: _ScopeTabs(controller: _pages, onSelect: _select),
              ),
              Expanded(
                child: widget.fullHistory
                    ? pages
                    : EdgeSwipeHandoff(child: pages),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _scopeLabel(PesananScope scope) => switch (scope) {
  PesananScope.aktif => 'Aktif',
  PesananScope.selesai => 'Selesai',
  PesananScope.semua => 'Semua',
};

/// Segmen Aktif/Selesai/Semua dengan pil yang ikut bergeser bersama jari.
/// Label digambar dua lapis: abu-abu di dasar dan putih yang dipotong
/// sebentuk pil, sehingga teks tetap tajam saat pil berada di antara dua
/// segmen.
class _ScopeTabs extends StatelessWidget {
  const _ScopeTabs({required this.controller, required this.onSelect});

  final PageController controller;
  final ValueChanged<int> onSelect;

  static const _gap = 4.0;
  static const _radius = 20.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const scopes = PesananScope.values;
    final labelStyle = theme.textTheme.labelLarge?.copyWith(fontSize: 13);

    Widget labels({
      required Color color,
      required bool interactive,
      double? page,
    }) {
      return Row(
        children: [
          for (final (i, scope) in scopes.indexed) ...[
            if (i > 0) const SizedBox(width: _gap),
            Expanded(
              child: interactive
                  ? Semantics(
                      selected: page?.round() == i,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 12,
                          ),
                          foregroundColor: color,
                          textStyle: labelStyle,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(_radius),
                          ),
                        ),
                        onPressed: () => onSelect(i),
                        child: Text(
                          _scopeLabel(scope),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : Center(
                      child: Text(
                        _scopeLabel(scope),
                        textAlign: TextAlign.center,
                        style: labelStyle?.copyWith(color: color),
                      ),
                    ),
            ),
          ],
        ],
      );
    }

    return AppCard(
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width =
              (constraints.maxWidth - _gap * (scopes.length - 1)) /
              scopes.length;
          return AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final page =
                  controller.hasClients && controller.position.haveDimensions
                  ? controller.page ?? 0
                  : controller.initialPage.toDouble();
              final left =
                  page.clamp(0, scopes.length - 1).toDouble() * (width + _gap);
              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: left,
                    width: width,
                    child: DecoratedBox(
                      key: const Key('pesanan-scope-indicator'),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(_radius),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: .25),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
                  labels(
                    color: colors.onSurfaceVariant,
                    interactive: true,
                    page: page,
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: ClipPath(
                          clipper: _PillClipper(left, width, _radius),
                          child: labels(
                            color: Colors.white,
                            interactive: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _PillClipper extends CustomClipper<Path> {
  const _PillClipper(this.left, this.width, this.radius);
  final double left, width, radius;

  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromLTRBR(
        left,
        0,
        left + width,
        size.height,
        Radius.circular(radius),
      ),
    );

  @override
  bool shouldReclip(_PillClipper old) =>
      old.left != left || old.width != width || old.radius != radius;
}

/// Satu halaman segmen. Tetap hidup saat digeser agar posisi gulir dan data
/// tidak hilang.
class _ScopeOrderList extends ConsumerStatefulWidget {
  const _ScopeOrderList({required this.scope, required this.fullHistory});

  final PesananScope scope;
  final bool fullHistory;

  @override
  ConsumerState<_ScopeOrderList> createState() => _ScopeOrderListState();
}

class _ScopeOrderListState extends ConsumerState<_ScopeOrderList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Future<void> _refresh() =>
      ref.read(pesananControllerProvider(widget.scope).notifier).refresh();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scope = widget.scope;
    final async = ref.watch(pesananControllerProvider(scope));
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom + 24;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.fullHistory && (async.value?.items.isNotEmpty ?? false))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    '${async.value!.items.length.clamp(0, 20)} pesanan terbaru',
                    style: textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(child: Divider(height: 1)),
              ],
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: AsyncValueView<PesananState>(
              value: async,
              isEmpty: (data) => data.items.isEmpty,
              onRetry: _refresh,
              emptyBuilder: (context) => RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(bottom: bottomInset),
                  children: [
                    const SizedBox(height: 12),
                    EmptyState(
                      icon: AppIcons.receipt_long_outlined,
                      illustrationAsset: scope == PesananScope.aktif
                          ? AppAssets.emptyActiveOrder
                          : AppAssets.emptyOrderHistory,
                      message: _emptyMessage(scope),
                    ),
                  ],
                ),
              ),
              builder: (context, data) {
                final items = widget.fullHistory
                    ? data.items
                    : data.items.take(20).toList();
                final showFooter =
                    data.hasMore ||
                    (!widget.fullHistory && data.items.length > 20) ||
                    data.error != null ||
                    data.isLoadingMore;
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(top: 4, bottom: bottomInset),
                    itemCount: items.length + (showFooter ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index >= items.length) {
                        if (data.error != null || data.isLoadingMore) {
                          return _LoadMoreFooter(scope: scope, state: data);
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: OutlinedButton(
                            onPressed: widget.fullHistory
                                ? ref
                                      .read(
                                        pesananControllerProvider(scope)
                                            .notifier,
                                      )
                                      .loadMore
                                : () => context.push('/riwayat-pesanan'),
                            child: Text(
                              widget.fullHistory
                                  ? 'Muat 20 berikutnya'
                                  : 'Lihat semua pesanan',
                            ),
                          ),
                        );
                      }
                      final transaksi = items[index];
                      return TransaksiCard(
                        transaksi: transaksi,
                        onTap: () => context.push('/pesanan/${transaksi.id}'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  String _emptyMessage(PesananScope scope) {
    return switch (scope) {
      PesananScope.aktif => 'Tidak ada pesanan aktif.',
      PesananScope.selesai => 'Belum ada pesanan selesai.',
      PesananScope.semua => 'Belum ada pesanan.',
    };
  }
}

class _LoadMoreFooter extends ConsumerWidget {
  const _LoadMoreFooter({required this.scope, required this.state});

  final PesananScope scope;
  final PesananState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final error = state.error;
    if (error != null) {
      final message = error is ApiException
          ? error.message
          : 'Gagal memuat pesanan berikutnya.';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            TextButton(
              onPressed: () => ref
                  .read(pesananControllerProvider(scope).notifier)
                  .loadMore(),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}
