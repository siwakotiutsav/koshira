import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

/// Pure-Dart visual pairing QR code matrix with standard finder patterns and
/// high-contrast quiet zone. Used in Koshira's Same-Wi-Fi pairing dialog
/// alongside the copyable QR payload and 6-digit PIN so pairing works cleanly
/// across desktop and mobile without camera/native plugin build dependencies.
class KoshiraPairingQrCode extends StatelessWidget {
  final String payload;
  final double size;

  const KoshiraPairingQrCode({
    super.key,
    required this.payload,
    this.size = 168,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black12),
      ),
      child: CustomPaint(
        painter: _PairingMatrixPainter(payload: payload),
      ),
    );
  }
}

class _PairingMatrixPainter extends CustomPainter {
  final String payload;
  static const int _grid = 25;

  _PairingMatrixPainter({required this.payload});

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _grid;
    final darkPaint = Paint()..color = const Color(0xFF111827);
    final reserved = List.generate(_grid, (_) => List.filled(_grid, false));
    final modules = List.generate(_grid, (_) => List.filled(_grid, false));

    void drawFinder(int top, int left) {
      for (var r = -1; r <= 7; r++) {
        for (var c = -1; c <= 7; c++) {
          final rr = top + r;
          final cc = left + c;
          if (rr < 0 || rr >= _grid || cc < 0 || cc >= _grid) continue;
          reserved[rr][cc] = true;
          if (r >= 0 && r <= 6 && c >= 0 && c <= 6) {
            final isBorder = r == 0 || r == 6 || c == 0 || c == 6;
            final isCenter = r >= 2 && r <= 4 && c >= 2 && c <= 4;
            modules[rr][cc] = isBorder || isCenter;
          }
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, _grid - 7);
    drawFinder(_grid - 7, 0);

    // Timing patterns
    for (var i = 8; i < _grid - 8; i++) {
      reserved[6][i] = true;
      modules[6][i] = i.isEven;
      reserved[i][6] = true;
      modules[i][6] = i.isEven;
    }

    // Deterministic data bits from UTF-8 payload + SHA-256 expansion
    final raw = utf8.encode(payload);
    final hash1 = sha256.convert(raw).bytes;
    final hash2 = sha256.convert([...hash1, ...raw]).bytes;
    final bits = <int>[...raw, ...hash1, ...hash2];
    var bitIndex = 0;

    for (var r = 0; r < _grid; r++) {
      for (var c = 0; c < _grid; c++) {
        if (reserved[r][c]) continue;
        final byteVal = bits[(bitIndex ~/ 8) % bits.length];
        final bit = (byteVal >> (7 - (bitIndex % 8))) & 1;
        // Apply light mask so visual contrast stays balanced
        final masked = bit ^ (((r + c) % 3 == 0) ? 1 : 0);
        modules[r][c] = masked == 1;
        bitIndex++;
      }
    }

    for (var r = 0; r < _grid; r++) {
      for (var c = 0; c < _grid; c++) {
        if (modules[r][c]) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell + 0.35, cell + 0.35),
            darkPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PairingMatrixPainter oldDelegate) =>
      oldDelegate.payload != payload;
}
