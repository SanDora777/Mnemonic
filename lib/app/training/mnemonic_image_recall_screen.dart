import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mnemonika/app/core/keyboard/trainer_shortcut_scope.dart';
import 'package:mnemonika/app/core/ui_feedback.dart';
import 'package:mnemonika/app/app.dart';

/// Вспоминание картинок.
///
/// Сверху — сетка из [_pageSize] позиций (на ПК 10×3, на телефоне 6×5),
/// снизу — перемешанная колода ещё не расставленных картинок.
/// Тап по картинке в колоде ставит её в активную ячейку, фокус уходит на следующую
/// пустую. Тап по заполненной ячейке возвращает картинку в колоду.
/// На ПК картинки можно перетаскивать из колоды в ячейку и между ячейками.
/// Если картинок больше 30 — позиции листаются страницами.
class MnemonicImageRecallScreen extends StatefulWidget {
  final List<String> imageUrls;
  final List<int> shuffledIndices;
  final List<int?> initialSelections;

  /// Порядок обхода позиций при вспоминании (совпадает с порядком показа).
  final List<int>? focusAdvanceOrder;
  final Function(List<int?>) onCompleted;
  final bool isResultsMode;
  final int memorizationElapsedMs;
  final int recallElapsedMs;
  final int xpEarned;
  final VoidCallback? onElementStatsTap;

  const MnemonicImageRecallScreen({
    super.key,
    required this.imageUrls,
    required this.shuffledIndices,
    required this.initialSelections,
    this.focusAdvanceOrder,
    required this.onCompleted,
    this.isResultsMode = false,
    this.memorizationElapsedMs = 0,
    this.recallElapsedMs = 0,
    this.xpEarned = 0,
    this.onElementStatsTap,
  });

  @override
  State<MnemonicImageRecallScreen> createState() =>
      _MnemonicImageRecallScreenState();
}

/// Данные, которые несёт перетаскиваемая картинка: откуда она взята.
class _DragImage {
  const _DragImage(this.imgIdx, {this.fromPos});
  final int imgIdx;

  /// Позиция в сетке, если картинку тянут из ячейки; null — из колоды.
  final int? fromPos;
}

class _MnemonicImageRecallScreenState extends State<MnemonicImageRecallScreen> {
  static const int _pageSize = 30;

  /// позиция (0-indexed) → индекс картинки в imageUrls
  final Map<int, int> _placements = {};
  int _focusedPosition = 0;
  int _page = 0;
  final FocusNode _keyboardFocusNode = FocusNode();

  int get _total => widget.imageUrls.length;
  int get _pageCount => max(1, (_total / _pageSize).ceil());
  Set<int> get _usedImages => _placements.values.toSet();

