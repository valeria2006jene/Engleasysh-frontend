# Engleasysh

Мобільний та вебзастосунок для вивчення англійської мови з розмовними сесіями та словником.

## Структура проєкту (`lib/`)

Проєкт організовано за модульною архітектурою:

- `lib/main.dart` — точка входу застосунку, глобальний стан користувача та головна навігація (`MainNavigator`).
- `lib/core/` — базові налаштування, конфігурація API URL (`app_config.dart`), кольорова палітра та спільні UI-компоненти (`widgets.dart`).
- `lib/models/` — моделі даних застосунку (`app_message.dart`, `vocab_word.dart`).
- `lib/services/` — сервіси взаємодії з бекендом та зовнішніми API (`vocab_api.dart`).
- `lib/features/` — функціональні модулі застосунку:
  - `auth/` — онбординг та реєстрація користувача (`onboarding_screen.dart`, `registration_screen.dart`).
  - `session/` — головний екран голосових та текстових сесій (`home_screen.dart`).
  - `dictionary/` — модуль словника та роботи зі словами (`dictionary_screen.dart`).
  - `progress/` — статистика, досягнення, історія сповіщень та профіль (`profile_screen.dart`, `profile_edit_screen.dart`, `achievements_screen.dart`, `history_screen.dart`, `all_notifications_screen.dart`).
  - `settings/` — налаштування голосу, аватара ШІ та сповіщень (`settings_screen.dart`).