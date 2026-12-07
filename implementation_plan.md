# [TECH SPEC] [FEAT] Issue #45: Mobile Flutter Sinkronisasi Device Token FCM, Badge App Bar, Notification Inbox, & Deep-Link Navigasi (`E3-S1b`)
- **Target GitHub Issue:** `#45`
- **Branch Terkait:** `feature/issue-45-mobile-fcm-notifications-inbox`
- **Traceability (`PRD.md`):** `[Covers: FR-26, RULE-10, RULE-11, RULE-15]`
- **Arsip Permanen:** `docs/specs/issue-45-feat-mobile-fcm-notifications-inbox.md`

Revisi pasca Adversarial Plan Review (`F1`–`F7`) diterapkan: holder `beforeLogoutCallback` + timeout 3 detik pada `AuthSessionCubit.logout()`, `_seq` guard & 15s cooldown `UnreadNotificationsCubit`, token sync deduplication, whitelist kanonik `resolveNotificationTargetRoute()`, kebijakan tab *Belum Dibaca*, skeleton `surfaceWarmPaper`, serta langkah implementasi *Bottom-Up*.
