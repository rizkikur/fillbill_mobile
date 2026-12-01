---
name: feature-development
description: Guides the implementation of new features or screens according to FillBill Mobile Clean Architecture.
---

# Feature Development Skill for FillBill Mobile

Follow this exact sequence when implementing or modifying features:
1. **Domain Layer First**:
   - Define business entities in `lib/features/<feature>/domain/entities/`.
   - Define abstract repository contracts in `lib/features/<feature>/domain/repositories/`.
2. **Data Layer**:
   - Implement DTOs with `.fromJson()` in `lib/features/<feature>/data/models/`.
   - Implement the repository in `lib/features/<feature>/data/repositories/`.
   - Register endpoints in `lib/core/constants/api_endpoints.dart`.
3. **Presentation Layer**:
   - Create StateNotifier in `lib/features/<feature>/presentation/notifiers/`.
   - Build UI screens adhering to `AppTheme`, `AppColors`, and shared `AppButton`/`AppTextField`.
   - Add routes in `lib/app/router.dart`.
4. **Verification**:
   - Run `flutter test` and `flutter analyze` to ensure 0 lint errors.
