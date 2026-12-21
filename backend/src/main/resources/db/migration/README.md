# Trách nhiệm

V1–V5 là migrations chung. V6 nằm tại `db/vendor/mysql` và
`db/vendor/mariadb`; `FlywayMigrationConfiguration` chọn đúng một location
theo metadata server thực tế, kể cả khi Connector/J nối MariaDB.
Nội dung V6 MySQL được giữ nguyên khi chuyển vị trí, nên checksum đã áp dụng
không thay đổi. Không đặt lại V6 vào location chung vì sẽ trùng version.

Không sửa migration đã chạy. Không tự repair hoặc tắt validate khi startup.
Database có failed V6 cần backup, kiểm tra schema không có thay đổi dở dang,
rồi repair một lần với đúng vendor location; xem quyết định 0007 và hướng dẫn
Windows. Locations Flyway được tùy chỉnh hoàn toàn phải tự bao gồm vendor
location tương ứng.

V7 stores friend notifications; V8 stores directional blocks. New V9 creates
saved_posts only (UNIQUE user/post, list index, RESTRICT FKs); see decision 0013.
Task 14 verified V1–V9 on separate MySQL databases. Primary dev already had
V1–V10 applied before Tasks 17–18. On 15/11/2026, the user explicitly approved
V11 and deployment. V11 adds only password_reset_requests; its approved bytes
were moved unchanged from proposed into this location and applied successfully.
All five users and 40 session rows matched their fingerprints after migration.
The original PROPOSED comment in V11 is retained to preserve its checksum;
it does not describe the current deployment status. See decision 0016 and the
Task 17–18 execution report. Future main-schema migrations require their own
explicit approval; never edit an applied migration or Flyway history.

V13 creates only moderation_jobs and moderation_analyses using the DDL reviewed in ADR 0028.
The owner explicitly approved “Duyệt V13 và áp dụng sau backup” on 18/11/2026. A full dump was
verified before Flyway applied V13 to local cirvia; Flyway validated V1–V13 afterward. No V14,
enforcement/appeal tables or changes to existing content were included. Evidence/backup path
and the durable pipeline are documented in decision 0033 and the FIX-T25B report.

V15 adds reaction_type to post_likes (existing rows default to LIKE) and creates comment_reactions, with the
reviewed constraints/indexes. Owner explicitly approved “Duyệt V15 và áp dụng sau backup” on 19/11/2026.
The approved SQL bytes from ADR 0039 were copied unchanged, first validated on a restored isolated database,
then applied to cirvia after a fresh verified full backup on E. Flyway validated V1–V15. All 26 legacy Like pairs,
created_at values and previous table row counts remained unchanged. The PROPOSED comments in the SQL record
the review artifact and remain unchanged to preserve the applied checksum. Evidence: .guard/t31/live-migration.json,
backup-manifest.json and project/docs/reports/t31-reactions-emoji.md. Do not edit/repair an applied migration.
