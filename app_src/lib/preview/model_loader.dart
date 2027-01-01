import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// 解析后的可渲染网格（已归一化：居中且半径约为 1）。
class LoadedModel {
  final String name;
  final String sourceLabel;
  final Float32List positions; // x,y,z 顶点（归一化）
  final Int32List colors; // 每个顶点的 ARGB 颜色
  final Uint32List indices; // 三角形索引
  final int vertexCount;

  LoadedModel({
    required this.name,
    required this.sourceLabel,
    required this.positions,
    required this.colors,
    required this.indices,
    required this.vertexCount,
  });

  int get triangleCount => indices.length ~/ 3;
}

class ModelParseException implements Exception {
  final String message;
  ModelParseException(this.message);
  @override
  String toString() => message;
}

class ModelLoader {
  static Future<LoadedModel> load(String spec) async {
    final s = spec.trim();
    if (s.isEmpty || s == 'builtin:robot') return _builtinRobot();
    if (s == 'builtin:cube') return _builtinCube();
    if (s == 'builtin:sphere') return _builtinSphere();
    final f = File(s);
    if (!await f.exists()) {
      throw ModelParseException('模型文件不存在：$s');
    }
    final bytes = await f.readAsBytes();
    final lower = s.toLowerCase();
    final name = s.split(Platform.pathSeparator).last;
    if (lower.endsWith('.gltf')) {
      return _parseGltfJson(utf8.decode(bytes, allowMalformed: true), s, name, f.parent);
    }
    if (lower.endsWith('.vrm') ||
        lower.endsWith('.glb') ||
        bytes.length >= 4 && bytes[0] == 0x67 && bytes[1] == 0x6C && bytes[2] == 0x54 && bytes[3] == 0x46) {
      return _parseGlb(bytes, name, s);
    }
    throw ModelParseException('暂支持的模型格式：.vrm / .glb / .gltf');
  }

  // ---------------- 内置模型 ----------------
  static LoadedModel _fromBuilder(_MeshBuilder b, String name) {
    b.normalize();
    return LoadedModel(
      name: name,
      sourceLabel: '内置模型',
      positions: Float32List.fromList(b.positions),
      colors: Int32List.fromList(b.colors),
      indices: Uint32List.fromList(b.indices),
      vertexCount: b.vertexCount,
    );
  }

  static LoadedModel _builtinCube() {
    final b = _MeshBuilder();
    b.addBox(const _V(0, 0, 0), const _V(1.35, 1.35, 1.35), 0xFF4FC3F7);
    return _fromBuilder(b, '内置立方体');
  }

  static LoadedModel _builtinSphere() {
    final b = _MeshBuilder();
    const rings = 16;
    const slices = 28;
    for (var r = 0; r <= rings; r++) {
      final phi = math.pi * r / rings;
      final y = math.cos(phi);
      final rad = math.sin(phi);
      for (var s = 0; s <= slices; s++) {
        final theta = 2 * math.pi * s / slices;
        final x = rad * math.cos(theta);
        final z = rad * math.sin(theta);
        b.addVertex(x, y, z, 0xFF8B5CF6);
      }
    }
    final row = slices + 1;
    for (var r = 0; r < rings; r++) {
      for (var s = 0; s < slices; s++) {
        final a = r * row + s;
        final b1 = a + 1;
        final c = a + row;
        final d = c + 1;
        b.addTriangleIndexed(a, c, b1);
        b.addTriangleIndexed(b1, c, d);
      }
    }
    return _fromBuilder(b, '内置球体');
  }

