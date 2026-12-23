// Draws the app icon from the ruler mark in design/html/System.dc.html and
// writes every iOS and Android variant. Colors come from design/tokens.json.
//
// Run from the repository root:
//   fvm dart run tool/generate_app_icons.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// A rounded bar on the 100 x 100 canvas of the design.
typedef Bar = ({double x, double y, double w, double h, double r, bool tick});

const List<Bar> mark = [
  (x: 17, y: 40, w: 8, h: 34, r: 2, tick: false),
  (x: 28.6, y: 22, w: 8, h: 52, r: 2, tick: false),
  (x: 40.2, y: 34, w: 8, h: 40, r: 2, tick: false),
  (x: 51.8, y: 56, w: 4, h: 18, r: 1.5, tick: true),
  (x: 63.4, y: 56, w: 4, h: 18, r: 1.5, tick: true),
  (x: 75, y: 56, w: 4, h: 18, r: 1.5, tick: true),
];

typedef Palette = ({int background, int bar, int tick});

const String ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
const String res = 'android/app/src/main/res';

void main() {
  final tokens = jsonDecode(
    File('design/tokens.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  int token(String mode, String name) {
    final hex = (tokens[mode] as Map<String, dynamic>)[name] as String;
    return int.parse(hex.substring(1), radix: 16);
  }

  final light = (
    background: token('light', 'card'),
    bar: token('light', 'blood'),
    tick: token('light', 'ink'),
  );
  final dark = (
    background: token('light', 'ink'),
    bar: token('dark', 'blood'),
    tick: token('light', 'card'),
  );
  // iOS colors the tinted icon itself, so it wants grayscale.
  const tinted = (background: 0x000000, bar: 0xFFFFFF, tick: 0xB3B3B3);

  writePng('$ios/AppIcon-light.png', 1024, light);
  writePng('$ios/AppIcon-dark.png', 1024, dark);
  writePng('$ios/AppIcon-tinted.png', 1024, tinted);
  writeText('$ios/Contents.json', iosContents());

  // Android 7 and older have no adaptive icons.
  const densities = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };
  densities.forEach((density, size) {
    writePng(
      '$res/mipmap-$density/ic_launcher.png',
      size,
      dark,
      cornerRadius: 23,
    );
  });

  writeText('$res/mipmap-anydpi-v26/ic_launcher.xml', '''
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
''');
  writeText('$res/drawable/ic_launcher_background.xml', '''
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="${hex(dark.background)}" />
</shape>
''');
  writeText(
    '$res/drawable/ic_launcher_foreground.xml',
    vector(bar: dark.bar, tick: dark.tick),
  );
  writeText(
    '$res/drawable/ic_launcher_monochrome.xml',
    vector(bar: 0xFFFFFF, tick: 0xFFFFFF),
  );
}

String hex(int rgb) =>
    '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';

void writeText(String path, String content) {
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(content);
}

String iosContents() {
  Map<String, Object> image(String file, [String? luminosity]) => {
    if (luminosity != null)
      'appearances': [
        {'appearance': 'luminosity', 'value': luminosity},
      ],
    'filename': file,
    'idiom': 'universal',
    'platform': 'ios',
    'size': '1024x1024',
  };
  final contents = {
    'images': [
      image('AppIcon-light.png'),
      image('AppIcon-dark.png', 'dark'),
      image('AppIcon-tinted.png', 'tinted'),
    ],
    'info': {'author': 'xcode', 'version': 1},
  };
  return '${const JsonEncoder.withIndent('  ').convert(contents)}\n';
}

/// The mark as an Android vector. The 100 unit canvas maps to the visible
/// 72dp of the 108dp layer, which keeps every bar in the 66dp safe circle.
String vector({required int bar, required int tick}) {
  final paths = StringBuffer();
  for (final b in mark) {
    final r = b.r;
    final data =
        'M${b.x + r},${b.y}h${b.w - 2 * r}a$r,$r 0 0 1 $r,$r'
        'v${b.h - 2 * r}a$r,$r 0 0 1 -$r,$r'
        'h-${b.w - 2 * r}a$r,$r 0 0 1 -$r,-$r'
        'v-${b.h - 2 * r}a$r,$r 0 0 1 $r,-${r}z';
    paths.writeln(
      '        <path android:fillColor="${hex(b.tick ? tick : bar)}" '
      'android:pathData="$data" />',
    );
  }
  return '''
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group
        android:scaleX="0.72"
        android:scaleY="0.72"
        android:translateX="18"
        android:translateY="18">
$paths    </group>
</vector>
''';
}

/// Writes an opaque RGB file, or RGBA when [cornerRadius] cuts the corners.
void writePng(String path, int size, Palette palette, {double? cornerRadius}) {
  final scale = size / 100;
  final channels = cornerRadius == null ? 3 : 4;
  final raw = BytesBuilder(copy: false);
  for (var py = 0; py < size; py++) {
    final row = Uint8List(1 + size * channels);
    for (var px = 0; px < size; px++) {
      final x = (px + 0.5) / scale;
      final y = (py + 0.5) / scale;
      var color = palette.background;
      for (final b in mark) {
        final cover = coverage(x, y, b.x, b.y, b.w, b.h, b.r, scale);
        if (cover > 0) {
          color = mix(color, b.tick ? palette.tick : palette.bar, cover);
        }
      }
      final i = 1 + px * channels;
      row[i] = color >> 16 & 0xFF;
      row[i + 1] = color >> 8 & 0xFF;
      row[i + 2] = color & 0xFF;
      if (cornerRadius != null) {
        final alpha = coverage(x, y, 0, 0, 100, 100, cornerRadius, scale);
        row[i + 3] = (alpha * 255).round();
      }
    }
    raw.add(row);
  }

  final header = ByteData(13)
    ..setUint32(0, size)
    ..setUint32(4, size)
    ..setUint8(8, 8)
    ..setUint8(9, channels == 3 ? 2 : 6);
  final png = BytesBuilder()
    ..add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..add(chunk('IHDR', header.buffer.asUint8List()))
    ..add(chunk('IDAT', ZLibCodec(level: 9).encode(raw.takeBytes())))
    ..add(chunk('IEND', const []));
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(png.takeBytes());
}

/// How much of the pixel at ([x], [y]) a rounded rectangle covers, 0 to 1.
double coverage(
  double x,
  double y,
  double left,
  double top,
  double w,
  double h,
  double r,
  double scale,
) {
  final dx = (x - left - w / 2).abs() - (w / 2 - r);
  final dy = (y - top - h / 2).abs() - (h / 2 - r);
  final outside = math.sqrt(
    math.pow(math.max(dx, 0), 2) + math.pow(math.max(dy, 0), 2),
  );
  final distance = outside + math.min(math.max(dx, dy), 0) - r;
  return (0.5 - distance * scale).clamp(0, 1).toDouble();
}

int mix(int from, int to, double t) {
  int channel(int shift) {
    final a = from >> shift & 0xFF;
    final b = to >> shift & 0xFF;
    return (a + (b - a) * t).round() << shift;
  }

  return channel(16) | channel(8) | channel(0);
}

List<int> chunk(String type, List<int> data) {
  final body = [...ascii.encode(type), ...data];
  final length = ByteData(4)..setUint32(0, data.length);
  final crc = ByteData(4)..setUint32(0, crc32(body));
  return [...length.buffer.asUint8List(), ...body, ...crc.buffer.asUint8List()];
}

int crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
