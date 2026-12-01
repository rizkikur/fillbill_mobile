---
name: bug-investigation
description: Standardized investigation workflow for tracking, reproducing, and fixing bugs in FillBill Mobile.
---

# Bug Investigation Skill for FillBill Mobile

When debugging reported issues:
1. **Trace Network & Interceptors**:
   - Check if the issue stems from `DioClient`, `AuthInterceptor`, or `IdempotencyInterceptor`.
   - Verify if `mockupModeProvider` is enabled or disabled.
2. **Examine State Flow**:
   - Check the relevant Riverpod `StateNotifier` for unexpected state mutations or unhandled exceptions.
3. **Verify UI Logic & Formatters**:
   - Ensure input regex checks (such as PLN meter 11-12 digits) precede catalog rendering.
   - For receipt issues, confirm data fields match the contract (`serial_number` vs `ref_id`).
4. **Check Known Issues**:
   - Consult `fillbill_mobile/docs/ai/KNOWN_ISSUES.md` to check if the defect has prior history or technical debt.