  static LoadedModel _builtinRobot() {
    final b = _MeshBuilder();
    const body = 0xFF4FC3F7;
    const bodyDark = 0xFF1E88E5;
    const head = 0xFFE6EDF3;
    const limb = 0xFF7DD3FC;
    const leg = 0xFF8A99AD;
    const dark = 0xFF475569;
    const glow = 0xFF7DF9FF;
    // 头
    b.addBox(const _V(0, 1.52, 0), const _V(0.86, 0.66, 0.76), head);
    // 眼睛
    b.addBox(const _V(-0.2, 1.56, 0.39), const _V(0.17, 0.17, 0.06), glow);
    b.addBox(const _V(0.2, 1.56, 0.39), const _V(0.17, 0.17, 0.06), glow);
    // 天线
    b.addBox(const _V(0, 1.95, 0), const _V(0.06, 0.24, 0.06), dark);
    b.addBox(const _V(0, 2.1, 0), const _V(0.14, 0.1, 0.14), glow);
    // 脖子
    b.addBox(const _V(0, 1.15, 0), const _V(0.34, 0.16, 0.34), dark);
    // 躯干
    b.addBox(const _V(0, 0.68, 0), const _V(0.95, 0.92, 0.56), body);
    // 胸口核心
    b.addBox(const _V(0, 0.78, 0.3), const _V(0.34, 0.34, 0.06), glow);
    // 肩
    b.addBox(const _V(-0.62, 1.03, 0), const _V(0.28, 0.26, 0.36), bodyDark);
    b.addBox(const _V(0.62, 1.03, 0), const _V(0.28, 0.26, 0.36), bodyDark);
    // 手臂
    b.addBox(const _V(-0.68, 0.72, 0), const _V(0.24, 0.62, 0.28), limb);
    b.addBox(const _V(0.68, 0.72, 0), const _V(0.24, 0.62, 0.28), limb);
    // 前臂
    b.addBox(const _V(-0.68, 0.28, 0.04), const _V(0.22, 0.42, 0.26), bodyDark);
    b.addBox(const _V(0.68, 0.28, 0.04), const _V(0.22, 0.42, 0.26), bodyDark);
    // 腿
    b.addBox(const _V(-0.26, -0.33, 0), const _V(0.34, 0.88, 0.42), leg);
    b.addBox(const _V(0.26, -0.33, 0), const _V(0.34, 0.88, 0.42), leg);
    // 脚
    b.addBox(const _V(-0.26, -0.85, 0.09), const _V(0.4, 0.2, 0.56), dark);
    b.addBox(const _V(0.26, -0.85, 0.09), const _V(0.4, 0.2, 0.56), dark);
    return _fromBuilder(b, '内置机器人');
  }

  // ---------------- GLB / VRM ----------------
  static LoadedModel _parseGlb(Uint8List bytes, String name, String source) {
    if (bytes.length < 20) throw ModelParseException('GLB 文件过短');
    final data = ByteData.sublistView(bytes);
    final magic = data.getUint32(0, Endian.little);
    if (magic != 0x46546C67) {
      throw ModelParseException('不是有效的 GLB/VRM 文件（缺少 glTF 魔数）');
    }
    final version = data.getUint32(4, Endian.little);
    if (version != 2) throw ModelParseException('仅支持 glTF 2.0 的 GLB/VRM（当前版本 $version）');
    final total = math.min(data.getUint32(8, Endian.little), bytes.length);
    var offset = 12;
    String? jsonText;
    Uint8List? bin;
    while (offset + 8 <= total) {
      final len = data.getUint32(offset, Endian.little);
      final type = data.getUint32(offset + 4, Endian.little);
      final start = offset + 8;
      final end = math.min(start + len, bytes.length);
      if (start > end) break;
      if (type == 0x4E4F534A) {
        jsonText = utf8.decode(bytes.sublist(start, end), allowMalformed: true);
      } else if (type == 0x004E4942) {
        bin = bytes.sublist(start, end);
      }
      offset = start + len;
      offset = (offset + 3) & ~3;
    }
    if (jsonText == null) throw ModelParseException('GLB 中缺少 JSON 数据块');
    return _parseGltfDoc(jsonDecode(jsonText), bin, name, source, null);
  }

  static LoadedModel _parseGltfJson(String text, String source, String name, Directory dir) {
    Map<String, dynamic> doc;
    try {
      doc = jsonDecode(text) as Map<String, dynamic>;
    } catch (e) {
      throw ModelParseException('glTF JSON 解析失败：$e');
    }
    return _parseGltfDoc(doc, null, name, source, dir);
  }

