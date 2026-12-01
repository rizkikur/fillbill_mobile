# System Architecture — FillBill Mobile

## 1. Architectural Philosophy
FillBill Mobile adheres to **Clean Architecture** principles structured in a **Feature-First** layout. This separation isolates business logic from UI frameworks and transport layers, allowing comprehensive testability, clear boundary enforcement, and independent feature maintenance.

```mermaid
flowchart TD
    subgraph Presentation["Presentation Layer (Flutter & Riverpod)"]
        UI["Widgets & Screens (ConsumerWidget)"]
        Notifiers["StateNotifier / AsyncNotifier"]
        States["Immutable State Classes (Freezed / Equatable)"]
    end

    subgraph Domain["Domain Layer (Pure Dart)"]
        Entities["Business Entities"]
        ValueObjects["Value Objects & Enums"]
        RepoContracts["Repository Interfaces (Contracts)"]
    end

    subgraph Data["Data Layer (Infrastructure)"]
        RepoImpl["Repository Implementations"]
        DTOs["DTOs & JSON Serializers"]
        RemoteDS["Dio HTTP Client + Interceptors"]
        LocalDS["Secure Storage & SharedPreferences"]
    end

    UI --> Notifiers
    Notifiers --> States
    Notifiers --> RepoContracts
    RepoImpl ..|> RepoContracts
    RepoImpl --> RemoteDS
    RepoImpl --> LocalDS
    RepoImpl --> DTOs
    DTOs --> Entities
```

## 2. Layer Separation & Responsibilities

### 2.1 Domain Layer (`lib/features/<feature>/domain/`)
- Contains pure Dart definitions completely decoupled from Flutter UI code and third-party networking plugins.
- **Entities**: Business models representing core concepts (e.g., `UserEntity`, `ProductEntity`, `TransactionEntity`, `WalletEntity`).
- **Contracts**: Abstract repository interfaces defining the data operations required by the domain without dictating implementation details.

### 2.2 Data Layer (`lib/features/<feature>/data/`)
- Handles external data source interaction, serialization, and persistence.
- **Repositories**: Concrete implementations of domain repository contracts (e.g., `AuthRepositoryImpl`, `ProductRepositoryImpl`).
- **Data Transfer Objects (DTOs)**: Models containing `.fromJson()` and `.toJson()` logic to marshal network responses safely.
- **Interceptors**: Dio network interceptors handling auth headers, idempotency UUIDs, and mock responses.

### 2.3 Presentation Layer (`lib/features/<feature>/presentation/`)
- Contains UI elements and reactive state management:
  - **Screens**: Top-level page widgets registered in the router.
  - **Widgets**: Reusable, feature-specific visual components.
  - **Notifiers**: Riverpod `StateNotifier` or `Notifier` classes orchestrating UI events, error dispatching, and state mutation.

## 3. Dependency Injection with Riverpod
FillBill avoids service locators (like GetIt) in favor of declarative, compile-time safe Riverpod providers:
```mermaid
graph LR
    DioClientProvider["dioClientProvider"] --> AuthRepoProvider["authRepositoryProvider"]
    SecureStorageProvider["secureStorageServiceProvider"] --> AuthRepoProvider
    AuthRepoProvider --> AuthNotifierProvider["authNotifierProvider"]
    AuthNotifierProvider --> LoginScreen["LoginScreen / UI"]
```

## 4. Cross-Cutting Concerns
- **Core Configuration**: Located in `lib/core/config/` (`AppConfig`, `BrandConfig`) for runtime brand colors, base URLs, and timeout settings.
- **Security & Cryptography**: Hardware-backed keystore encapsulation in `SecureStorageService` and local biometric authentication via `BiometricService`.
- **Theme & Design System**: Unified design tokens in `AppColors`, `AppTheme`, and `AppTypography`.
- **Reusable Core Widgets**: In `lib/core/widgets/` (`AppButton`, `AppTextField`, `AppCard`, `LoadingOverlay`).
