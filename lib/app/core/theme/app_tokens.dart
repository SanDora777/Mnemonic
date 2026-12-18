import 'package:flutter/widgets.dart';

/// Дизайн-токены приложения. Все «смысловые» цвета, отступы, радиусы и
/// длительности анимаций берутся отсюда, а не хардкодятся в экранах.
/// Цвета темы (фон, карточки, акцент) живут в [AppPalette].
abstract final class AppColors {
  /// Правильный ответ, успех, рост.
  static const success = Color(0xFF00E676);

  /// Неправильный ответ в результатах тренировки.
  static const error = Color(0xFFFF1744);

  /// Деструктивные действия и предупреждения (удаление, выход, ошибки сети).
  static const danger = Color(0xFFFF3B30);

  /// Нейтральный информационный акцент (подсказки, ссылки).
  static const info = Color(0xFF52C8FF);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
}

abstract final class AppDurations {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);
}