  @override
  void initState() {
    super.initState();
    // initialSelections: index = imgIdx, value = position + 1
    for (int imgIdx = 0; imgIdx < widget.initialSelections.length; imgIdx++) {
      final posPlusOne = widget.initialSelections[imgIdx];
      if (posPlusOne != null && posPlusOne > 0 && posPlusOne <= _total) {
        _placements[posPlusOne - 1] = imgIdx;
      }
    }
    _focusFirstEmpty();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !widget.isResultsMode &&
          trainerKeyboardShortcutsEnabled(context)) {
        _keyboardFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- логика

  List<int> get _advanceOrder {
    final custom = widget.focusAdvanceOrder;
    if (custom != null && custom.isNotEmpty) return custom;
    return List<int>.generate(_total, (i) => i);
  }

  void _focus(int pos) {
    if (_total == 0) return;
    final p = pos.clamp(0, _total - 1);
    _focusedPosition = p;
    _page = p ~/ _pageSize;
  }

  void _focusFirstEmpty() {
    for (final pos in _advanceOrder) {
      if (!_placements.containsKey(pos)) {
        _focus(pos);
        return;
      }
    }
    _focus(_focusedPosition);
  }

  void _focusNextEmptyAfter(int fromPos) {
    final order = _advanceOrder;
    final start = order.indexOf(fromPos);
    for (int i = 1; i <= order.length; i++) {
      final pos = order[(max(start, 0) + i) % order.length];
      if (!_placements.containsKey(pos)) {
        _focus(pos);
        return;
      }
    }
    // Всё заполнено — фокус остаётся на месте.
  }

  void _place(int pos, int imgIdx, {int? fromPos}) {
    if (widget.isResultsMode) return;
    setState(() {
      final displaced = _placements[pos];
      // Картинку уже где-то ставили — убираем её оттуда.
      _placements.removeWhere((_, v) => v == imgIdx);
      _placements[pos] = imgIdx;
      // При перетаскивании из ячейки в ячейку — меняем местами.
      if (fromPos != null && displaced != null && displaced != imgIdx) {
        _placements[fromPos] = displaced;
      }
      if (fromPos == null) {
        _focusNextEmptyAfter(pos);
      } else {
        _focus(pos);
      }
    });
    uiTapClick(UiClickSound.bright);
  }

  void _clear(int pos) {
    if (!_placements.containsKey(pos)) return;
    setState(() {
      _placements.remove(pos);
      _focus(pos);
    });
    uiTapClick(UiClickSound.soft);
  }

  void _onSlotTap(int pos) {
    if (widget.isResultsMode) {
      setState(() => _focus(pos));
      return;
    }
    if (_placements.containsKey(pos)) {
      _clear(pos);
    } else {
      setState(() => _focus(pos));
      uiTapClick(UiClickSound.soft);
    }
  }

  void _onDeckTap(int imgIdx) {
    if (widget.isResultsMode) return;
    _place(_focusedPosition, imgIdx);
  }

  void _goToPage(int page) {
    final p = page.clamp(0, _pageCount - 1);
    if (p == _page) return;
    setState(() {
      _page = p;
      // Фокус — на первую пустую позицию новой страницы.
      final start = p * _pageSize;
      final end = min(start + _pageSize, _total);
      var target = start;
      for (int i = start; i < end; i++) {
        if (!_placements.containsKey(i)) {
          target = i;
          break;
        }
      }
      _focusedPosition = target;
    });
    uiTapClick(UiClickSound.soft);
  }

  bool _handleKey(KeyDownEvent event) {
    if (widget.isResultsMode || trainerShortcutBlockedByTextField())
      return false;
    final key = event.logicalKey;
    final cols = _gridColumns(isTrainerWideLayout(context));
    int? move;
    if (key == LogicalKeyboardKey.arrowRight) move = 1;
    if (key == LogicalKeyboardKey.arrowLeft) move = -1;
    if (key == LogicalKeyboardKey.arrowDown) move = cols;
    if (key == LogicalKeyboardKey.arrowUp) move = -cols;
    if (move != null) {
      setState(() => _focus(_focusedPosition + move!));
      return true;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      _goToPage(_page + 1);
      return true;
    }
    if (key == LogicalKeyboardKey.pageUp) {
      _goToPage(_page - 1);
      return true;
    }
    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      _clear(_focusedPosition);
      return true;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _finishRecall();
      return true;
    }
    return false;
  }

  void _finishRecall() {
    // Формат ответа: index = imgIdx, value = position + 1
    final result = List<int?>.filled(_total, null);
    _placements.forEach((pos, imgIdx) => result[imgIdx] = pos + 1);
    widget.onCompleted(result);
  }

  // ---------------------------------------------------------------- вёрстка

  static int _gridColumns(bool wide) => wide ? 10 : 6;