  static Uint8List? _bufferBytes(
      Map<String, dynamic> doc, int index, Uint8List? bin, Directory? dir) {
    final buffers = doc['buffers'];
    if (buffers is! List || index < 0 || index >= buffers.length) return null;
    final b = buffers[index];
    if (b is! Map) return null;
    final uri = b['uri'];
    if (uri == null) return bin;
    if (uri is String) {
      if (uri.startsWith('data:')) {
        final comma = uri.indexOf(',');
        if (comma < 0) return null;
        try {
          return base64Decode(uri.substring(comma + 1));
        } catch (_) {
          return null;
        }
      }
      if (dir != null) {
        try {
          final f = File('${dir.path}${Platform.pathSeparator}$uri');
          if (f.existsSync()) return f.readAsBytesSync();
        } catch (_) {}
      }
    }
    return null;
  }

  static LoadedModel _parseGltfDoc(
    Map<String, dynamic> doc,
    Uint8List? glbBin,
    String name,
    String source,
    Directory? dir,
  ) {
    final nodes = (doc['nodes'] is List) ? doc['nodes'] as List : const [];
    final meshes = (doc['meshes'] is List) ? doc['meshes'] as List : const [];
    final accessors = (doc['accessors'] is List) ? doc['accessors'] as List : const [];
    final views = (doc['bufferViews'] is List) ? doc['bufferViews'] as List : const [];
    final materials = (doc['materials'] is List) ? doc['materials'] as List : const [];
    final buffers = <Uint8List?>[];
    final bufferList = (doc['buffers'] is List) ? doc['buffers'] as List : const [];
    for (var i = 0; i < bufferList.length; i++) {
      buffers.add(_bufferBytes(doc, i, glbBin, dir));
    }

    final result = _MeshBuilder();

    List<int> rootNodes = [];
    final scenes = doc['scenes'];
    if (scenes is List && scenes.isNotEmpty) {
      final sceneIdx = (doc['scene'] is int) ? doc['scene'] as int : 0;
      final scene = scenes[sceneIdx.clamp(0, scenes.length - 1)];
      if (scene is Map && scene['nodes'] is List) {
        rootNodes = (scene['nodes'] as List).map((e) => e as int).toList();
      }
    }
    if (rootNodes.isEmpty) {
      final childrenSet = <int>{};
      for (final n in nodes) {
        if (n is Map && n['children'] is List) {
          for (final c in n['children'] as List) {
            if (c is int) childrenSet.add(c);
          }
        }
      }
      for (var i = 0; i < nodes.length; i++) {
        if (!childrenSet.contains(i)) rootNodes.add(i);
      }
    }

    final visited = <int>{};
    void walk(int nodeIndex, List<double> parentMatrix) {
      if (nodeIndex < 0 || nodeIndex >= nodes.length) return;
      if (!visited.add(nodeIndex)) return;
      final node = nodes[nodeIndex];
      if (node is! Map) return;
      final local = _nodeLocalMatrix(node);
      final world = _matMul(parentMatrix, local);
      if (node['mesh'] is int) {
        final meshIndex = node['mesh'] as int;
        if (meshIndex >= 0 && meshIndex < meshes.length) {
          final mesh = meshes[meshIndex];
          if (mesh is Map && mesh['primitives'] is List) {
            for (final prim in mesh['primitives'] as List) {
              if (prim is Map) {
                _addPrimitive(result, doc, prim, world, accessors, views, materials, buffers);
              }
            }
          }
        }
      }
      if (node['children'] is List) {
        for (final c in node['children'] as List) {
          if (c is int) walk(c, world);
        }
      }
    }

    for (final r in rootNodes) {
      walk(r, _identity());
    }
    if (result.positions.isEmpty) {
      throw ModelParseException('模型中没有可渲染的三角网格（可能是纯骨骼/动画文件）');
    }
    result.normalize();
    final body = LoadedModel(
      name: name,
      sourceLabel: source,
      positions: Float32List.fromList(result.positions),
      colors: Int32List.fromList(result.colors),
      indices: Uint32List.fromList(result.indices),
      vertexCount: result.vertexCount,
    );
    return body;
  }

