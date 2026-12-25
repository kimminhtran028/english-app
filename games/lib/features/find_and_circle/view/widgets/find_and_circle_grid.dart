import 'dart:math' as math;

import 'package:mingo_games/features/find_and_circle/bloc/find_and_circle_state.dart';
import 'package:mingo_games/features/find_and_circle/model/find_and_circle_model.dart';
import 'package:mingo_games/utils/screen_scaler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class FindAndCircleGrid extends StatefulWidget {
  const FindAndCircleGrid({
    super.key,
    required this.item,
    required this.selectedCells,
    required this.answerStatus,
    required this.onSelectionChanged,
    required this.onSelectionEnded,
  });

  final FindAndCircleItem item;
  final List<FindAndCircleCell> selectedCells;
  final FindAndCircleAnswerStatus answerStatus;
  final ValueChanged<List<FindAndCircleCell>> onSelectionChanged;
  final VoidCallback onSelectionEnded;

  @override
  State<FindAndCircleGrid> createState() => _FindAndCircleGridState();
}

class _FindAndCircleGridState extends State<FindAndCircleGrid> {
  final GlobalKey _contentKey = GlobalKey();
  List<FindAndCircleCell> _draftCells = const <FindAndCircleCell>[];
  Offset? _dragLocalPosition;

  bool get _canSelect =>
      widget.answerStatus == FindAndCircleAnswerStatus.selecting;

