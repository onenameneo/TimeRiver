// ignore_for_file: prefer_initializing_formals

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:prism_ui/card_surface.dart' as prism show PressLook;
import 'package:prism_ui/press_surface.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;

/// How a group's grid unfolds from under its header, as iOS 27's outline list
/// (`UICellAccessory.outlineDisclosure`) moves it: one block rising from
/// behind the header, clipped at its bottom edge, with a spring.
abstract final class UnfoldMotion {
  /// Critically damped, a 0.25 s response.
  static const spring = SpringDescription(
    mass: 1,
    stiffness: 631.65,
    damping: 50.27,
  );
  static const _tolerance = Tolerance(distance: 1e-3, velocity: 0.03);

  /// A chevron pointing at the label when folded, down when unfolded.
  static final chevronTurns = Tween<double>(begin: -0.25, end: 0);

  /// A play triangle pointing right when folded, down when unfolded.
  static final playTurns = Tween<double>(begin: 0, end: 0.25);

  /// Moves [controller] toward [open] from where it stands, so a tap during
  /// the motion turns it around without a jolt.
  static void run(
    AnimationController controller, {
    required bool open,
    bool animate = true,
  }) {
    final target = open ? 1.0 : 0.0;
    if (!animate) {
      controller.value = target;
      return;
    }
    if (!controller.isAnimating && controller.value == target) {
      return;
    }
    final simulation = SpringSimulation(
      spring,
      controller.value,
      target,
      controller.velocity,
      snapToEnd: true,
      tolerance: _tolerance,
    );
    open
        ? controller.animateWith(simulation)
        : controller.animateBackWith(simulation);
  }
}

/// What a header needs to draw itself while its group unfolds.
class UnfoldGroupHeader {
  const UnfoldGroupHeader({
    required this.unfold,
    required this.floating,
    required this.lift,
  });

  /// Drives the chevron and the rows' reveal.
  final Animation<double> unfold;

  /// How far the group's own rows have scrolled under the header, 0 to 1.
  final double floating;

  /// How strongly the header lifts off the rows under it, 0 to 1.
  final double lift;
}

/// A folding group: a card header pinned to the top while its grid scrolls
/// under it, and the grid in the same card, revealed from behind the header.
class UnfoldGroupSliver extends StatefulWidget {
  const UnfoldGroupSliver({
    super.key,
    required this.expanded,
    required this.onToggle,
    required this.headerHeight,
    required this.headerBuilder,
    required this.itemCount,
    required this.columns,
    required this.itemExtent,
    required this.itemBuilder,
    this.trailingBuilder,
    this.itemSpacing = 8,
    this.inset = 10,
    this.radius = 28,
    this.gap = 12,
    this.cardColor,
    this.pageColor,
  });

  final bool expanded;
  final VoidCallback onToggle;
  final double headerHeight;

  /// Sits inside the card the group draws around the header.
  final Widget Function(BuildContext context, UnfoldGroupHeader header)
  headerBuilder;

  /// Cells including any trailing action tile.
  final int itemCount;
  final int columns;
  final double itemExtent;
  final Widget Function(BuildContext context, int index) itemBuilder;

  /// Sits at the header's trailing edge, outside the header's press and
  /// semantics, for a control that must not toggle the group.
  final Widget Function(BuildContext context, UnfoldGroupHeader header)?
  trailingBuilder;

  final double itemSpacing;

  /// The grid's side and bottom padding inside the card.
  final double inset;
  final double radius;

  /// The gap after the group.
  final double gap;
  final Color? cardColor;

  /// The page behind the card, painted above the header so rows scrolled
  /// under it do not show around its top corners.
  final Color? pageColor;

  @override
  State<UnfoldGroupSliver> createState() => _UnfoldGroupSliverState();
}

