import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Generates 1024x1024 PNG app icons (teal ring on white + monochrome ring).
void main() {
  Directory('assets/icon').createSync(recursive: true);

  final standard = _renderRingPng(
    size: 1024,
    bgR: 255,
    bgG: 255,
    bgB: 255,
    bgA: 255,
    fgR: 0x00,
    fgG: 0x79,
    fgB: 0x6B,
  );
  File('assets/icon/app_icon.png').writeAsBytesSync(standard);

  final monochrome = _renderRingPng(
    size: 1024,
    bgR: 0,
    bgG: 0,
    bgB: 0,
    bgA: 0,
    fgR: 255,
    fgG: 255,
    fgB: 255,
  );
  File('assets/icon/app_icon_monochrome.png').writeAsBytesSync(monochrome);

  stdout.writeln('Generated assets/icon/app_icon.png and app_icon_monochrome.png');
}

Uint8List _renderRingPng({
  required int size,
  required int bgR,
  required int bgG,
  required int bgB,
  required int bgA,
  required int fgR,
  required int fgG,
  required int fgB,
}) {
  final raw = BytesBuilder(copy: false);
  final center = size / 2.0;
  final outerR = size * 0.34;
  final innerR = size * 0.22;

  for (var y = 0; y < size; y++) {
    raw.addByte(0); // filter type 0 (None)
    final row = Uint8List(size * 4);
    final dy = y + 0.5 - center;
    for (var x = 0; x < size; x++) {
      final dx = x + 0.5 - center;
      final dist = math.sqrt(dx * dx + dy * dy);
      double coverage = 0.0;
      if (dist >= innerR - 1.0 && dist <= outerR + 1.0) {
        final outerCov = (outerR + 0.5 - dist).clamp(0.0, 1.0);
        final innerCov = (dist - (innerR - 0.5)).clamp(0.0, 1.0);
        coverage = math.min(outerCov, innerCov);
      }

      final offset = x * 4;
      if (bgA == 0) {
        row[offset] = fgR;
        row[offset + 1] = fgG;
        row[offset + 2] = fgB;
        row[offset + 3] = (coverage * 255).round();
      } else {
        row[offset] = (bgR + (fgR - bgR) * coverage).round();
        row[offset + 1] = (bgG + (fgG - bgG) * coverage).round();
        row[offset + 2] = (bgB + (fgB - bgB) * coverage).round();
        row[offset + 3] = 255;
      }
    }
    raw.add(row);
  }

  return _encodePng(size, size, raw.takeBytes());
}

Uint8List _encodePng(int width, int height, Uint8List scanlines) {
  final out = BytesBuilder(copy: false);
  out.add([137, 80, 78, 71, 13, 10, 26, 10]); // PNG signature

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 6) // RGBA
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  _writeChunk(out, 'IHDR', ihdr.buffer.asUint8List());

  final compressed = zlib.encode(scanlines);
  _writeChunk(out, 'IDAT', Uint8List.fromList(compressed));
  _writeChunk(out, 'IEND', Uint8List(0));
  return out.takeBytes();
}

void _writeChunk(BytesBuilder out, String type, Uint8List data) {
  final len = ByteData(4)..setUint32(0, data.length);
  out.add(len.buffer.asUint8List());
  final typeBytes = type.codeUnits;
  out.add(typeBytes);
  out.add(data);

  final crcInput = Uint8List(4 + data.length)
    ..setRange(0, 4, typeBytes)
    ..setRange(4, 4 + data.length, data);
  final crc = ByteData(4)..setUint32(0, _crc32(crcInput));
  out.add(crc.buffer.asUint8List());
}

int _crc32(Uint8List bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      final mask = -(crc & 1);
      crc = (crc >>> 1) ^ (0xEDB88320 & mask);
    }
  }
  return crc ^ 0xFFFFFFFF;
}
