# Mnemonika

Платформа спортивной мнемоники и академия техник запоминания на Flutter:
числа, карты, лица, картинки, π, дуэли и пошаговые уроки.

## Структура `lib/`

| Папка | Что внутри |
|---|---|
| `app/app.dart` | Публичный API слоя приложения (реэкспорт `core`, `screens`, `training`, `ui`) |
| `app/core/` | Тема и дизайн-токены (`theme/`), локализация (`l10n/`), настройки, режимы тренировки, клавиатура |
| `app/screens/` | Экраны меню, настроек, аккаунта, лидерборда и т.д. |
| `app/training/` | Тренажёр и экраны вспоминания |
| `app/ui/` | Общие виджеты |
| `skill_tree/` | Академия: скилл-дерево и уроки |
| `levels/`, `progress/` | Уровни, квесты, прогресс |
| `duels/`, `chat/`, `cloud/`, `news/` | Онлайн-функции (Firebase) |
| `card_codes/`, `number_codes/` | Системы образов для карт и чисел |

Цвета, отступы, радиусы и длительности анимаций берутся из
`app/core/theme/app_tokens.dart`, цвета темы — из `AppPalette`.
Не хардкодьте `Color(0x...)` в экранах.

## Локальная сборка

```bash
flutter pub get
flutter run -d chrome
flutter analyze
flutter test
```

## Деплой

- **GitHub Pages (основной):** пуш в `main` запускает `.github/workflows/deploy-web.yml`.
  Адрес: https://sandora777.github.io/Mnemonic/
  (в репозитории: Settings → Pages → Source: GitHub Actions).
- **Firebase Hosting (вручную):** `tools/deploy_web.ps1`.