  static void _addPrimitive(
    _MeshBuilder out,
    Map<String, dynamic> doc,
    Map prim,
    List<double> world,
    List accessors,
    List views,
    List materials,
    List<Uint8List?> buffers,
  ) {
    final mode = (prim['mode'] is int) ? prim['mode'] as int : 4;
    if (mode != 4) return; // 仅三角形
    final attrs = prim['attributes'];
    if (attrs is! Map || attrs['POSITION'] is! int) return;
    final posIdx = attrs['POSITION'] as int;
    final positions = _readAccessorFloats(doc, accessors, views, buffers, posIdx);
    if (positions == null || positions.length < 3) return;
    final vertexCount = positions.length ~/ 3;

    // 颜色
    var materialColor = 0xFFB8C4D6;
    if (prim['material'] is int) {
      final mi = prim['material'] as int;
      if (mi >= 0 && mi < materials.length && materials[mi] is Map) {
        final mat = materials[mi] as Map;
        final pbr = mat['pbrMetallicRoughness'];
        if (pbr is Map && pbr['baseColorFactor'] is List) {
          final f = pbr['baseColorFactor'] as List;
          if (f.length >= 3) {
            final r = _clampByte((f[0] as num).toDouble() * 255);
            final g = _clampByte((f[1] as num).toDouble() * 255);
            final b = _clampByte((f[2] as num).toDouble() * 255);
            final a = f.length >= 4 ? _clampByte((f[3] as num).toDouble() * 255) : 255;
            materialColor = (a << 24) | (r << 16) | (g << 8) | b;
          }
        }
      }
    }

    var vertexColors = <int>[];
    if (attrs['COLOR_0'] is int) {
      final colorsRaw = _readAccessorFloats(doc, accessors, views, buffers, attrs['COLOR_0'] as int);
      if (colorsRaw != null) {
        var comps = 3;
        final acc = accessors[attrs['COLOR_0'] as int];
        if (acc is Map && acc['type'] == 'VEC4') comps = 4;
        if (colorsRaw.length >= vertexCount * comps) {
          for (var i = 0; i < vertexCount; i++) {
            var r = colorsRaw[i * comps];
            var g = colorsRaw[i * comps + 1];
            var b = colorsRaw[i * comps + 2];
            // COLOR_0 可能是 0~1 浮点，也可能是归一化整数
            if (r > 1.0 || g > 1.0 || b > 1.0) {
              r /= 255.0;
              g /= 255.0;
              b /= 255.0;
            }
            final br = ((materialColor >> 16) & 0xFF) / 255.0;
            final bg = ((materialColor >> 8) & 0xFF) / 255.0;
            final bb = (materialColor & 0xFF) / 255.0;
            final rr = _clampByte(r * br * 255);
            final gg = _clampByte(g * bg * 255);
            final bbb = _clampByte(b * bb * 255);
            vertexColors.add(0xFF000000 | (rr << 16) | (gg << 8) | bbb);
          }
        }
      }
    }
    if (vertexColors.isEmpty) {
      vertexColors = List<int>.filled(vertexCount, materialColor);
    }

    // 索引
    List<int> indices;
    if (prim['indices'] is int) {
      indices = _readAccessorIndices(doc, accessors, views, buffers, prim['indices'] as int) ?? [];
      if (indices.isEmpty) {
        indices = List<int>.generate(vertexCount, (i) => i);
      }
    } else {
      indices = List<int>.generate(vertexCount, (i) => i);
    }

    final base = out.vertexCount;
    for (var i = 0; i < vertexCount; i++) {
      final x = positions[i * 3];
      final y = positions[i * 3 + 1];
      final z = positions[i * 3 + 2];
      final tx = world[0] * x + world[4] * y + world[8] * z + world[12];
      final ty = world[1] * x + world[5] * y + world[9] * z + world[13];
      final tz = world[2] * x + world[6] * y + world[10] * z + world[14];
      final tw = world[3] * x + world[7] * y + world[11] * z + world[15];
      final inv = (tw != 0 && (tw - 1).abs() > 1e-6) ? 1.0 / tw : 1.0;
      out.addVertex(tx * inv, ty * inv, tz * inv, vertexColors[i]);
    }
    for (var i = 0; i + 2 < indices.length; i += 3) {
      final a = indices[i];
      final b = indices[i + 1];
      final c = indices[i + 2];
      if (a < vertexCount && b < vertexCount && c < vertexCount) {
        out.addTriangleIndexed(base + a, base + b, base + c);
      }
    }
  }

