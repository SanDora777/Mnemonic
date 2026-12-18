import 'package:flutter/material.dart';

class AppPalette {
  final Color accent;
  final Color background;
  final Color surface;
  final Color card;
  final Color border;

  const AppPalette({
    required this.accent,
    required this.background,
    required this.surface,
    required this.card,
    required this.border,
  });

  AppPalette lerp(AppPalette other, double t) {
    final x = t.clamp(0.0, 1.0);
    Color blend(Color a, Color b) => Color.lerp(a, b, x)!;
    return AppPalette(
      accent: blend(accent, other.accent),
      background: blend(background, other.background),
      surface: blend(surface, other.surface),
      card: blend(card, other.card),
      border: blend(border, other.border),
    );
  }
}

const List<AppPalette> appPalettes = [
  // --- Тёмные ---
  AppPalette(
    // Графит — основная тема: мягкий тёмно-серый, спокойный голубой акцент
    accent: Color(0xFF9DB7F5),
    background: Color(0xFF131518),
    surface: Color(0xFF1A1D21),
    card: Color(0xFF20242A),
    border: Color(0xFF2B3037),
  ),
  AppPalette(
    // Сумерки — тёплый тёмный с янтарным акцентом
    accent: Color(0xFFE3B37A),
    background: Color(0xFF16141A),
    surface: Color(0xFF1D1B22),
    card: Color(0xFF24212A),
    border: Color(0xFF332F3A),
  ),
  // --- Светлые ---
  AppPalette(
    // Бумага — тёплый светлый фон, глубокий зелёный акцент
    accent: Color(0xFF2F6B5A),
    background: Color(0xFFF6F4EF),
    surface: Color(0xFFEFECE5),
    card: Color(0xFFFFFFFF),
    border: Color(0xFFE2DDD3),
  ),
  AppPalette(
    // Туман — холодный светлый с приглушённым синим
    accent: Color(0xFF3D5A80),
    background: Color(0xFFF3F5F8),
    surface: Color(0xFFE9EDF2),
    card: Color(0xFFFFFFFF),
    border: Color(0xFFD9DFE7),
  ),
];

// Глобальные контроллеры темы
final ValueNotifier<AppPalette> appPalette = ValueNotifier(appPalettes.first);
final ValueNotifier<Color> appAccentColor = ValueNotifier(appPalettes.first.accent);
final ValueNotifier<int> paletteCollapseSignal = ValueNotifier(0);

