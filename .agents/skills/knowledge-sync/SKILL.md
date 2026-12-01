---
name: knowledge-sync
description: Routine to synchronize and update the AI knowledge base after codebase modifications.
---

# Knowledge Base Synchronization Skill

Whenever codebase modifications, new features, or refactors occur:
1. Update `fillbill_mobile/docs/ai/CODE_MAP.md` if files or classes are added, renamed, or deleted.
2. Update `fillbill_mobile/docs/ai/API_REFERENCE.md` if endpoints or DTO contracts change.
3. Update `fillbill_mobile/docs/ai/CHANGELOG.md` with a summary of changes.
4. Record any new architecture choices in `fillbill_mobile/docs/ai/DECISIONS.md`.
