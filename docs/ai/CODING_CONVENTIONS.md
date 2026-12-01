# Coding Conventions & Standards — FillBill Mobile

This document establishes the official coding standards, formatting guidelines, and architectural rules for `fillbill_mobile`.

## 1. File Organization & Naming Conventions
- **Directories**: `snake_case` (e.g. `lib/features/products/presentation/screens/`)
- **Files**: `snake_case` matching the primary symbol (e.g. `pln_transaction_screen.dart`, `user_entity.dart`).
- **Classes**: `UpperCamelCase` (e.g. `PlnTransactionScreen`, `AuthRepositoryImpl`).
- **Variables & Functions**: `lowerCamelCase` (e.g. `fetchProductCatalog()`, `userBalance`).
- **Constants**: `lowerCamelCase` or `UpperCamelCase` for enums and classes, `SCREAMING_SNAKE_CASE` reserved for environment flags.

## 2. Imports Style
- Group imports logically:
  1. Dart SDK imports (`dart:async`, `dart:convert`).
  2. Flutter framework imports (`package:flutter/...`).
  3. Third-party packages (`package:flutter_riverpod/...`, `package:dio/...`).
  4. Project internal package imports (`package:fillbill_mobile/...`).
- Prefer `package:` imports over deep relative `../../` imports.

## 3. Widget Patterns & Construction
- **Immutability**: All custom widgets must be `immutable` and declare `const` constructors whenever possible.
- **Stateless Preference**: Prefer `ConsumerWidget` or `StatelessWidget`. Only use `ConsumerStatefulWidget` when managing local ephemeral controller state (e.g. `TextEditingController`, `AnimationController`, `FocusNode`).
- **Single Responsibility**: Break massive build trees into clean helper widgets or sub-components in `presentation/widgets/`.

## 4. Async Programming & Error Handling
- Always use `async/await` rather than raw `.then()` chains.
- Catch specific exceptions (`DioException`, `NetworkException`) before generic `catch (e)`.
- Never silently swallow exceptions in repositories or notifiers without logging or setting state error.

## 5. Null Safety & Defensive Programming
- Leverage sound null safety. Avoid force-unwrapping with `!` unless nullability has been explicitly validated in the immediate preceding line.
- Provide sensible defaults for JSON mapping with null coalescing (`?? ''`, `?? 0`).

## 6. Lints & Static Analysis
- Standard enforced rules derive from `package:flutter_lints/flutter.yaml`.
- Code must pass `flutter analyze` with 0 errors.