  // ---------------- Accessor 读取 ----------------
  static int? _viewId(Map<String, dynamic> doc, int accessorIndex, List accessors) {
    if (accessorIndex < 0 || accessorIndex >= accessors.length) return null;
    final acc = accessors[accessorIndex];
    if (acc is! Map) return null;
    final bv = acc['bufferView'];
    if (bv is! int) return null;
    return bv;
  }

  static Uint8List? _getBytes(List views, List<Uint8List?> buffers, int viewIndex) {
    if (viewIndex < 0 || viewIndex >= views.length) return null;
    final v = views[viewIndex];
    if (v is! Map) return null;
    final bufferIdx = v['buffer'] is int ? v['buffer'] as int : 0;
    final buf = (bufferIdx >= 0 && bufferIdx < buffers.length) ? buffers[bufferIdx] : null;
    if (buf == null) return null;
    final start = (v['byteOffset'] is int) ? v['byteOffset'] as int : 0;
    final len = (v['byteLength'] is int) ? v['byteLength'] as int : (buf.length - start);
    final end = math.min(start + len, buf.length);
    if (start < 0 || start > end) return null;
    return Uint8List.sublistView(buf, start, end);
  }

  static Float32List? _readAccessorFloats(
    Map<String, dynamic> doc,
    List accessors,
    List views,
    List<Uint8List?> buffers,
    int accessorIndex,
  ) {
    if (accessorIndex < 0 || accessorIndex >= accessors.length) return null;
    final acc = accessors[accessorIndex];
    if (acc is! Map) return null;
    final count = (acc['count'] is int) ? acc['count'] as int : 0;
    final comps = _componentCount((acc['type'] ?? '').toString());
    final ct = (acc['componentType'] is int) ? acc['componentType'] as int : 0;
    final normalized = acc['normalized'] == true;
    final accOffset = (acc['byteOffset'] is int) ? acc['byteOffset'] as int : 0;
    final viewIdx = acc['bufferView'];
    if (viewIdx is! int) return null;
    final bytes = _getBytes(views, buffers, viewIdx);
    if (bytes == null) return null;
    final view = views[viewIdx] as Map;
    final strideRaw = view['byteStride'];
    final elemSize = _componentSize(ct) * comps;
    final stride = (strideRaw is int && strideRaw > 0) ? strideRaw : elemSize;
    if (count <= 0 || comps <= 0) return null;
    final out = Float32List(count * comps);
    final bd = ByteData.sublistView(bytes);
    for (var i = 0; i < count; i++) {
      final base = accOffset + i * stride;
      for (var c = 0; c < comps; c++) {
        final off = base + c * _componentSize(ct);
        if (off + _componentSize(ct) > bytes.length) return null;
        double v = 0;
        switch (ct) {
          case 5126:
            v = bd.getFloat32(off, Endian.little);
            break;
          case 5123:
            v = bd.getUint16(off, Endian.little).toDouble();
            if (normalized) v /= 65535.0;
            break;
          case 5121:
            v = bd.getUint8(off).toDouble();
            if (normalized) v /= 255.0;
            break;
          case 5125:
            v = bd.getUint32(off, Endian.little).toDouble();
            break;
          case 5120:
            v = bd.getInt8(off).toDouble();
            if (normalized) v = math.max(v / 127.0, -1.0);
            break;
          case 5122:
            v = bd.getInt16(off, Endian.little).toDouble();
            if (normalized) v = math.max(v / 32767.0, -1.0);
            break;
          default:
            return null;
        }
        out[i * comps + c] = v;
      }
    }
    return out;
  }

