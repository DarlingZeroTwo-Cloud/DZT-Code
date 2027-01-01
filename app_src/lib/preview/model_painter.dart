import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'model_loader.dart';

/// 纯 Dart 软件光栅化 3D 渲染器（支持旋转、缩放、着色、叠色、线框）。
class ModelPainter extends CustomPainter {
  final LoadedModel model;
  final double yawRad;
  final double pitchRad;
  final double zoom;
  final Color? tint;
  final bool wireframe;
  final Color wireframeColor;

  ModelPainter({
    required this.model,
    required this.yawRad,
    required this.pitchRad,
    required this.zoom,
    this.tint,
    this.wireframe = false,
    this.wireframeColor = const Color(0x99C8D6E5),
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final n = model.vertexCount;
    if (n == 0 || model.indices.isEmpty) return;

    final cy = math.cos(yawRad), sy = math.sin(yawRad);
    final cp = math.cos(pitchRad), sp = math.sin(pitchRad);

    final rotated = Float32List(n * 3);
    final projected = Float32List(n * 2);
    final cx = size.width / 2;
    final cyScreen = size.height / 2;
    // 0.30：模型已归一化到 [-1,1]，考虑透视放大（factor≈1.33）后仍留边距，避免默认视角出界
    final fit = math.min(size.width, size.height) * 0.30 * zoom;
    const cam = 3.6;

    for (var i = 0; i < n; i++) {
      final x = model.positions[i * 3];
      final y = model.positions[i * 3 + 1];
      final z = model.positions[i * 3 + 2];
      final x1 = x * cy + z * sy;
      final z1 = -x * sy + z * cy;
      final y1 = y * cp - z1 * sp;
      final z2 = y * sp + z1 * cp;
      rotated[i * 3] = x1;
      rotated[i * 3 + 1] = y1;
      rotated[i * 3 + 2] = z2;
      final factor = cam / (cam - z2 * 0.9);
      projected[i * 2] = cx + x1 * factor * fit;
      projected[i * 2 + 1] = cyScreen - y1 * factor * fit;
    }

    final faceCount = model.indices.length ~/ 3;
    final faceZ = Float64List(faceCount);
    for (var f = 0; f < faceCount; f++) {
      final a = model.indices[f * 3];
      final b = model.indices[f * 3 + 1];
      final c = model.indices[f * 3 + 2];
      faceZ[f] = (rotated[a * 3 + 2] + rotated[b * 3 + 2] + rotated[c * 3 + 2]) / 3.0;
    }
    final order = List<int>.generate(faceCount, (i) => i);
    order.sort((a, b) => faceZ[a].compareTo(faceZ[b]));

    const lx = 0.36, ly = 0.52, lz = 0.77; // 光照方向（已大致归一化）

    if (wireframe) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = tint != null
            ? tint!.withAlpha(190)
            : wireframeColor;
      final path = Path();
      for (final f in order) {
        final a = model.indices[f * 3];
        final b = model.indices[f * 3 + 1];
        final c = model.indices[f * 3 + 2];
        path.moveTo(projected[a * 2], projected[a * 2 + 1]);
        path.lineTo(projected[b * 2], projected[b * 2 + 1]);
        path.lineTo(projected[c * 2], projected[c * 2 + 1]);
        path.close();
      }
      canvas.drawPath(path, paint);
      return;
    }

    final positions = Float32List(faceCount * 6);
    final colors = Int32List(faceCount * 3);

    for (var k = 0; k < faceCount; k++) {
      final f = order[k];
      final ia = model.indices[f * 3];
      final ib = model.indices[f * 3 + 1];
      final ic = model.indices[f * 3 + 2];

      final ax = rotated[ia * 3], ay = rotated[ia * 3 + 1], az = rotated[ia * 3 + 2];
      final bx = rotated[ib * 3], by = rotated[ib * 3 + 1], bz = rotated[ib * 3 + 2];
      final cxr = rotated[ic * 3], cyr = rotated[ic * 3 + 1], czr = rotated[ic * 3 + 2];
      final ux = bx - ax, uy = by - ay, uz = bz - az;
      final vx = cxr - ax, vy = cyr - ay, vz = czr - az;
      var nx = uy * vz - uz * vy;
      var ny = uz * vx - ux * vz;
      var nz = ux * vy - uy * vx;
      final len = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (len > 1e-8) {
        nx /= len;
        ny /= len;
        nz /= len;
      }
      var dot = nx * lx + ny * ly + nz * lz;
      if (dot < 0) dot = -dot * 0.45;
      final brightness = (0.42 + 0.62 * dot).clamp(0.28, 1.25);

      final base = model.colors[ia];
      var r = ((base >> 16) & 0xFF).toDouble();
      var g = ((base >> 8) & 0xFF).toDouble();
      var b = (base & 0xFF).toDouble();
      if (tint != null) {
        r = r + (tint!.red - r) * 0.55;
        g = g + (tint!.green - g) * 0.55;
        b = b + (tint!.blue - b) * 0.55;
      }
      final rr = (r * brightness).clamp(0, 255).round();
      final gg = (g * brightness).clamp(0, 255).round();
      final bb = (b * brightness).clamp(0, 255).round();
      final colorInt = 0xFF000000 | (rr << 16) | (gg << 8) | bb;

      final p = k * 6;
      positions[p] = projected[ia * 2];
      positions[p + 1] = projected[ia * 2 + 1];
      positions[p + 2] = projected[ib * 2];
      positions[p + 3] = projected[ib * 2 + 1];
      positions[p + 4] = projected[ic * 2];
      positions[p + 5] = projected[ic * 2 + 1];
      colors[k * 3] = colorInt;
      colors[k * 3 + 1] = colorInt;
      colors[k * 3 + 2] = colorInt;
    }

    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      colors: colors,
    );
    final paint = Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.low;
    canvas.drawVertices(vertices, BlendMode.srcOver, paint);
    vertices.dispose();
  }

  @override
  bool shouldRepaint(covariant ModelPainter oldDelegate) {
    return oldDelegate.model != model ||
        oldDelegate.yawRad != yawRad ||
        oldDelegate.pitchRad != pitchRad ||
        oldDelegate.zoom != zoom ||
        oldDelegate.tint != tint ||
        oldDelegate.wireframe != wireframe ||
        oldDelegate.wireframeColor != wireframeColor;
  }
}
