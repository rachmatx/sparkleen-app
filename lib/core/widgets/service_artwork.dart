import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_icons.dart';
import '../theme/service_icons.dart';
import 'app_artwork.dart';

/// Decorative artwork for a laundry service. Known catalogue services keep
/// their illustrated image; any other name a cashier types is matched by
/// keyword to icons, so new services never show as text only.
class ServiceArtwork extends StatelessWidget {
  const ServiceArtwork({
    super.key,
    required this.name,
    this.assetKey,
    this.width,
    required this.height,
  });

  final String name;
  final String? assetKey;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final art = ServiceIcons.resolve(name: name, assetKey: assetKey);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                      .clamp(0, constraints.maxHeight)
                      .toDouble()
                : constraints.maxHeight;
            return Center(
              child: SizedBox.square(
                dimension: side,
                child: _Composition(art: art, side: side),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Composition extends StatelessWidget {
  const _Composition({required this.art, required this.side});

  final ServiceArt art;
  final double side;

  @override
  Widget build(BuildContext context) {
    final raster = art.raster;
    final layers = art.layers;
    final badge = art.badge;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (raster != null)
          Positioned.fill(
            child: AppArtwork(asset: raster, height: side),
          )
        else if (layers.length == 1) ...[
          Positioned(
            left: side * .09,
            top: side * .11,
            width: side * .82,
            height: side * .82,
            child: _Svg(layers.first),
          ),
          if (badge == null)
            Positioned(
              left: side * .02,
              top: side * .02,
              width: side * .2,
              height: side * .2,
              child: const _Svg(ServiceIcons.kilau),
            ),
        ] else ...[
          // Back item top right, tool in front bottom left, like the
          // illustrated catalogue art.
          Positioned(
            right: 0,
            top: side * .06,
            width: side * .7,
            height: side * .7,
            child: _Svg(layers.first),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            width: side * .6,
            height: side * .6,
            child: _Svg(layers[1]),
          ),
          if (badge == null)
            Positioned(
              left: side * .1,
              top: side * .08,
              width: side * .17,
              height: side * .17,
              child: const _Svg(ServiceIcons.kilau),
            ),
        ],
        if (badge != null)
          Positioned(
            left: 0,
            top: 0,
            width: side * .3,
            height: side * .3,
            child: _Svg(badge),
          ),
      ],
    );
  }
}

class _Svg extends StatelessWidget {
  const _Svg(this.asset);

  final String asset;

  @override
  Widget build(BuildContext context) => asset.endsWith('.svg')
      ? _vector(context)
      : LayoutBuilder(
          builder: (context, c) =>
              AppArtwork(asset: asset, width: c.maxWidth, height: c.maxHeight),
        );

  Widget _vector(BuildContext context) => SvgPicture.asset(
    asset,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
    errorBuilder: (context, error, stackTrace) => FittedBox(
      child: Icon(
        AppIcons.local_laundry_service_outlined,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}
