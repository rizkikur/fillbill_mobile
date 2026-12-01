# AI Agent Guidelines & Context for FillBill Mobile

This repository contains the Flutter mobile application (`fillbill_mobile`) and its Laravel API backend (`laravel-project`).

## Scope & Priority
- Primary Focus: `fillbill_mobile/` Flutter codebase.
- Knowledge Base: Read `fillbill_mobile/docs/ai/AI_CONTEXT.md` first before any modification or investigation.

## Golden Rules for AI Agents
1. **Never alter source code or configuration files** during analysis or documentation tasks.
2. **Never commit credentials, tokens, or private keys**. Use environment variables or mock configs.
3. **Respect Architectural Boundaries**:
   - Feature-first structure: `lib/features/<feature>/{data,domain,presentation}`.
   - Core foundations in `lib/core/{config,constants,network,security,theme,widgets}`.
   - App routing in `lib/app/router.dart` and bootstrapping in `lib/app/app.dart`.
4. **State Management**:
   - Use `flutter_riverpod` (StateNotifierProvider, Provider, StateProvider).
   - Never introduce alternative state management libraries (GetX, BLoC) without explicit authorization.
5. **Network & Offline Mockup**:
   - Base client is configured in `lib/core/network/dio_client.dart`.
   - Financial mutations must include Idempotency headers (`lib/core/network/idempotency_interceptor.dart`).
   - Honor `mockupModeProvider` for offline or prototype sessions.
6. **Testing & Verification**:
   - Run tests via `flutter test` inside `fillbill_mobile/`.
   - Never commit broken tests or lint errors.
7. **Documentation Maintenance**:
   - Always update relevant documents in `fillbill_mobile/docs/ai/` and update `CHANGELOG.md` upon modifying features.