  static List<int>? _readAccessorIndices(
    Map<String, dynamic> doc,
    List accessors,
    List views,
    List<Uint8List?> buffers,
    int accessorIndex,
  ) {
    if (accessorIndex < 0 || accessorIndex >= accessors.length) return null;
    final acc = accessors[accessorIndex];
    if (acc is! Map) return null;
    final count = (acc['count'] is int) ? acc['count'] as int : 0;
    final ct = (acc['componentType'] is int) ? acc['componentType'] as int : 5123;
    final accOffset = (acc['byteOffset'] is int) ? acc['byteOffset'] as int : 0;
    final viewIdx = acc['bufferView'];
    if (viewIdx is! int) return null;
    final bytes = _getBytes(views, buffers, viewIdx);
    if (bytes == null) return null;
    final bd = ByteData.sublistView(bytes);
    final size = _componentSize(ct);
    final out = <int>[];
    for (var i = 0; i < count; i++) {
      final off = accOffset + i * size;
      if (off + size > bytes.length) break;
      if (ct == 5121) {
        out.add(bd.getUint8(off));
      } else if (ct == 5123) {
        out.add(bd.getUint16(off, Endian.little));
      } else if (ct == 5125) {
        out.add(bd.getUint32(off, Endian.little));
      } else {
        break;
      }
    }
    return out;
  }

  static int _componentCount(String type) {
    switch (type) {
      case 'SCALAR':
        return 1;
      case 'VEC2':
        return 2;
      case 'VEC3':
        return 3;
      case 'VEC4':
        return 4;
      case 'MAT2':
        return 4;
      case 'MAT3':
        return 9;
      case 'MAT4':
        return 16;
      default:
        return 0;
    }
  }

  static int _componentSize(int ct) {
    switch (ct) {
      case 5120:
      case 5121:
        return 1;
      case 5122:
      case 5123:
        return 2;
      case 5125:
      case 5126:
        return 4;
      default:
        return 0;
    }
  }

  static int _clampByte(double v) => v.clamp(0, 255).round();

  // ---------------- 矩阵 ----------------
  static List<double> _identity() => [
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1,
      ];

  static List<double> _matMul(List<double> a, List<double> b) {
    final out = List<double>.filled(16, 0);
    for (var col = 0; col < 4; col++) {
      for (var row = 0; row < 4; row++) {
        var sum = 0.0;
        for (var k = 0; k < 4; k++) {
          sum += a[k * 4 + row] * b[col * 4 + k];
        }
        out[col * 4 + row] = sum;
      }
    }
    return out;
  }

