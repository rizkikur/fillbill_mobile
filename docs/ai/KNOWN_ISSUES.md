# Known Issues & Technical Debt — FillBill Mobile

This document tracks known issues, technical debt, and potential edge-case regressions identified from codebase inspection.

## 1. Verified Issues & Historical Fixes
- **Issue #3: Login phone input accepted malformed lengths and stale OTP guidance implied a fixed code**
  - **Severity**: Medium (Authentication usability).
  - **Status**: Fixed in codebase.
  - **Evidence**: Login accepts only 9–13 national mobile digits after `+62`, normalizes pasted country/trunk prefixes, and clarifies OTPs are backend-generated while `123456` is only the demo PIN.

- **Issue #4: Returning from OTP left the previous verification state active**
  - **Severity**: Low (Authentication navigation).
  - **Status**: Fixed in codebase.
  - **Evidence**: Back navigation now cancels the OTP countdown and clears incomplete verification state while retaining the phone number on the previous screen.

- **Issue #1: Receipt Screen Displayed `ref_id` instead of Electricity Token PIN**
  - **Severity**: High (User Experience & Functional Defect).
  - **Status**: Fixed in codebase.
  - **Evidence**: On PLN Prepaid transactions, the receipt screen must display `serial_number` (e.g., `"3797-4760-0161-1083-4669"`), which represents the 20-digit token code. Previously, `ref_id` was erroneously referenced in the token box.
  - **Verification**: Current receipt implementation is in `lib/features/transactions/presentation/receipt_screen.dart`.

- **Issue #2: Token Product Catalog Displayed Before Customer ID Validation**
  - **Severity**: Medium (Workflow & Input Validation).
  - **Status**: Fixed / Enforced.
  - **Evidence**: In `lib/features/products/presentation/pln_transaction_screen.dart`, product denominations and inquiry are gated behind meter-number validation.

## 2. Technical Debt & Potential Regressions
- **TD-1: Biometrics on Web Platform**
  - **Severity**: Low
  - **Description**: `local_auth` throws unsupported platform errors if invoked on Flutter Web without `kIsWeb` guards.
  - **Status**: Mitigated via explicit platform checks in `BiometricService`.

- **Release gate: Production API endpoint**
  - **Severity**: Blocker before public release.
  - **Status**: Open. The production HTTPS endpoint has not been provisioned/confirmed. Flutter Release now requires an explicit HTTPS `API_BASE_URL`; Debug remains configured for local Laravel.
- **Release gate: Android app identity and signing**
  - **Severity**: Blocker before public release.
  - **Status**: Open. `com.xymetri.fillbill_mobile` is a development template. Release builds now require a final unique application ID and all signing variables.
- **Release gate: Staging and physical-device acceptance**
  - **Severity**: High.
  - **Status**: Open. Backend PostgreSQL concurrency checks are documented locally, but staging supplier/payment credentials, deployment behavior, and physical-device network recovery still need end-to-end acceptance.
- **TD-2: Documentation and contract drift**
  - **Severity**: Medium.
  - **Status**: Corrected for API endpoints, authentication, payment recovery, environment selection, and idempotency in `API_REFERENCE.md`, `APP_FLOW.md`, and `ENVIRONMENT.md`. Continue to update these documents when contracts change.