  @override
  void didUpdateWidget(covariant FindAndCircleGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canSelect || oldWidget.item != widget.item) {
      _draftCells = const <FindAndCircleCell>[];
      _dragLocalPosition = null;
    }
  }

  void _startSelection(Offset globalPosition) {
    if (!_canSelect) return;
    setState(() {
      _draftCells = const <FindAndCircleCell>[];
      _dragLocalPosition = _localPositionFromGlobalPosition(globalPosition);
    });
    _addCell(globalPosition);
  }

  void _updateSelection(Offset globalPosition) {
    if (!_canSelect) return;
    final Offset? localPosition = _constrainedLocalPositionFromGlobalPosition(
      globalPosition,
    );
    if (localPosition != null) {
      setState(() => _dragLocalPosition = localPosition);
    }
    _addCell(globalPosition);
  }

  void _endSelection() {
    if (!_canSelect) return;
    final bool hasDraftCells = _draftCells.isNotEmpty;
    setState(() => _dragLocalPosition = null);
    if (!hasDraftCells) return;
    widget.onSelectionEnded();
  }

  void _addCell(Offset globalPosition) {
    final FindAndCircleCell? cell = _cellFromGlobalPosition(globalPosition);
    if (cell == null) return;

    if (_draftCells.contains(cell)) {
      final int index = _draftCells.indexOf(cell);
      if (index < _draftCells.length - 1) {
        // Kéo ngược lại ô đã chọn trước đó -> cắt ngắn danh sách lựa chọn
        setState(() {
          _draftCells = _draftCells.sublist(0, index + 1);
        });
        widget.onSelectionChanged(_draftCells);
      }
      return;
    }

    setState(() {
      _draftCells = <FindAndCircleCell>[..._draftCells, cell];
      _dragLocalPosition ??= _constrainedLocalPositionFromGlobalPosition(
        globalPosition,
      );
    });
    widget.onSelectionChanged(_draftCells);
  }

  Offset? _localPositionFromGlobalPosition(Offset globalPosition) {
    final RenderBox? box =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final Offset local = box.globalToLocal(globalPosition);
    if (local.dx < 0 ||
        local.dy < 0 ||
        local.dx > box.size.width ||
        local.dy > box.size.height) {
      return null;
    }
    return local;
  }

  Offset? _constrainedLocalPositionFromGlobalPosition(Offset globalPosition) {
    final RenderBox? box =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final Offset? rawLocal = _localPositionFromGlobalPosition(globalPosition);
    if (rawLocal == null || _draftCells.isEmpty) return rawLocal;

    final Offset start = _centerOfCell(_draftCells.first, box.size);
    final Offset? direction = _selectionDirection(rawLocal, box.size);
    if (direction == null) return start;

    final Offset delta = rawLocal - start;
    final double maxDistance = _maxDistanceInsideBoard(
      start,
      direction,
      box.size,
    );
    final double projectedDistance = math.max(
      0,
      math.min(maxDistance, delta.dx * direction.dx + delta.dy * direction.dy),
    );
    return start + direction * projectedDistance;
  }

  FindAndCircleCell? _cellFromGlobalPosition(Offset globalPosition) {
    final RenderBox? box =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final Offset? local = _constrainedLocalPositionFromGlobalPosition(
      globalPosition,
    );
    if (local == null) return null;

    final double cellWidth = box.size.width / 4;
    final double cellHeight = box.size.height / 4;
    final int row = math.max(
      0,
      math.min(3, (local.dy / cellHeight - 0.5).round()),
    );
    final int col = math.max(
      0,
      math.min(3, (local.dx / cellWidth - 0.5).round()),
    );
    return FindAndCircleCell(row: row, col: col);
  }

  Offset _centerOfCell(FindAndCircleCell cell, Size size) {
    return Offset(
      (cell.col + 0.5) * size.width / 4,
      (cell.row + 0.5) * size.height / 4,
    );
  }

  Offset? _selectionDirection(Offset localPosition, Size size) {
    final double cellWidth = size.width / 4;
    final double cellHeight = size.height / 4;
    if (_draftCells.length >= 2) {
      final int rowDelta = _draftCells[1].row - _draftCells.first.row;
      final int colDelta = _draftCells[1].col - _draftCells.first.col;
      return _normalizedDirection(
        colDelta.sign * cellWidth,
        rowDelta.sign * cellHeight,
      );
    }

    final Offset start = _centerOfCell(_draftCells.first, size);
    final Offset delta = localPosition - start;
    if (delta.distance < 1) return null;

    final Offset unitDelta = delta / delta.distance;
    final List<Offset> directions = <Offset>[
      _normalizedDirection(cellWidth, 0),
      _normalizedDirection(cellWidth, cellHeight),
      _normalizedDirection(0, cellHeight),
      _normalizedDirection(-cellWidth, cellHeight),
      _normalizedDirection(-cellWidth, 0),
      _normalizedDirection(-cellWidth, -cellHeight),
      _normalizedDirection(0, -cellHeight),
      _normalizedDirection(cellWidth, -cellHeight),
    ];

    Offset nearest = directions.first;
    double bestDot = -double.infinity;
    for (final Offset direction in directions) {
      final double dot =
          unitDelta.dx * direction.dx + unitDelta.dy * direction.dy;
      if (dot > bestDot) {
        bestDot = dot;
        nearest = direction;
      }
    }
    return nearest;
  }

  Offset _normalizedDirection(double dx, double dy) {
    final double length = math.sqrt(dx * dx + dy * dy);
    if (length == 0) return Offset.zero;
    return Offset(dx / length, dy / length);
  }

  double _maxDistanceInsideBoard(Offset start, Offset direction, Size size) {
    final List<double> distances = <double>[];
    if (direction.dx > 0) {
      distances.add((size.width - start.dx) / direction.dx);
    } else if (direction.dx < 0) {
      distances.add((0 - start.dx) / direction.dx);
    }

    if (direction.dy > 0) {
      distances.add((size.height - start.dy) / direction.dy);
    } else if (direction.dy < 0) {
      distances.add((0 - start.dy) / direction.dy);
    }

    return distances.where((double distance) => distance >= 0).reduce(math.min);
  }

  @override
  Widget build(BuildContext context) {
    final ScreenScaler scaler = ScreenScaler(context);
    final bool useDraftCells = _canSelect && _draftCells.isNotEmpty;
    final List<FindAndCircleCell> activeCells =
        useDraftCells ? _draftCells : widget.selectedCells;
    final Offset? activeDragPosition =
        useDraftCells ? _dragLocalPosition : null;
    final Color borderColor =
        widget.answerStatus == FindAndCircleAnswerStatus.wrong
            ? const Color(0xFFFF6565)
            : const Color(0xFF37B6FF);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown:
          (DragDownDetails details) => _startSelection(details.globalPosition),
      onPanUpdate:
          (DragUpdateDetails details) =>
              _updateSelection(details.globalPosition),
      onPanEnd: (_) => _endSelection(),
      onPanCancel: _endSelection,
      child: Container(
        padding: EdgeInsets.zero,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(scaler.r(20)),
          border: Border.all(color: borderColor, width: scaler.w(2)),
        ),
        child: AspectRatio(
          aspectRatio: 1.2,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double cellWidth = constraints.maxWidth / 4;
              final double cellHeight = constraints.maxHeight / 4;
              return Stack(
                key: _contentKey,
                fit: StackFit.expand,
                children: <Widget>[
                  CustomPaint(
                    painter: _SelectionStripPainter(
                      selectedCells: activeCells,
                      status: widget.answerStatus,
                      dragPosition: activeDragPosition,
                    ),
                  ),
                  for (int row = 0; row < 4; row++)
                    for (int col = 0; col < 4; col++)
                      Positioned(
                        left: col * cellWidth,
                        top: row * cellHeight,
                        width: cellWidth,
                        height: cellHeight,
                        child: _LetterTile(
                          letter: widget.item.grid[row][col],
                          isSelected: activeCells.contains(
                            FindAndCircleCell(row: row, col: col),
                          ),
                          status: widget.answerStatus,
                          scaler: scaler,
                        ),
                      ),
                  if (activeCells.isNotEmpty &&
                      widget.answerStatus ==
                          FindAndCircleAnswerStatus.selecting)
                    _PencilIndicator(
                      cell: activeCells.last,
                      cellWidth: cellWidth,
                      cellHeight: cellHeight,
                      dragPosition: activeDragPosition,
                      scaler: scaler,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PencilIndicator extends StatelessWidget {
  const _PencilIndicator({
    required this.cell,
    required this.cellWidth,
    required this.cellHeight,
    required this.dragPosition,
    required this.scaler,
  });

  final FindAndCircleCell cell;
  final double cellWidth;
  final double cellHeight;
  final Offset? dragPosition;
  final ScreenScaler scaler;

  @override
  Widget build(BuildContext context) {
    final double size = scaler.w(30);
    final Offset anchor =
        dragPosition ??
        Offset((cell.col + 0.64) * cellWidth, (cell.row + 0.2) * cellHeight);
    return Positioned(
      left: anchor.dx - size * 0.3,
      top: anchor.dy - size * 0.9,
      width: size,
      height: size,
      child: IgnorePointer(child: SvgPicture.asset('assets/images/Capa_1.svg')),
    );
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({
    required this.letter,
    required this.isSelected,
    required this.status,
    required this.scaler,
  });

  final String letter;
  final bool isSelected;
  final FindAndCircleAnswerStatus status;
  final ScreenScaler scaler;

  @override
  Widget build(BuildContext context) {
    Color textColor = const Color(0xFF2D2D2D);
    if (isSelected) {
      if (status == FindAndCircleAnswerStatus.correct) {
        textColor = const Color(0xFF18C977);
      } else if (status == FindAndCircleAnswerStatus.wrong) {
        textColor = const Color(0xFFFF4E55);
      } else {
        textColor = const Color(0xFF1D5F7A);
      }
    }

    return Center(
      child: Text(
        letter.toLowerCase(),
        style: TextStyle(
          color: textColor,
          fontSize: scaler.f(36),
          fontWeight: FontWeight.w600,
          fontFamily: 'Outfit',
        ),
      ),
    );
  }
}

class _SelectionStripPainter extends CustomPainter {
  const _SelectionStripPainter({
    required this.selectedCells,
    required this.status,
    this.dragPosition,
  });

  final List<FindAndCircleCell> selectedCells;
  final FindAndCircleAnswerStatus status;
  final Offset? dragPosition;

  @override
  void paint(Canvas canvas, Size size) {
    if (selectedCells.isEmpty) return;

    final double cellWidth = size.width / 4;
    final double cellHeight = size.height / 4;
    final double strokeWidth = math.min(cellWidth, cellHeight) * 0.7;
    final Color color = switch (status) {
      FindAndCircleAnswerStatus.correct => const Color(0xFFCFF6DE),
      FindAndCircleAnswerStatus.wrong => const Color(0xFFFFD7D7),
      FindAndCircleAnswerStatus.selecting => const Color(0xFFBDEEFF),
    };
    final Paint paint =
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

    Offset centerOf(FindAndCircleCell cell) =>
        Offset((cell.col + 0.5) * cellWidth, (cell.row + 0.5) * cellHeight);

    final Offset start = centerOf(selectedCells.first);
    final Offset end =
        status == FindAndCircleAnswerStatus.selecting && dragPosition != null
            ? dragPosition!
            : centerOf(selectedCells.last);
    if (selectedCells.length == 1 && (end - start).distance < 1) {
      canvas.drawCircle(
        start,
        strokeWidth / 2,
        paint..style = PaintingStyle.fill,
      );
      return;
    }

    canvas.drawLine(start, end, paint);
  }

  @override
  bool shouldRepaint(_SelectionStripPainter oldDelegate) {
    return oldDelegate.selectedCells != selectedCells ||
        oldDelegate.status != status ||
        oldDelegate.dragPosition != dragPosition;
  }
}
