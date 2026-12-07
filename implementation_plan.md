# [TECH SPEC] [FEAT] Issue #43: Backend API Device Token FCM, Push Notification Real-Time, & Kotak Masuk Notifikasi (`E3-S1a`)
- **Target GitHub Issue:** `#43`
- **Branch Terkait:** `feature/issue-43-backend-fcm-notifications-inbox`
- **Traceability (`PRD.md`):** `[Covers: FR-26, RULE-11]`
- **Arsip Permanen:** `docs/specs/issue-43-feat-backend-fcm-notifications-inbox.md`

Revisi pasca Adversarial Plan Review (`C1`–`C3`, `W1`–`W4`, `N1`) telah diterapkan di arsip permanen (`docs/specs/issue-43-feat-backend-fcm-notifications-inbox.md`): hook post-commit eksplisit di jalur 409/commit, batas 10 token aktif + timeout HTTP, `INSERT IGNORE` + `affectedRows === 1` sebelum push, pencabutan token pasca-revokasi sesi, envelope `respondPaginated()`, serta backward-compatible service constructors.
