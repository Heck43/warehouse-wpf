# Складской учёт (WPF, вариант №4)

Учебная практика ПМ 01 (C# / WPF, .NET 8).
Практическое задание №4 — разработка настольного WPF-приложения «Складской учёт».

## Текущий статус

- Создан пустой проект WPF в `src/WarehouseApp/` (целевая платформа `net8.0-windows`).
- Подготовлены предварительные UML-диаграммы в `diagrams/` (до реализации основной логики приложения).
- Добавлен скрипт проверки и минимальной настройки окружения `src/check-env.ps1`.
- Логика авторизации, CRUD-операции, валидация, отчёт и таблицы тестирования ещё не реализованы.

## Кратко по ТЗ варианта №4

- **Авторизация:** поля «Логин», «Пароль» (скрытый ввод), кнопки «Вход» и «Выход». Учётная запись: `admin` / `admin`.
- **Вкладка «Товары»:** колонки `ID`, `Наименование товара`, `Артикул`, `Категория`, `Цена` (0.01–999999.99), `Количество на складе` (0–100000). CRUD-операции, кнопка «Обновить», подтверждение удаления.
- **Вкладка «Поставщики»:** колонки `ID`, `Название поставщика`, `ИНН`, `Контактное лицо`, `Телефон`. CRUD-операции по аналогии с товарами.
- **Минимальные размеры окон:** главное — `1024×600`, диалоговые — `400×350`.

## Предварительные UML-диаграммы

Редактируемые исходники находятся в формате `.drawio` (открываются в [diagrams.net](https://app.diagrams.net/)). Для просмотра прямо на GitHub добавлены копии в `.svg`.

### Диаграмма вариантов использования (Use Case)

Исходник: [`diagrams/use-case-warehouse.drawio`](diagrams/use-case-warehouse.drawio)

![Диаграмма вариантов использования](diagrams/use-case-warehouse.svg)

### Диаграмма классов (Class Diagram)

Исходник: [`diagrams/class-diagram-warehouse.drawio`](diagrams/class-diagram-warehouse.drawio)

![Диаграмма классов](diagrams/class-diagram-warehouse.svg)

### Диаграмма последовательности (Sequence Diagram)

Исходник: [`diagrams/sequence-diagram-warehouse.drawio`](diagrams/sequence-diagram-warehouse.drawio)

![Диаграмма последовательности](diagrams/sequence-diagram-warehouse.svg)

## Структура репозитория

```text
src/
├── WarehouseApp/      # WPF-проект (.NET 8)
└── check-env.ps1      # Проверка окружения для сборки и запуска WPF
diagrams/              # Предварительные UML-диаграммы (.drawio и .svg)
docs/                  # Папка для отчёта и материалов тестирования
```

## Проверка окружения и запуск

Требования: Windows и .NET 8 SDK (с компонентами `Microsoft.WindowsDesktop.App`).

Проверка установленного окружения:

```powershell
powershell -ExecutionPolicy Bypass -File .\src\check-env.ps1
```

Если на новом ПК не установлен .NET 8 SDK, можно поставить его в папку пользователя (без Visual Studio и прав администратора):

```powershell
powershell -ExecutionPolicy Bypass -File .\src\check-env.ps1 -InstallMinimal -AddToUserPath
```

Сборка и запуск проекта:

```powershell
dotnet build .\src\WarehouseApp\WarehouseApp.csproj
dotnet run --project .\src\WarehouseApp\WarehouseApp.csproj
```