class _UnfoldGroupSliverState extends State<UnfoldGroupSliver>
    with SingleTickerProviderStateMixin {
  static const _liftDistance = 16.0;

  late final _controller =
      AnimationController(vsync: this, value: widget.expanded ? 1 : 0)
        ..addStatusListener((_) {
          if (mounted) setState(() {});
        });

  @override
  void didUpdateWidget(UnfoldGroupSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded != oldWidget.expanded) {
      UnfoldMotion.run(
        _controller,
        open: widget.expanded,
        animate: !MediaQuery.disableAnimationsOf(context),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _rowCount =>
      (widget.itemCount + widget.columns - 1) ~/ widget.columns;

  double get _rowExtent => widget.itemExtent + widget.itemSpacing;

  double get _rowsExtent {
    final rows = _rowCount;
    return rows == 0
        ? 0
        : rows * widget.itemExtent +
              (rows - 1) * widget.itemSpacing +
              widget.inset;
  }

  Widget _buildHeader(
    BuildContext context, {
    required double floating,
    required double lift,
  }) {
    final colors = Theme.of(context).colorScheme;
    final top = widget.radius;
    final bottom = _controller.isCompleted ? top * floating : top;
    final shape = prism.AppShape.vertical(top: top, bottom: bottom);
    final header = UnfoldGroupHeader(
      unfold: _controller,
      floating: floating,
      lift: lift,
    );
    return SizedBox(
      height: widget.headerHeight,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: widget.cardColor ?? colors.surface,
          shape: shape,
          shadows: lift == 0 ? null : _floatingShadows(colors, lift),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: MergeSemantics(
                child: Semantics(
                  expanded: widget.expanded,
                  child: prism.PressSurface(
                    fill: const Color(0x00000000),
                    shape: shape,
                    look: prism.PressLook.tint,
                    onPressed: widget.onToggle,
                    child: widget.headerBuilder(context, header),
                  ),
                ),
              ),
            ),
            if (widget.trailingBuilder case final trailing?)
              trailing(context, header),
          ],
        ),
      ),
    );
  }

  Widget _buildRows(int visibleRows, double unfoldingExtent) {
    final rowExtent = _rowExtent;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(widget.inset, 0, widget.inset, widget.inset),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: widget.columns,
          crossAxisSpacing: widget.itemSpacing,
          mainAxisSpacing: widget.itemSpacing,
          mainAxisExtent: widget.itemExtent,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final row = index ~/ widget.columns;
          return UnfoldRow(
            key: ValueKey(index),
            motion: _controller,
            buildAfter: row < visibleRows
                ? math.max(0, 1 - (row + 1) * rowExtent / unfoldingExtent)
                : math.min(0.6 + 0.1 * (row - visibleRows), 0.95),
            builder: (_) => widget.itemBuilder(context, index),
          );
        }, childCount: widget.itemCount),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rows = _rowCount;
    final rowsExtent = _rowsExtent;
    final groupExtent =
        widget.headerHeight + (_controller.isDismissed ? 0.0 : rowsExtent);

    Widget? rowsSliver;
    if (!_controller.isDismissed && rows > 0) {
      final visible = math.min(
        rows.toDouble(),
        MediaQuery.sizeOf(context).height / _rowExtent,
      );
      final visibleRows = math.min(rows, visible.floor() + 1);
      final unfoldingExtent =
          visibleRows * widget.itemExtent +
          (visibleRows - 1) * widget.itemSpacing +
          (visibleRows == rows ? widget.inset : 0);
      rowsSliver = UnfoldSliver(
        motion: _controller,
        unfoldingExtent: unfoldingExtent,
        reach: widget.radius,
        decoration: ShapeDecoration(
          color: widget.cardColor ?? colors.surface,
          shape: prism.AppShape.vertical(top: 0, bottom: widget.radius),
        ),
        sliver: _buildRows(visibleRows, unfoldingExtent),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.only(bottom: widget.gap),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final beyondCache =
                  constraints.remainingCacheExtent <= 0 ||
                  constraints.scrollOffset + constraints.cacheOrigin >=
                      groupExtent;
              if (beyondCache) {
                return PinnedHeaderSliver(
                  child: SizedBox(height: widget.headerHeight),
                );
              }
              final under = widget.expanded
                  ? constraints.scrollOffset + constraints.overlap
                  : 0.0;
              final floating = (under / _liftDistance).clamp(0.0, 1.0);
              final lift = (math.min(under, rowsExtent - under) / _liftDistance)
                  .clamp(0.0, 1.0);
              final cover = widget.expanded ? constraints.overlap : 0.0;
              return PinnedHeaderSliver(
                child: RepaintBoundary(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (!_controller.isDismissed)
                        Positioned(
                          top: -cover,
                          left: 0,
                          right: 0,
                          height: cover + widget.headerHeight / 2,
                          child: ColoredBox(
                            color:
                                widget.pageColor ??
                                Theme.of(context).scaffoldBackgroundColor,
                          ),
                        ),
                      _buildHeader(context, floating: floating, lift: lift),
                    ],
                  ),
                ),
              );
            },
          ),
          ?rowsSliver,
        ],
      ),
    );
  }
}

