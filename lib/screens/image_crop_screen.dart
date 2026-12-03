import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum _CropAspectPreset {
  free('Free', null),
  square('1:1', 1.0),
  fourThree('4:3', 4 / 3),
  sixteenNine('16:9', 16 / 9);

  final String label;
  final double? ratio;

  const _CropAspectPreset(this.label, this.ratio);
}

enum _DragHandle {
  none,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  top,
  bottom,
  left,
  right,
  move,
}

class ImageTrimScreen extends StatefulWidget {
  final Uint8List imageBytes;
  final String fileName;

  const ImageTrimScreen({
    super.key,
    required this.imageBytes,
    required this.fileName,
  });

  /// Crops [sourceImage] using a normalized rectangle in [0..1] x [0..1]
  /// coordinates and encodes the cropped result as PNG bytes.
  static Future<Uint8List> cropUiImage({
    required ui.Image sourceImage,
    required Rect normalizedCrop,
    int maxDimension = 1280,
  }) async {
    final imgW = sourceImage.width.toDouble();
    final imgH = sourceImage.height.toDouble();

    final left = (normalizedCrop.left.clamp(0.0, 1.0) * imgW).floorToDouble();
    final top = (normalizedCrop.top.clamp(0.0, 1.0) * imgH).floorToDouble();
    final right =
        (normalizedCrop.right.clamp(0.0, 1.0) * imgW).ceilToDouble().clamp(
              left + 1,
              imgW,
            );
    final bottom =
        (normalizedCrop.bottom.clamp(0.0, 1.0) * imgH).ceilToDouble().clamp(
              top + 1,
              imgH,
            );

    final srcRect = Rect.fromLTRB(left, top, right, bottom);
    var dstW = srcRect.width;
    var dstH = srcRect.height;

    final maxSide = math.max(dstW, dstH);
    if (maxSide > maxDimension) {
      final scale = maxDimension / maxSide;
      dstW *= scale;
      dstH *= scale;
    }

    final targetWidth = math.max(1, dstW.round());
    final targetHeight = math.max(1, dstH.round());

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final dstRect = Rect.fromLTWH(
      0,
      0,
      targetWidth.toDouble(),
      targetHeight.toDouble(),
    );

    canvas.drawImageRect(
      sourceImage,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.high,
    );

    final picture = recorder.endRecording();
    final croppedImage = await picture.toImage(targetWidth, targetHeight);
    try {
      final byteData =
          await croppedImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Failed to encode trimmed image bytes.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      croppedImage.dispose();
    }
  }

  /// Computes a centered normalized crop rect matching [targetAspect] (w/h)
  /// inside an image with intrinsic pixel aspect ratio [imageAspect] (w/h).
  static Rect centeredAspectRect({
    required double imageAspect,
    required double targetAspect,
  }) {
    if (targetAspect > imageAspect) {
      // Width fills 1.0; height shrinks.
      final normHeight = (imageAspect / targetAspect).clamp(0.12, 1.0);
      final top = (1.0 - normHeight) / 2.0;
      return Rect.fromLTWH(0.0, top, 1.0, normHeight);
    } else {
      // Height fills 1.0; width shrinks.
      final normWidth = (targetAspect / imageAspect).clamp(0.12, 1.0);
      final left = (1.0 - normWidth) / 2.0;
      return Rect.fromLTWH(left, 0.0, normWidth, 1.0);
    }
  }

  @override
  State<ImageTrimScreen> createState() => _ImageTrimScreenState();
}

class _ImageTrimScreenState extends State<ImageTrimScreen> {
  static const double _minNormSize = 0.12;

  ui.Image? _decodedImage;
  String? _decodeError;
  bool _isApplying = false;

