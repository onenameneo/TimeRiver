import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/motion.dart';

/// The decorative timeline diorama. Its parent supplies the size and visibility.
class RiverScene extends StatefulWidget {
  const RiverScene({
    super.key,
    required this.progress,
    required this.collapse,
    required this.active,
    required this.reducedMotion,
    this.pull = 0,
  });

  final double progress;
  final double collapse;
  final bool active;
  final bool reducedMotion;
  final double pull;

  @override
  State<RiverScene> createState() => _RiverSceneState();
}

typedef _Frame = ({double progress, double clock});

class _RiverSceneState extends State<RiverScene>
    with SingleTickerProviderStateMixin {
  static const _settle = 0.6;
  static final _spring = SpringCurve(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 135, ratio: 1),
    seconds: _settle,
  );

  final _mesh = _ProjectedMesh();
  late double _target = _limit(widget.progress, 5);
  late double _from = _target;
  late final _frame = ValueNotifier<_Frame>((progress: _target, clock: 0));
  late final _ticker = createTicker(_tick);
  Duration _previous = Duration.zero;
  double _transition = _settle;
  bool _tickersEnabled = true;
  bool _systemQuiet = false;

  bool get _quiet => widget.reducedMotion || _systemQuiet;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _systemQuiet = MediaQuery.disableAnimationsOf(context);
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didUpdateWidget(RiverScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final target = _limit(widget.progress, 5);
    final live =
        widget.active &&
        _tickersEnabled &&
        !_quiet &&
        _limit(widget.collapse, 1) < 1;
    if (!live) {
      _target = target;
      _transition = _settle;
      _frame.value = (progress: target, clock: _quiet ? 0 : _frame.value.clock);
      _stop();
      return;
    }
    if (target != _target) {
      _from = _frame.value.progress;
      _target = target;
      _transition = _from == target ? _settle : 0;
    }
    if (_transition < _settle || _target > 0.3) {
      if (!_ticker.isActive) _ticker.start();
    } else {
      _stop();
    }
  }

  void _stop() {
    _ticker.stop();
    _previous = Duration.zero;
  }

  void _tick(Duration elapsed) {
    final delta = elapsed - _previous;
    _previous = elapsed;
    final seconds = math.min(0.1, delta.inMicroseconds / 1000000);
    _transition = math.min(_settle, _transition + seconds);
    final p = _transition == _settle
        ? _target
        : _mix(_from, _target, _spring.transform(_transition / _settle));
    // The wrap is one full transit of a ripple, so it cannot jump on screen.
    _frame.value = (progress: p, clock: (_frame.value.clock + seconds) % 75);
    if (_transition == _settle && _target <= 0.3) _stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final collapse = _limit(widget.collapse, 1);
    // Scale and fade ride the compositor, so a scroll reuses the painted layer.
    final scale = _quiet
        ? 1.0
        : 1 - 0.16 * collapse + _limit(widget.pull, 120) / 2400;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: ClipRect(
          child: Opacity(
            opacity: 1 - collapse,
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.topCenter,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RiverPainter(
                    frame: _frame,
                    mesh: _mesh,
                    dark: Theme.of(context).brightness == Brightness.dark,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _limit(double x, double max) => x.isFinite ? x.clamp(0, max) : 0;
double _mix(double a, double b, double t) => a + (b - a) * t;
double _sq(double x) => x * x;
double _smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _channel(double z) => -0.65 + math.sin(z * 0.9) * 0.78 + z * 0.19;
double _bed(double z) => 0.06 + (5 - z) * 0.066;

// World-space heightfield for the ridges, basin and channel.
double _height(double x, double z) {
  final d = (x - _channel(z)).abs();
  final ridge =
      2.25 * math.exp(-(_sq(x + 3.05) / 2.6 + _sq(z + 2.8) / 4.6)) +
      1.9 * math.exp(-(_sq(x - 2.7) / 2.3 + _sq(z + 2.8) / 3.5)) +
      0.58 * math.exp(-(_sq(x + 3.5) / 2.8 + _sq(z - 1.8) / 3.2));
  final folds =
      (math.sin(x * 2.2 + z * 0.9) * 0.07 +
          math.sin(z * 2.8 - x * 0.6) * 0.045) *
      _smooth(0.4, 1.5, d);
  final basin = 1 - 0.62 * math.exp(-(_sq(x - 0.5) / 6 + _sq(z - 2) / 4));
  return _bed(z) -
      0.20 +
      (0.70 + ridge + folds) * _smooth(0.08, 1.8, d) * basin;
}

double _edge(double z) =>
    3.85 + math.sqrt(math.max(0, _sq(1.15) - _sq(math.max(0, z.abs() - 3.85))));

class _Point {
  _Point(this.x, this.y, this.z);

  final double x, y, z;

  // The camera never moves, so a point's screen position is fixed: cache it
  // instead of re-projecting the whole scene on every water level step.
  Offset? screen;
  double? depth;

  _Point atHeight(double height) => _Point(x, height, z);
  _Point toward(_Point b, double t) =>
      _Point(_mix(x, b.x, t), _mix(y, b.y, t), _mix(z, b.z, t));
}

class _Water {
  _Water(this.progress)
    : head = _smooth(0, 1, progress),
      stream = _smooth(1, 2, progress),
      river = _smooth(2, 3, progress),
      lake = _smooth(3, 4, progress),
      flood = _smooth(4, 5, progress);

  final double progress, head, stream, river, lake, flood;

  late final double _length = _mix(0.03, 1.15, head) + 5.3 * stream + 4 * river;
  late final double _width =
      0.74 * _smooth(0.12, 1, progress) -
      0.29 * stream +
      0.49 * river +
      0.6 * lake;
  late final double _join = _smooth(1, 1.8, progress);
  late final double _springEdge = (1 - _smooth(0.1, 1, progress)) * 0.74;
  static final double _pondX = _channel(-3.5);

  double level(double z) {
    final sloping = _bed(z) + 0.035 + 0.12 * river;
    return _mix(_mix(sloping, math.max(sloping, 0.71), lake), 1.57, flood);
  }

  double mask(double x, double z) {
    if (flood == 1) return -10;
    final pond = (math.sqrt(_sq(x - _pondX) + _sq((z + 3.5) / 0.85)) - 1) * 0.7;
    if (progress < 1) return pond + _springEdge;
    final streamMask = math.max(
      (x - _channel(z)).abs() - _width,
      math.max(-3.92 - z, z + 3.5 - _length),
    );
    final lakeMask =
        (math.sqrt(_sq((x - 0.25) / 3.1) + _sq((z - 1.8) / 2.7)) - lake) * 2.3 +
        (1 - lake) * 8;
    return _mix(math.min(_mix(pond, streamMask, _join), lakeMask), -10, flood);
  }
}

typedef _Ink = ({Color day, Color night});
typedef _Vertex = ({_Point p, _Ink ink});
typedef _Face = (_Vertex, _Vertex, _Vertex);

Color _tint(Color a, Color b, double t) => Color.lerp(a, b, t)!;

_Ink _lit(Color base, double nx, double ny, double nz, [double shade = 0]) {
  final length = math.sqrt(nx * nx + ny * ny + nz * nz);
  final sun = ((-0.42 * nx + 0.79 * ny + 0.46 * nz) / length).clamp(0.0, 1.0);
  final fill = ((0.47 * nx + 0.71 * ny - 0.54 * nz) / length).clamp(0.0, 1.0);
  final light = sun * (1 - shade);
  return (
    day: _tint(
      _tint(base, const Color(0xff476078), 0.49 - light * 0.36 - fill * 0.08),
      const Color(0xffffeed0),
      light * 0.28,
    ),
    night: _tint(
      _tint(base, const Color(0xff1e344d), 0.77 - light * 0.26 - fill * 0.04),
      const Color(0xffa1c3d1),
      light * 0.12,
    ),
  );
}

_Ink _waterInk(double depth) {
  final t = _smooth(0, 0.4, depth);
  final deep = _smooth(0.22, 1.45, depth);
  return (
    day: _tint(
      _tint(const Color(0xffa9e3cf), const Color(0xff42b8c2), t),
      const Color(0xff237dab),
      deep,
    ),
    night: _tint(
      _tint(const Color(0xff66b9b9), const Color(0xff318799), t),
      const Color(0xff1b526f),
      deep,
    ),
  );
}

class _Landscape {
  _Landscape() {
    const leaves = [Color(0xff287458), Color(0xff449465), Color(0xff83b66d)];
    for (var i = 0; i < 76; i++) {
      final x = math.sin(i * 43.17) * 4.4;
      final z = math.cos(i * 17.31) * 4.35;
      final y = _height(x, z);
      if ((x - _channel(z)).abs() <= 1.35 || y >= 2.45 || y <= 0.42) continue;
      final size = 0.7 + (i % 5) * 0.11;
      final faces = <_Face>[];
      _orb(
        faces,
        _Point(x, y + 0.21 * size, z),
        0.046 * size,
        0.30 * size,
        0.046 * size,
        const Color(0xff806b54),
      );
      for (var tier = 0; tier < 3; tier++) {
        final r = 0.33 * (1 - tier * 0.22) * size;
        _orb(
          faces,
          _Point(
            x + (tier == 1 ? 0.07 * size : 0),
            y - 0.03 + (0.48 + tier * 0.25) * size,
            z,
          ),
          r,
          0.33 * (1.25 - tier * 0.1) * size,
          r,
          leaves[(i + tier) % leaves.length],
        );
      }
      trees.add((root: _Point(x, y, z), faces: faces));
    }

    for (var j = 0; j <= resolution; j++) {
      final z = _mix(-5, 5, j / resolution);
      final edge = _edge(z);
      final center = _channel(z);
      for (var i = 0; i <= resolution; i++) {
        final t = i / (resolution / 2);
        final x = t <= 1 ? _mix(-edge, center, t) : _mix(center, edge, t - 1);
        final y = _height(x, z);
        final d = (x - center).abs();
        final grass = _tint(
          const Color(0xff9aca83),
          const Color(0xff6fae72),
          _smooth(0.65, 1.2, y),
        );
        final crest = _tint(
          grass,
          const Color(0xffb4cb98),
          _smooth(1.45, 2.0, y),
        );
        final soil = _tint(
          const Color(0xffdbcc9f),
          crest,
          _smooth(0.8, 1.45, d),
        );
        var shade = 0.0;
        for (final (:root, faces: _) in trees) {
          final d2 = _sq(x - root.x - 0.17) + _sq(z - root.z + 0.19);
          if (d2 < 0.27) shade = math.max(shade, (1 - d2 / 0.27) * 0.48);
        }
        const e = 0.025;
        grid.add((
          p: _Point(x, y, z),
          ink: _lit(
            soil,
            _height(x - e, z) - _height(x + e, z),
            2 * e,
            _height(x, z - e) - _height(x, z + e),
            shade,
          ),
        ));
      }
    }
    const row = resolution + 1;
    for (var j = 0; j < resolution; j++) {
      for (var i = 0; i < resolution; i++) {
        final a = j * row + i, b = a + 1, c = a + row, d = c + 1;
        if ((i + j).isEven) {
          triangles.addAll([(a, c, d), (a, d, b)]);
        } else {
          triangles.addAll([(a, c, b), (b, c, d)]);
        }
      }
    }
    for (final (a, b, c) in triangles) {
      ground.add((grid[a], grid[b], grid[c]));
    }
    perimeter.addAll([
      for (var i = 0; i <= resolution; i++) i,
      for (var j = 1; j <= resolution; j++) j * row + resolution,
      for (var i = resolution - 1; i >= 0; i--) resolution * row + i,
      for (var j = resolution - 1; j > 0; j--) j * row,
    ]);
    const strata = [Color(0xffc4a775), Color(0xffe9d5ae), Color(0xffa98760)];
    for (var i = 0; i < perimeter.length; i++) {
      final a = grid[perimeter[i]].p;
      final b = grid[perimeter[(i + 1) % perimeter.length]].p;
      _Point seam(_Point p, int band) => p.atHeight(
        -0.08 -
            band * 0.30 +
            (band == 2 ? 0 : math.sin(p.x * 2 + p.z * 1.8) * 0.035),
      );
      for (var band = 0; band < 3; band++) {
        final ink = _lit(strata[band], b.z - a.z, 0, a.x - b.x);
        _quad(
          ground,
          band == 0 ? a : seam(a, band - 1),
          band == 0 ? b : seam(b, band - 1),
          seam(b, band),
          seam(a, band),
          ink,
        );
      }
    }
    for (var i = 0; i < 24; i++) {
      final z = -4.3 + i * 0.36;
      final x = _channel(z) + (i.isEven ? -1 : 1) * (1.16 + (i % 3) * 0.14);
      _orb(
        ground,
        _Point(x, _height(x, z), z),
        0.25,
        0.14,
        0.18,
        const Color(0xffddd3b8),
      );
    }
  }

  static const resolution = 36;
  final grid = <_Vertex>[];
  final triangles = <(int, int, int)>[];
  final perimeter = <int>[];
  final ground = <_Face>[];
  final trees = <({_Point root, List<_Face> faces})>[];
}

void _quad(
  List<_Face> faces,
  _Point a,
  _Point b,
  _Point c,
  _Point d,
  _Ink ink,
) {
  final aa = (p: a, ink: ink), bb = (p: b, ink: ink);
  final cc = (p: c, ink: ink), dd = (p: d, ink: ink);
  faces.addAll([(aa, bb, cc), (aa, cc, dd)]);
}

void _orb(
  List<_Face> faces,
  _Point p,
  double rx,
  double ry,
  double rz,
  Color base,
) {
  const sides = 7;
  final top = (p: p.atHeight(p.y + ry), ink: _lit(base, 0, 1, 0));
  final bottom = (p: p.atHeight(p.y - ry), ink: _lit(base, 0, -1, 0));
  final rings = [
    for (final y in [-0.45, 0.38])
      [
        for (var i = 0; i < sides; i++)
          () {
            final angle = i * 2 * math.pi / sides;
            final x = math.cos(angle) * math.sqrt(1 - y * y);
            final z = math.sin(angle) * math.sqrt(1 - y * y);
            return (
              p: _Point(p.x + x * rx, p.y + y * ry, p.z + z * rz),
              ink: _lit(base, x / rx, y / ry, z / rz),
            );
          }(),
      ],
  ];
  for (var i = 0; i < sides; i++) {
    final j = (i + 1) % sides;
    final a = rings[0][i], b = rings[0][j], c = rings[1][i], d = rings[1][j];
    faces.addAll([(bottom, a, b), (a, c, d), (a, d, b), (c, top, d)]);
  }
}

void _addWater(List<_Face> faces, _Landscape land, _Water water) {
  final samples = [
    for (final v in land.grid)
      () {
        final p = v.p;
        final level = water.level(p.z);
        return (
          p: p.atHeight(level + 0.012),
          d: math.max(p.y - level, water.mask(p.x, p.z)),
          depth: level - p.y,
        );
      }(),
  ];
  final wet = [for (final s in samples) (p: s.p, ink: _waterInk(s.depth))];
  for (final (a, b, c) in land.triangles) {
    final da = samples[a].d, db = samples[b].d, dc = samples[c].d;
    if (da > 0 && db > 0 && dc > 0) continue;
    if (da <= 0 && db <= 0 && dc <= 0) {
      faces.add((wet[a], wet[b], wet[c]));
      continue;
    }
    final polygon = <_Vertex>[];
    // Clip each shoreline triangle against the combined height and flow mask.
    for (final (i, j) in [(a, b), (b, c), (c, a)]) {
      final s = samples[i], t = samples[j];
      if (s.d <= 0) polygon.add(wet[i]);
      if ((s.d <= 0) != (t.d <= 0)) {
        final f = s.d / (s.d - t.d);
        polygon.add((
          p: s.p.toward(t.p, f),
          ink: _waterInk(_mix(s.depth, t.depth, f)),
        ));
      }
    }
    for (var i = 1; i + 1 < polygon.length; i++) {
      faces.add((polygon[0], polygon[i], polygon[i + 1]));
    }
  }
  const cutaway = (day: Color(0xff348ba5), night: Color(0xff245d76));
  for (var i = 0; i < land.perimeter.length; i++) {
    final j = land.perimeter[i],
        k = land.perimeter[(i + 1) % land.perimeter.length];
    final s = samples[j], t = samples[k];
    if (s.d >= 0 && t.d >= 0) continue;
    var a = land.grid[j].p, b = land.grid[k].p;
    var aa = s.p, bb = t.p;
    if (s.d > 0) {
      final f = s.d / (s.d - t.d);
      a = a.toward(b, f);
      aa = aa.toward(bb, f);
    } else if (t.d > 0) {
      final f = s.d / (s.d - t.d);
      b = a.toward(b, f);
      bb = aa.toward(bb, f);
    }
    _quad(faces, aa, bb, b, a, cutaway);
  }
}

class _Camera {
  // The view holds still while the page scrolls: re-projecting the mesh for a
  // slight tilt cost more than the fade made visible.
  _Camera() : angle = math.pi / 4, rise = 13.1;

  final double angle, rise;
  late final double _x = math.sin(angle), _z = math.cos(angle);
  late final double _distance = math.sqrt(18 * 18 + rise * rise);
  late final double _sin = rise / _distance, _cos = 18 / _distance;
  static final double _focal = 0.5 / math.tan(17 * math.pi / 180);

  double depth(_Point p) => p.depth ??= _depth(p);

  double _depth(_Point p) =>
      _distance - (_x * p.x + _z * p.z) * _cos - (p.y - 0.5) * _sin;

  Offset project(_Point p) => p.screen ??= _project(p);

  Offset _project(_Point p) {
    final scale = _focal / depth(p);
    return Offset(
      (_z * p.x - _x * p.z) * scale,
      ((_x * p.x + _z * p.z) * _sin - (p.y - 0.5) * _cos) * scale,
    );
  }

  bool visible(_Point p) {
    final eye = _Point(_x * 18, rise + 0.5, _z * 18);
    for (var t = 0.014; t < 0.56; t += 0.014) {
      final q = p.toward(eye, t);
      if (q.z.abs() > 5 || q.x.abs() > _edge(q.z)) break;
      if (_height(q.x, q.z) > q.y) return false;
    }
    return true;
  }
}

class _Proj {
  _Proj(this.depth, this.a, this.b, this.c, this.face);

  final double depth;
  final Offset a, b, c;
  final _Face face;
}

class _ProjectedMesh {
  static final _land = _Landscape();
  final _camera = _Camera();
  final _order = <_Proj>[];
  late _Water water;
  ui.Vertices? vertices;
  bool? _dark;
  int? _step;
  late List<_Face> _faces;

  void update(bool dark, double progress) {
    final step = (progress * 40).round();
    if (_dark == dark && _step == step) return;
    _dark = dark;
    if (_step != step) {
      _step = step;
      water = _Water(step / 40);
      _faces = [..._land.ground];
      if (step > 0) _addWater(_faces, _land, water);
      for (final (:root, :faces) in _land.trees) {
        if (water.mask(root.x, root.z) > 0 ||
            water.level(root.z) < root.y + 0.12) {
          _faces.addAll(faces);
        }
      }
    }
    _order.clear();
    for (final face in _faces) {
      final (a, b, c) = face;
      final pa = _camera.project(a.p),
          pb = _camera.project(b.p),
          pc = _camera.project(c.p);
      final cross =
          (pb.dx - pa.dx) * (pc.dy - pa.dy) - (pb.dy - pa.dy) * (pc.dx - pa.dx);
      if (cross >= 0) continue;
      final depth =
          _camera.depth(a.p) + _camera.depth(b.p) + _camera.depth(c.p);
      _order.add(_Proj(depth, pa, pb, pc, face));
    }
    // shortcut: centroid ordering approximates depth at small intersections; use a depth buffer if the scene gets more complex.
    _order.sort((a, b) => b.depth.compareTo(a.depth));
    final points = Float32List(_order.length * 6);
    final colors = Int32List(_order.length * 3);
    var i = 0;
    for (final p in _order) {
      final (va, vb, vc) = p.face;
      final j = i * 2;
      points[j] = p.a.dx;
      points[j + 1] = p.a.dy;
      points[j + 2] = p.b.dx;
      points[j + 3] = p.b.dy;
      points[j + 4] = p.c.dx;
      points[j + 5] = p.c.dy;
      colors[i++] = (dark ? va.ink.night : va.ink.day).toARGB32();
      colors[i++] = (dark ? vb.ink.night : vb.ink.day).toARGB32();
      colors[i++] = (dark ? vc.ink.night : vc.ink.day).toARGB32();
    }
    vertices = ui.Vertices.raw(ui.VertexMode.triangles, points, colors: colors);
  }
}

class _RiverPainter extends CustomPainter {
  _RiverPainter({required this.frame, required this.mesh, required this.dark})
    : super(repaint: frame);

  final ValueNotifier<_Frame> frame;
  final _ProjectedMesh mesh;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final (:progress, :clock) = frame.value;
    mesh.update(dark, progress);
    // Measured from a rendered frame: the island is as wide as the unit and
    // 0.804 as tall, with its centre 0.044 of the unit below the projection
    // origin. Framing from those numbers keeps it evenly placed in any box.
    final unit = math.min(size.height / .804, size.width);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2 - .044 * unit);
    canvas.scale(unit);
    final paint = Paint();
    canvas.drawVertices(mesh.vertices!, BlendMode.dst, paint);
    if (progress > 0.3) _ripples(canvas, paint, unit, clock);
    canvas.restore();
  }

  void _ripples(Canvas canvas, Paint paint, double unit, double clock) {
    final water = mesh.water;
    final camera = mesh._camera;
    paint.strokeCap = StrokeCap.round;
    paint.strokeWidth = 0.9 / unit;
    final ink = dark ? const Color(0xff83c9d9) : const Color(0xffdcf8f3);
    for (var i = 0; i < 26; i++) {
      final z = -4.5 + (i * 0.913 + clock * 0.12) % 9;
      final x =
          _channel(z) +
          math.sin(i * 31) * (0.1 + _smooth(3, 5, water.progress) * 3.8);
      final width = 0.08 + (i % 4) * 0.034;
      if (x.abs() + width >= _edge(z)) continue;
      final y = water.level(z);
      if (water.mask(x, z) >= -0.12 || y <= _height(x, z) + 0.07) continue;
      final p = _Point(x, y + 0.028, z);
      if (!camera.visible(p)) continue;
      final strength = 0.5 + math.sin(i * 2.6 + z * math.pi * 2 / 9) * 0.23;
      paint.color = ink.withValues(alpha: strength);
      canvas.drawLine(
        camera.project(_Point(x - width, p.y, z)),
        camera.project(_Point(x + width, p.y, z)),
        paint,
      );
      paint.color = ink.withValues(alpha: strength * 0.46);
      canvas.drawLine(
        camera.project(_Point(x - width * 0.4, p.y, z + 0.09)),
        camera.project(_Point(x + width * 0.8, p.y, z + 0.09)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RiverPainter oldDelegate) => dark != oldDelegate.dark;
}