List<BoxShadow> _floatingShadows(ColorScheme colorScheme, double lift) {
  final strength = colorScheme.brightness == Brightness.dark ? 3.0 : 1.0;
  return [
    BoxShadow(
      color: colorScheme.shadow.withValues(alpha: 0.08 * strength * lift),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: colorScheme.shadow.withValues(alpha: 0.04 * strength * lift),
      blurRadius: 3,
      offset: const Offset(0, 1),
    ),
  ];
}

/// The rows of a group under its header, in one structure whether they are
/// unfolding, settled or folding. While [motion] runs, the card behind them
/// grows from [reach] behind the header's rounded bottom corners to
/// [unfoldingExtent], the screen of rows the unfolding shows, and clips them.
class UnfoldSliver extends SingleChildRenderObjectWidget {
  const UnfoldSliver({
    super.key,
    required this.motion,
    required this.unfoldingExtent,
    required this.reach,
    required this.decoration,
    required Widget sliver,
  }) : super(child: sliver);

  final Animation<double> motion;
  final double unfoldingExtent;
  final double reach;
  final Decoration decoration;

  @override
  RenderUnfoldSliver createRenderObject(BuildContext context) =>
      RenderUnfoldSliver(
        motion: motion,
        unfoldingExtent: unfoldingExtent,
        reach: reach,
        decoration: decoration,
        configuration: createLocalImageConfiguration(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderUnfoldSliver renderObject,
  ) {
    renderObject
      ..motion = motion
      ..unfoldingExtent = unfoldingExtent
      ..reach = reach
      ..decoration = decoration
      ..configuration = createLocalImageConfiguration(context);
  }
}

class RenderUnfoldSliver extends RenderProxySliver {
  RenderUnfoldSliver({
    required Animation<double> motion,
    required double unfoldingExtent,
    required double reach,
    required Decoration decoration,
    required ImageConfiguration configuration,
  }) : _motion = motion,
       _unfoldingExtent = unfoldingExtent,
       _reach = reach,
       _decoration = decoration,
       _configuration = configuration;

  final _clipLayer = LayerHandle<ClipRectLayer>();
  BoxPainter? _painter;

  Animation<double> _motion;
  set motion(Animation<double> value) {
    if (value == _motion) {
      return;
    }
    if (attached) {
      _unlisten();
    }
    _motion = value;
    if (attached) {
      _listen();
    }
    markNeedsLayout();
  }

  double _unfoldingExtent;
  set unfoldingExtent(double value) {
    if (value == _unfoldingExtent) {
      return;
    }
    _unfoldingExtent = value;
    markNeedsLayout();
  }

  double _reach;
  set reach(double value) {
    if (value == _reach) {
      return;
    }
    _reach = value;
    markNeedsPaint();
  }

  Decoration _decoration;
  set decoration(Decoration value) {
    if (value == _decoration) {
      return;
    }
    _decoration = value;
    _painter?.dispose();
    _painter = null;
    markNeedsPaint();
  }

  ImageConfiguration _configuration;
  set configuration(ImageConfiguration value) {
    if (value == _configuration) {
      return;
    }
    _configuration = value;
    markNeedsPaint();
  }

  double get _shown => _unfoldingExtent * math.max(_motion.value, 0.0);

  double get _hidden => _motion.isCompleted ? 0 : _unfoldingExtent - _shown;

  void _listen() {
    _motion
      ..addListener(markNeedsLayout)
      ..addStatusListener(_handleStatus);
  }