  Rect _cropNorm = const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0);
  _CropAspectPreset _aspectPreset = _CropAspectPreset.free;
  _DragHandle _activeHandle = _DragHandle.none;
  Offset _lastPanGlobal = Offset.zero;
  Rect _renderedImageRect = Rect.zero;

  bool get _isTrimmed =>
      _cropNorm.left > 0.005 ||
      _cropNorm.top > 0.005 ||
      _cropNorm.right < 0.995 ||
      _cropNorm.bottom < 0.995;

  @override
  void initState() {
    super.initState();
    _decodeImage();
  }

  @override
  void dispose() {
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _decodeImage() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.imageBytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _decodedImage = frame.image;
        _decodeError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _decodeError = 'Could not open image for trimming: $e';
      });
    }
  }

  void _selectPreset(_CropAspectPreset preset) {
    final img = _decodedImage;
    setState(() {
      _aspectPreset = preset;
      if (preset.ratio == null || img == null) {
        _cropNorm = const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0);
      } else {
        final imageAspect = img.width / img.height;
        _cropNorm = ImageTrimScreen.centeredAspectRect(
          imageAspect: imageAspect,
          targetAspect: preset.ratio!,
        );
      }
    });
  }

  void _resetCrop() {
    setState(() {
      _aspectPreset = _CropAspectPreset.free;
      _cropNorm = const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0);
    });
  }

  Rect _cropPixelRect(Rect imageRect) {
    return Rect.fromLTRB(
      imageRect.left + _cropNorm.left * imageRect.width,
      imageRect.top + _cropNorm.top * imageRect.height,
      imageRect.left + _cropNorm.right * imageRect.width,
      imageRect.top + _cropNorm.bottom * imageRect.height,
    );
  }

  _DragHandle _hitTestHandle(Offset localPos, Rect cropPx) {
    const cornerRadius = 32.0;
    const edgeThreshold = 20.0;

    if ((localPos - cropPx.topLeft).distance <= cornerRadius) {
      return _DragHandle.topLeft;
    }
    if ((localPos - cropPx.topRight).distance <= cornerRadius) {
      return _DragHandle.topRight;
    }
    if ((localPos - cropPx.bottomLeft).distance <= cornerRadius) {
      return _DragHandle.bottomLeft;
    }
    if ((localPos - cropPx.bottomRight).distance <= cornerRadius) {
      return _DragHandle.bottomRight;
    }

    if ((localPos.dy - cropPx.top).abs() <= edgeThreshold &&
        localPos.dx >= cropPx.left &&
        localPos.dx <= cropPx.right) {
      return _DragHandle.top;
    }
    if ((localPos.dy - cropPx.bottom).abs() <= edgeThreshold &&
        localPos.dx >= cropPx.left &&
        localPos.dx <= cropPx.right) {
      return _DragHandle.bottom;
    }
    if ((localPos.dx - cropPx.left).abs() <= edgeThreshold &&
        localPos.dy >= cropPx.top &&
        localPos.dy <= cropPx.bottom) {
      return _DragHandle.left;
    }
    if ((localPos.dx - cropPx.right).abs() <= edgeThreshold &&
        localPos.dy >= cropPx.top &&
        localPos.dy <= cropPx.bottom) {
      return _DragHandle.right;
    }

    if (cropPx.contains(localPos)) {
      return _DragHandle.move;
    }

    return _DragHandle.none;
  }

  void _onPanStart(DragStartDetails details) {
    if (_renderedImageRect.isEmpty) return;
    final cropPx = _cropPixelRect(_renderedImageRect);
    _activeHandle = _hitTestHandle(details.localPosition, cropPx);
    _lastPanGlobal = details.globalPosition;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_activeHandle == _DragHandle.none || _renderedImageRect.isEmpty) return;

    final deltaPx = details.globalPosition - _lastPanGlobal;
    _lastPanGlobal = details.globalPosition;

    final dx = deltaPx.dx / _renderedImageRect.width;
    final dy = deltaPx.dy / _renderedImageRect.height;

    final next = _applyDragDelta(_cropNorm, _activeHandle, dx, dy);
    if (next != _cropNorm) {
      setState(() => _cropNorm = next);
    }
  }

  void _onPanEnd(DragEndDetails details) {
    _activeHandle = _DragHandle.none;
  }

  Rect _applyDragDelta(Rect rect, _DragHandle handle, double dx, double dy) {
    if (handle == _DragHandle.move) {
      final newLeft = (rect.left + dx).clamp(0.0, 1.0 - rect.width);
      final newTop = (rect.top + dy).clamp(0.0, 1.0 - rect.height);
      return Rect.fromLTWH(newLeft, newTop, rect.width, rect.height);
    }

    var left = rect.left;
    var top = rect.top;
    var right = rect.right;
    var bottom = rect.bottom;

    switch (handle) {
      case _DragHandle.topLeft:
        left = (left + dx).clamp(0.0, right - _minNormSize);
        top = (top + dy).clamp(0.0, bottom - _minNormSize);
      case _DragHandle.topRight:
        right = (right + dx).clamp(left + _minNormSize, 1.0);
        top = (top + dy).clamp(0.0, bottom - _minNormSize);
      case _DragHandle.bottomLeft:
        left = (left + dx).clamp(0.0, right - _minNormSize);
        bottom = (bottom + dy).clamp(top + _minNormSize, 1.0);
      case _DragHandle.bottomRight:
        right = (right + dx).clamp(left + _minNormSize, 1.0);
        bottom = (bottom + dy).clamp(top + _minNormSize, 1.0);
      case _DragHandle.top:
        top = (top + dy).clamp(0.0, bottom - _minNormSize);
      case _DragHandle.bottom:
        bottom = (bottom + dy).clamp(top + _minNormSize, 1.0);
      case _DragHandle.left:
        left = (left + dx).clamp(0.0, right - _minNormSize);
      case _DragHandle.right:
        right = (right + dx).clamp(left + _minNormSize, 1.0);
      case _DragHandle.move:
      case _DragHandle.none:
        break;
    }

    // Enforce locked aspect ratio if a preset is active.
    final targetAspect = _aspectPreset.ratio;
    final img = _decodedImage;
    if (targetAspect != null && img != null) {
      final imageAspect = img.width / img.height;
      // In normalized coords: (w_norm * imgW) / (h_norm * imgH) = targetAspect
      // => w_norm / h_norm = targetAspect / imageAspect
      final normRatio = targetAspect / imageAspect;
      var w = right - left;
      var h = bottom - top;

      final adjustFromWidth = handle == _DragHandle.left ||
          handle == _DragHandle.right ||
          dx.abs() >= dy.abs();

      if (adjustFromWidth) {
        h = (w / normRatio).clamp(_minNormSize, 1.0);
        w = (h * normRatio).clamp(_minNormSize, 1.0);
      } else {
        w = (h * normRatio).clamp(_minNormSize, 1.0);
        h = (w / normRatio).clamp(_minNormSize, 1.0);
      }

      final anchorRight =
          handle == _DragHandle.topLeft || handle == _DragHandle.bottomLeft || handle == _DragHandle.left;
      final anchorBottom =
          handle == _DragHandle.topLeft || handle == _DragHandle.topRight || handle == _DragHandle.top;

      if (anchorRight) {
        left = (right - w).clamp(0.0, 1.0 - _minNormSize);
        w = right - left;
      } else {
        right = (left + w).clamp(_minNormSize, 1.0);
        w = right - left;
      }

      if (anchorBottom) {
        top = (bottom - h).clamp(0.0, 1.0 - _minNormSize);
        h = bottom - top;
      } else {
        bottom = (top + h).clamp(_minNormSize, 1.0);
        h = bottom - top;
      }

      // Re-normalize if hitting an edge clamped one side.
      final clampedH = w / normRatio;
      if (clampedH <= h + 1e-4) {
        if (anchorBottom) {
          top = bottom - clampedH;
        } else {
          bottom = top + clampedH;
        }
      } else {
        final clampedW = h * normRatio;
        if (anchorRight) {
          left = right - clampedW;
        } else {
          right = left + clampedW;
        }
      }
    }

    return Rect.fromLTRB(
      left.clamp(0.0, 1.0 - _minNormSize),
      top.clamp(0.0, 1.0 - _minNormSize),
      right.clamp(_minNormSize, 1.0),
      bottom.clamp(_minNormSize, 1.0),
    );
  }

  Future<void> _applyTrim() async {
    final img = _decodedImage;
    if (img == null || _isApplying) return;

    if (!_isTrimmed) {
      Navigator.pop(context, widget.imageBytes);
      return;
    }

    setState(() => _isApplying = true);
    try {
      final croppedPng = await ImageTrimScreen.cropUiImage(
        sourceImage: img,
        normalizedCrop: _cropNorm,
      );
      if (!mounted) return;
      Navigator.pop(context, croppedPng);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isApplying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not trim image: $e')),
      );
    }
  }

  String _croppedPixelLabel() {
    final img = _decodedImage;
    if (img == null) return '';
    final w = (_cropNorm.width * img.width).round();
    final h = (_cropNorm.height * img.height).round();
    return '$w × $h px';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFF0E1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E1117),
        foregroundColor: Colors.white,
        title: const Text('Trim Image'),
        actions: [
          if (_decodedImage != null)
            TextButton.icon(
              onPressed: _isApplying ? null : _resetCrop,
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: const Text('Reset'),
            ),
        ],
      ),
      body: _decodeError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.broken_image_outlined,
                      size: 48,
                      color: Colors.white54,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _decodeError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, widget.imageBytes),
                      child: const Text('Use Full Image'),
                    ),
                  ],
                ),
              ),
            )
          : _decodedImage == null
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.crop_rounded,
                            size: 16,
                            color: Colors.white60,
                          ),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Drag corners or edges to trim your photo',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white12,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _croppedPixelLabel(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final img = _decodedImage!;
                            final fitted = applyBoxFit(
                              BoxFit.contain,
                              Size(
                                img.width.toDouble(),
                                img.height.toDouble(),
                              ),
                              constraints.biggest,
                            );
                            final destSize = fitted.destination;
                            final dx =
                                (constraints.maxWidth - destSize.width) / 2;
                            final dy =
                                (constraints.maxHeight - destSize.height) / 2;
                            _renderedImageRect = Rect.fromLTWH(
                              dx,
                              dy,
                              destSize.width,
                              destSize.height,
                            );

                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: _onPanStart,
                              onPanUpdate: _onPanUpdate,
                              onPanEnd: _onPanEnd,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Positioned.fromRect(
                                    rect: _renderedImageRect,
                                    child: RawImage(
                                      image: img,
                                      fit: BoxFit.fill,
                                    ),
                                  ),
                                  CustomPaint(
                                    painter: _CropOverlayPainter(
                                      imageRect: _renderedImageRect,
                                      cropRect:
                                          _cropPixelRect(_renderedImageRect),
                                      accentColor: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: _CropAspectPreset.values.map((preset) {
                            final selected = _aspectPreset == preset;
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: ChoiceChip(
                                label: Text(preset.label),
                                selected: selected,
                                onSelected: _isApplying
                                    ? null
                                    : (_) => _selectPreset(preset),
                                labelStyle: TextStyle(
                                  color: selected
                                      ? colorScheme.onPrimaryContainer
                                      : Colors.white70,
                                  fontWeight: FontWeight.w600,
                                ),
                                backgroundColor: Colors.white10,
                                selectedColor: colorScheme.primaryContainer,
                                side: BorderSide(
                                  color: selected
                                      ? colorScheme.primary
                                      : Colors.white24,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: Color(0xFF161B22),
            border: Border(top: BorderSide(color: Colors.white12)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isApplying
                      ? null
                      : () => Navigator.pop(context, widget.imageBytes),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Use Full Image'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed:
                      (_decodedImage == null || _isApplying) ? null : _applyTrim,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: _isApplying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text(_isTrimmed ? 'Apply Trim' : 'Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  final Rect imageRect;
  final Rect cropRect;
  final Color accentColor;

  const _CropOverlayPainter({
    required this.imageRect,
    required this.cropRect,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Darkened scrim outside the crop box
    final scrimPath = Path()
      ..addRect(imageRect)
      ..addRect(cropRect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      scrimPath,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );

    // Outer border of the crop box
    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Rule-of-thirds grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 0.9;
    final thirdW = cropRect.width / 3;
    final thirdH = cropRect.height / 3;
    for (var i = 1; i <= 2; i++) {
      final x = cropRect.left + thirdW * i;
      canvas.drawLine(
        Offset(x, cropRect.top),
        Offset(x, cropRect.bottom),
        gridPaint,
      );
      final y = cropRect.top + thirdH * i;
      canvas.drawLine(
        Offset(cropRect.left, y),
        Offset(cropRect.right, y),
        gridPaint,
      );
    }

    // Bold corner L-brackets
    final bracketPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final bLen = math.min(22.0, math.min(cropRect.width, cropRect.height) / 3);

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.left, cropRect.top + bLen)
        ..lineTo(cropRect.left, cropRect.top)
        ..lineTo(cropRect.left + bLen, cropRect.top),
      bracketPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.right - bLen, cropRect.top)
        ..lineTo(cropRect.right, cropRect.top)
        ..lineTo(cropRect.right, cropRect.top + bLen),
      bracketPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.left, cropRect.bottom - bLen)
        ..lineTo(cropRect.left, cropRect.bottom)
        ..lineTo(cropRect.left + bLen, cropRect.bottom),
      bracketPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.right - bLen, cropRect.bottom)
        ..lineTo(cropRect.right, cropRect.bottom)
        ..lineTo(cropRect.right, cropRect.bottom - bLen),
      bracketPaint,
    );

    // Subtle accent handle dots at midpoints of edges
    final dotPaint = Paint()..color = accentColor;
    final dotBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final pt in <Offset>[
      cropRect.topCenter,
      cropRect.bottomCenter,
      cropRect.centerLeft,
      cropRect.centerRight,
    ]) {
      canvas.drawCircle(pt, 4.5, dotPaint);
      canvas.drawCircle(pt, 4.5, dotBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.imageRect != imageRect ||
        oldDelegate.cropRect != cropRect ||
        oldDelegate.accentColor != accentColor;
  }
}