  @override
  Widget build(BuildContext context) {
    final palette = appPalette.value;
    final wide = isTrainerWideLayout(context);
    final cols = _gridColumns(wide);
    final gap = wide ? 8.0 : 5.0;
    final hPad = wide ? 24.0 : 12.0;

    return KeyboardListener(
      focusNode: _keyboardFocusNode,
      onKeyEvent: (e) {
        if (e is KeyDownEvent) _handleKey(e);
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 980 : 560),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cell =
                      ((constraints.maxWidth - hPad * 2 - gap * (cols - 1)) /
                              cols)
                          .clamp(36.0, wide ? 84.0 : 72.0);
                  final gridWidth = cell * cols + gap * (cols - 1);
                  return Column(
                    children: [
                      _buildHeader(wide),
                      if (widget.isResultsMode)
                        Padding(
                          padding:
                              EdgeInsets.fromLTRB(hPad, 0, hPad, wide ? 12 : 8),
                          child: _buildResultsSummary(),
                        ),
                      SizedBox(
                        width: gridWidth,
                        child: _buildSlotGrid(cols: cols, cell: cell, gap: gap),
                      ),
                      if (_pageCount > 1) _buildPager(),
                      SizedBox(height: wide ? 12 : 8),
                      if (!widget.isResultsMode)
                        Expanded(
                          child: SizedBox(
                            width: gridWidth,
                            child: _buildDeck(
                                cols: cols, cell: cell, gap: gap, wide: wide),
                          ),
                        )
                      else
                        const Spacer(),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool wide) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final accent = appAccentColor.value;
    final placed = _placements.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          wide ? 24 : 16, wide ? 16 : 8, wide ? 24 : 12, wide ? 14 : 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isResultsMode
                      ? AppTexts.translate(const {
                          AppLanguage.ru: 'Результат',
                          AppLanguage.en: 'Result',
                          AppLanguage.de: 'Ergebnis',
                        })
                      : AppTexts.translate(const {
                          AppLanguage.ru: 'Расставьте картинки',
                          AppLanguage.en: 'Place the images',
                          AppLanguage.de: 'Bilder anordnen',
                        }),
                  style: TextStyle(
                    color: onSurface,
                    fontSize: wide ? 20 : 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                if (!widget.isResultsMode)
                  Text(
                    '${AppTexts.translate(const {
                          AppLanguage.ru: 'Позиция',
                          AppLanguage.en: 'Position',
                          AppLanguage.de: 'Position',
                        })} ${_focusedPosition + 1} · $placed / $_total',
                    style: TextStyle(
                      color: onSurface.withValues(alpha: 0.55),
                      fontSize: 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          FilledButton(
            onPressed: _finishRecall,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              minimumSize: Size(0, wide ? 44 : 40),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            child: Text(
              widget.isResultsMode
                  ? AppTexts.translate(const {
                      AppLanguage.ru: 'Выйти',
                      AppLanguage.en: 'Exit',
                      AppLanguage.de: 'Beenden',
                    })
                  : AppTexts.translate(const {
                      AppLanguage.ru: 'Проверить',
                      AppLanguage.en: 'Check',
                      AppLanguage.de: 'Prüfen',
                    }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPager() {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final start = _page * _pageSize + 1;
    final end = min((_page + 1) * _pageSize, _total);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: _page > 0 ? () => _goToPage(_page - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            color: onSurface,
            visualDensity: VisualDensity.compact,
          ),
          Text(
            '$start–$end',
            style: TextStyle(
              color: onSurface.withValues(alpha: 0.7),
              fontSize: 13,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          IconButton(
            onPressed:
                _page < _pageCount - 1 ? () => _goToPage(_page + 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            color: onSurface,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildSlotGrid(
      {required int cols, required double cell, required double gap}) {
    final start = _page * _pageSize;
    final count = min(_pageSize, _total - start);
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (int i = 0; i < count; i++)
          SizedBox(
              width: cell, height: cell, child: _buildSlot(start + i, cell)),
      ],
    );
  }

  Widget _buildSlot(int pos, double cell) {
    final palette = appPalette.value;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final accent = appAccentColor.value;
    final imgIdx = _placements[pos];
    final focused = !widget.isResultsMode && pos == _focusedPosition;
    final radius = BorderRadius.circular(cell > 60 ? 10 : 8);

    Color? resultColor;
    if (widget.isResultsMode) {
      resultColor = imgIdx == pos ? AppColors.success : AppColors.error;
    }

    return DragTarget<_DragImage>(
      onWillAcceptWithDetails: (_) => !widget.isResultsMode,
      onAcceptWithDetails: (d) =>
          _place(pos, d.data.imgIdx, fromPos: d.data.fromPos),
      builder: (context, candidate, _) {
        final hovering = candidate.isNotEmpty;
        final borderColor =
            resultColor ?? (focused || hovering ? accent : Colors.transparent);
        final tile = AnimatedContainer(
          duration: AppDurations.fast,
          decoration: BoxDecoration(
            color: hovering ? accent.withValues(alpha: 0.15) : palette.card,
            borderRadius: radius,
            border: Border.all(
                color: borderColor,
                width: focused || hovering || resultColor != null ? 2 : 0),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imgIdx != null && (!widget.isResultsMode || imgIdx == pos))
                  Image.network(widget.imageUrls[imgIdx],
                      fit: BoxFit.cover, cacheWidth: 180)
                else if (widget.isResultsMode && pos < _total)
                  // Ошибка или пропуск: бледно показываем, какая картинка была на этой позиции.
                  Opacity(
                    opacity: 0.35,
                    child: Image.network(widget.imageUrls[pos],
                        fit: BoxFit.cover, cacheWidth: 180),
                  )
                else
                  Center(
                    child: Text(
                      '${pos + 1}',
                      style: TextStyle(
                        color: focused
                            ? accent
                            : onSurface.withValues(alpha: 0.35),
                        fontSize: cell > 60 ? 14 : 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                if (imgIdx != null || widget.isResultsMode)
                  Positioned(
                    left: 3,
                    top: 3,
                    child: _badge('${pos + 1}'),
                  ),
                if (widget.isResultsMode && imgIdx == null)
                  const SizedBox.shrink()
                else if (widget.isResultsMode && imgIdx != pos)
                  Positioned(
                    right: 3,
                    bottom: 3,
                    // Где эта картинка должна была стоять.
                    child: _badge('→${imgIdx! + 1}', color: AppColors.error),
                  ),
              ],
            ),
          ),
        );

        final tappable =
            GestureDetector(onTap: () => _onSlotTap(pos), child: tile);
        if (imgIdx == null || widget.isResultsMode) return tappable;
        return Draggable<_DragImage>(
          data: _DragImage(imgIdx, fromPos: pos),
          feedback: _dragFeedback(imgIdx, cell),
          childWhenDragging: Opacity(opacity: 0.3, child: tile),
          child: tappable,
        );
      },
    );
  }

  Widget _badge(String text, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: (color ?? Colors.black)
            .withValues(alpha: color == null ? 0.55 : 0.85),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: const TextStyle(
            color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _dragFeedback(int imgIdx, double cell) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: cell * 1.1,
        height: cell * 1.1,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.25), blurRadius: 12)
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.network(widget.imageUrls[imgIdx],
            fit: BoxFit.cover, cacheWidth: 180),
      ),
    );
  }

  Widget _buildDeck(
      {required int cols,
      required double cell,
      required double gap,
      required bool wide}) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final used = _usedImages;
    final remaining =
        widget.shuffledIndices.where((i) => !used.contains(i)).toList();

    return DragTarget<_DragImage>(
      // Перетаскивание картинки из сетки обратно в колоду убирает её из ячейки.
      onWillAcceptWithDetails: (d) => d.data.fromPos != null,
      onAcceptWithDetails: (d) => _clear(d.data.fromPos!),
      builder: (context, candidate, _) {
        return Container(
          decoration: BoxDecoration(
            color: candidate.isNotEmpty
                ? appAccentColor.value.withValues(alpha: 0.06)
                : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8, top: 4),
                child: Text(
                  remaining.isEmpty
                      ? AppTexts.translate(const {
                          AppLanguage.ru: 'Все картинки расставлены',
                          AppLanguage.en: 'All images placed',
                          AppLanguage.de: 'Alle Bilder platziert',
                        })
                      : '${AppTexts.translate(const {
                              AppLanguage.ru: 'Картинки',
                              AppLanguage.en: 'Images',
                              AppLanguage.de: 'Bilder',
                            })} · ${remaining.length}',
                  style: TextStyle(
                    color: onSurface.withValues(alpha: 0.55),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: gap,
                    crossAxisSpacing: gap,
                  ),
                  itemCount: remaining.length,
                  itemBuilder: (context, i) {
                    final imgIdx = remaining[i];
                    final tile = ClipRRect(
                      borderRadius: BorderRadius.circular(cell > 60 ? 10 : 8),
                      child: Image.network(widget.imageUrls[imgIdx],
                          fit: BoxFit.cover, cacheWidth: 180),
                    );
                    final tappable = MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                          onTap: () => _onDeckTap(imgIdx), child: tile),
                    );
                    if (!wide)
                      return tappable; // на телефоне — только тап, без случайных перетаскиваний
                    return Draggable<_DragImage>(
                      data: _DragImage(imgIdx),
                      feedback: _dragFeedback(imgIdx, cell),
                      childWhenDragging: Opacity(opacity: 0.3, child: tile),
                      child: tappable,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildResultsSummary() {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final accent = appAccentColor.value;
    int correct = 0;
    for (int i = 0; i < _total; i++) {
      if (_placements[i] == i) correct++;
    }
    final pct = _total == 0 ? 0 : (correct / _total * 100).round();
    final memSec = widget.memorizationElapsedMs / 1000.0;
    final recallSec = widget.recallElapsedMs / 1000.0;
    final s = AppTexts.get('seconds_short');

    Widget stat(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: onSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: onSurface.withValues(alpha: 0.5), fontSize: 12)),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: appPalette.value.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              '$pct%  $correct/$_total',
              style: TextStyle(
                color: accent,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          stat(AppTexts.get('memorization_label'),
              '${memSec.toStringAsFixed(1)} $s'),
          stat(AppTexts.get('recall_label'),
              '${recallSec.toStringAsFixed(1)} $s'),
          stat('XP', '+${widget.xpEarned}'),
          if (widget.onElementStatsTap != null)
            IconButton(
              onPressed: widget.onElementStatsTap,
              icon: Icon(Icons.query_stats_rounded, color: accent),
            ),
        ],
      ),
    );
  }
}
