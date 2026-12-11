import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'domain.dart';
import 'state.dart';

const violet = Color(0xff6945ed);
const ink = Color(0xff24203b);
const mint = Color(0xff087a61);
const heroGradient = LinearGradient(
  colors: [Color(0xff6139de), Color(0xff493fbd), Color(0xff364aab)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const avatarColors = [
  Color(0xffeee6ff),
  Color(0xffdbeafd),
  Color(0xfffce6df),
  Color(0xffd7f1e6),
  Color(0xfffaeaca),
  Color(0xfff2dced),
];
const avatarInks = [
  Color(0xff5029af),
  Color(0xff24538d),
  Color(0xff9a402a),
  Color(0xff176548),
  Color(0xff79541f),
  Color(0xff80386e),
];

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: violet, brightness: brightness)
      .copyWith(
        surface: dark ? const Color(0xff161425) : const Color(0xfff7f7fc),
        surfaceContainerLowest: dark ? const Color(0xff211d34) : Colors.white,
        onSurface: dark ? const Color(0xfff2eeff) : ink,
        primary: dark ? const Color(0xffc3b3ff) : const Color(0xff5b36d4),
        onPrimary: dark ? const Color(0xff291568) : Colors.white,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.6,
        height: 1.08,
      ),
      headlineMedium: TextStyle(
        fontWeight: FontWeight.w800,
        letterSpacing: -1,
        height: 1.13,
      ),
      headlineSmall: TextStyle(
        fontWeight: FontWeight.w800,
        letterSpacing: -.65,
      ),
      titleLarge: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.35),
      titleMedium: TextStyle(fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(height: 1.45),
      bodyMedium: TextStyle(height: 1.35),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      indicatorColor: scheme.primary.withValues(alpha: .13),
      elevation: 0,
      height: 68,
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: .5),
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(15),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: heroGradient,
      borderRadius: BorderRadius.circular(size * .29),
    ),
    child: Center(
      child: Icon(
        Icons.swap_horiz_rounded,
        size: size * .71,
        color: Colors.white,
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(17),
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .48)),
        borderRadius: BorderRadius.circular(21),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.refresh});
  final List<Widget> children;
  final Future<void> Function()? refresh;
  @override
  Widget build(BuildContext context) {
    final body = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(21, 12, 21, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
    return refresh == null
        ? body
        : RefreshIndicator(onRefresh: refresh!, child: body);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 19, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (action != null) TextButton(onPressed: onTap, child: Text(action!)),
      ],
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar(this.state, this.person, {super.key, this.size = 48});
  final ExchangeState state;
  final Person? person;
  final double size;
  @override
  Widget build(BuildContext context) {
    final index =
        (person?.name.codeUnits.fold(0, (a, b) => a + b) ?? 0) %
        avatarColors.length;
    final initial = Text(
      person?.initials ?? '?',
      style: TextStyle(
        color: avatarInks[index],
        fontWeight: FontWeight.w800,
        fontSize: size * .35,
      ),
    );
    return Container(
      height: size,
      width: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: avatarColors[index],
        borderRadius: BorderRadius.circular(size * .33),
      ),
      clipBehavior: Clip.antiAlias,
      child: person?.photo.isNotEmpty != true
          ? initial
          : FutureBuilder<Uint8List?>(
              future: state.photo(person!.photo),
              builder: (context, snapshot) => snapshot.data == null
                  ? initial
                  : Image.memory(
                      snapshot.data!,
                      height: size,
                      width: size,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => initial,
                    ),
            ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.icon, this.strong = false});
  final String text;
  final IconData? icon;
  final bool strong;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: strong
            ? colors.primary.withValues(alpha: .12)
            : colors.surfaceContainerHighest.withValues(alpha: .58),
        borderRadius: BorderRadius.circular(30),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: colors.primary),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: strong ? colors.primary : colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.title, this.description, {super.key});
  final IconData icon;
  final String title, description;
  @override
  Widget build(BuildContext context) => Panel(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 17),
      child: Column(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 32),
          const SizedBox(height: 10),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(description, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class OrbitArt extends StatelessWidget {
  const OrbitArt({super.key});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _OrbitPainter(), size: const Size(260, 210));
}

class _OrbitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * .61, size.height * .50);
    final scale = math.min(size.width, size.height) / 200;
    canvas.scale(scale);
    final ring = Paint()
      ..color = Colors.white.withValues(alpha: .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final radius in [58.0, 89.0, 120.0, 151.0]) {
      canvas.drawCircle(Offset.zero, radius, ring);
    }
    canvas.rotate(-.35);
    final glow = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xffc3b9ff), Color(0xff7761f5), Color(0x007e6dff)],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 90));
    canvas.drawCircle(Offset.zero, 90, glow);
    final tile = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-47, -47, 94, 94),
      const Radius.circular(29),
    );
    canvas.drawRRect(
      tile,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffd8ceff), Color(0xff6d6ce9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(tile.outerRect),
    );
    canvas.drawRRect(tile, ring);
    final glyph = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final arrows = Path()
      ..moveTo(-23, -9)
      ..lineTo(21, -9)
      ..lineTo(12, -18)
      ..moveTo(23, 10)
      ..lineTo(-21, 10)
      ..lineTo(-12, 19);
    canvas.drawPath(arrows, glyph);
    for (final p in [
      const Offset(-81, 37),
      const Offset(70, 41),
      const Offset(38, -82),
      const Offset(-53, -55),
    ]) {
      canvas.drawCircle(p, 3, Paint()..color = const Color(0xffd9d5ff));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  )..repeat(reverse: true);
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: .42, end: 1.0).animate(controller),
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final width in [160.0, 230.0, 110.0])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Container(
                width: width,
                height: 11,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

Future<bool> perform(
  BuildContext context,
  ExchangeState state,
  Future<void> Function() action,
) async {
  final okay = await state.run(action);
  if (!okay && context.mounted && state.error != null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(state.error!)));
  }
  return okay;
}

void openPage(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

String dateLabel(BuildContext context, DateTime date) {
  final labels = MaterialLocalizations.of(context);
  return '${labels.formatShortDate(date)} · ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}