  static List<double> _nodeLocalMatrix(Map node) {
    final m = node['matrix'];
    if (m is List && m.length == 16) {
      return m.map((e) => (e as num).toDouble()).toList();
    }
    final tx = (node['translation'] is List && (node['translation'] as List).length >= 3)
        ? (node['translation'] as List).map((e) => (e as num).toDouble()).toList()
        : [0.0, 0.0, 0.0];
    final sx = (node['scale'] is List && (node['scale'] as List).length >= 3)
        ? (node['scale'] as List).map((e) => (e as num).toDouble()).toList()
        : [1.0, 1.0, 1.0];
    var qx = 0.0, qy = 0.0, qz = 0.0, qw = 1.0;
    if (node['rotation'] is List && (node['rotation'] as List).length >= 4) {
      final r = node['rotation'] as List;
      qx = (r[0] as num).toDouble();
      qy = (r[1] as num).toDouble();
      qz = (r[2] as num).toDouble();
      qw = (r[3] as num).toDouble();
    }
    final x2 = qx + qx, y2 = qy + qy, z2 = qz + qz;
    final xx = qx * x2, xy = qx * y2, xz = qx * z2;
    final yy = qy * y2, yz = qy * z2, zz = qz * z2;
    final wx = qw * x2, wy = qw * y2, wz = qw * z2;
    final r00 = 1 - (yy + zz);
    final r01 = xy - wz;
    final r02 = xz + wy;
    final r10 = xy + wz;
    final r11 = 1 - (xx + zz);
    final r12 = yz - wx;
    final r20 = xz - wy;
    final r21 = yz + wx;
    final r22 = 1 - (xx + yy);
    // column-major
    return [
      r00 * sx[0], r10 * sx[0], r20 * sx[0], 0,
      r01 * sx[1], r11 * sx[1], r21 * sx[1], 0,
      r02 * sx[2], r12 * sx[2], r22 * sx[2], 0,
      tx[0], tx[1], tx[2], 1,
    ];
  }
}

class _V {
  final double x, y, z;
  const _V(this.x, this.y, this.z);
}

class _MeshBuilder {
  final List<double> positions = [];
  final List<int> colors = [];
  final List<int> indices = [];

  int get vertexCount => colors.length;

  int addVertex(double x, double y, double z, int color) {
    positions.addAll([x, y, z]);
    colors.add(color);
    return vertexCount - 1;
  }

  void addTriangleIndexed(int a, int b, int c) {
    indices.addAll([a, b, c]);
  }

  void addBox(_V center, _V size, int color) {
    final hx = size.x / 2, hy = size.y / 2, hz = size.z / 2;
    final corners = <_V>[
      _V(center.x - hx, center.y - hy, center.z - hz), // 0
      _V(center.x + hx, center.y - hy, center.z - hz), // 1
      _V(center.x + hx, center.y + hy, center.z - hz), // 2
      _V(center.x - hx, center.y + hy, center.z - hz), // 3
      _V(center.x - hx, center.y - hy, center.z + hz), // 4
      _V(center.x + hx, center.y - hy, center.z + hz), // 5
      _V(center.x + hx, center.y + hy, center.z + hz), // 6
      _V(center.x - hx, center.y + hy, center.z + hz), // 7
    ];
    // 六个面使用独立顶点，便于逐面明暗
    const faces = [
      [4, 5, 6, 7], // 前
      [1, 0, 3, 2], // 后
      [5, 1, 2, 6], // 右
      [0, 4, 7, 3], // 左
      [7, 6, 2, 3], // 上
      [0, 1, 5, 4], // 下
    ];
    for (final f in faces) {
      final base = vertexCount;
      for (final idx in f) {
        final c = corners[idx];
        addVertex(c.x, c.y, c.z, color);
      }
      addTriangleIndexed(base, base + 1, base + 2);
      addTriangleIndexed(base, base + 2, base + 3);
    }
  }

  void normalize() {
    if (positions.isEmpty) return;
    var minX = double.infinity, minY = double.infinity, minZ = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity, maxZ = -double.infinity;
    for (var i = 0; i < positions.length; i += 3) {
      final x = positions[i], y = positions[i + 1], z = positions[i + 2];
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (z < minZ) minZ = z;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
      if (z > maxZ) maxZ = z;
    }
    final cx = (minX + maxX) / 2;
    final cy = (minY + maxY) / 2;
    final cz = (minZ + maxZ) / 2;
    final dx = maxX - minX;
    final dy = maxY - minY;
    final dz = maxZ - minZ;
    var radius = math.max(dx, math.max(dy, dz)) / 2;
    if (radius <= 1e-6) radius = 1;
    for (var i = 0; i < positions.length; i += 3) {
      positions[i] = (positions[i] - cx) / radius;
      positions[i + 1] = (positions[i + 1] - cy) / radius;
      positions[i + 2] = (positions[i + 2] - cz) / radius;
    }
  }
}