  void _unlisten() {
    _motion
      ..removeListener(markNeedsLayout)
      ..removeStatusListener(_handleStatus);
  }

  void _handleStatus(AnimationStatus _) => markNeedsLayout();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen();
  }

  @override
  void detach() {
    _unlisten();
    super.detach();
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    _painter?.dispose();
    super.dispose();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    final constraints = this.constraints;
    (child.parentData! as SliverPhysicalParentData).paintOffset = Offset(
      0,
      -_hidden,
    );
    if (_motion.isCompleted) {
      child.layout(constraints, parentUsesSize: true);
      geometry = child.geometry;
      return;
    }
    // The block stands above its place while it moves, so the rows it shows
    // are laid out even where the viewport ends before their place.
    final needed = math.max(0.0, _unfoldingExtent - constraints.scrollOffset);
    child.layout(
      constraints.copyWith(
        remainingPaintExtent: math.max(
          constraints.remainingPaintExtent,
          needed,
        ),
        remainingCacheExtent: math.max(
          constraints.remainingCacheExtent,
          needed - constraints.cacheOrigin,
        ),
      ),
      parentUsesSize: true,
    );
    final shown = _shown;
    final paintExtent = calculatePaintOffset(constraints, from: 0, to: shown);
    geometry = SliverGeometry(
      scrollExtent: shown,
      paintExtent: paintExtent,
      maxPaintExtent: shown,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: shown),
      hasVisualOverflow: true,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || !geometry!.visible) {
      return;
    }
    final painter = _painter ??= _decoration.createBoxPainter(markNeedsPaint);
    final top = offset.translate(0, -constraints.scrollOffset);
    final width = constraints.crossAxisExtent;
    if (_motion.isCompleted) {
      _clipLayer.layer = null;
      painter.paint(
        context.canvas,
        top,
        _configuration.copyWith(size: Size(width, geometry!.scrollExtent)),
      );
      context.paintChild(child, offset);
      return;
    }
    final shown = _shown;
    painter.paint(
      context.canvas,
      top.translate(0, -_reach),
      _configuration.copyWith(size: Size(width, shown + _reach)),
    );
    _clipLayer.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(0, -constraints.scrollOffset, width, shown),
      (context, offset) =>
          context.paintChild(child, offset.translate(0, -_hidden)),
      oldLayer: _clipLayer.layer,
    );
  }

  @override
  double childMainAxisPosition(RenderSliver child) => -_hidden;

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    if (!_motion.isCompleted &&
        mainAxisPosition + constraints.scrollOffset >= _shown) {
      return false;
    }
    final child = this.child;
    return child != null &&
        child.geometry!.hitTestExtent > 0 &&
        child.hitTest(
          result,
          mainAxisPosition: mainAxisPosition + _hidden,
          crossAxisPosition: crossAxisPosition,
        );
  }
}

/// One cell of a group, built once [motion] passes [buildAfter], the share of
/// the unfolding at which its row shows.
class UnfoldRow extends StatefulWidget {
  const UnfoldRow({
    super.key,
    required this.motion,
    required this.buildAfter,
    required this.builder,
  });

  final Animation<double> motion;
  final double buildAfter;
  final WidgetBuilder builder;

  @override
  State<UnfoldRow> createState() => _UnfoldRowState();
}

class _UnfoldRowState extends State<UnfoldRow> {
  late bool _built = _due;

  bool get _due => widget.motion.value > widget.buildAfter;

  @override
  void initState() {
    super.initState();
    widget.motion.addListener(_handleMotion);
  }

  @override
  void didUpdateWidget(UnfoldRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.motion != oldWidget.motion) {
      oldWidget.motion.removeListener(_handleMotion);
      widget.motion.addListener(_handleMotion);
    }
    _built = _built || _due;
  }

  @override
  void dispose() {
    widget.motion.removeListener(_handleMotion);
    super.dispose();
  }

  void _handleMotion() {
    if (!_built && _due) {
      setState(() => _built = true);
    }
  }

  @override
  Widget build(BuildContext context) =>
      _built ? widget.builder(context) : const SizedBox.shrink();
}
