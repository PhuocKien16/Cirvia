# 0044 — T31.8 nâng cấp AI và đề xuất audit cho phân tích lại

Ngày20/11/2026. A–F được giao trực tiếp trong prompt T31.8. **Owner đã duyệt V18: “Duyệt V18, áp dụng sau backup” trong phiên T31.8.** Chỉ áp dụng main sau kiểm thử DB riêng, backup/checksum và restore xác minh. Trạng thái áp dụng thực tế ghi trong báo cáo hoàn tất.

Audit: [pipeline thực tế](../../../docs/ai/CIRVIA_AI_CURRENT_WORKFLOW.md). MainV17 có hai bảng moderation V13 thật, không có bảng audit/admin-reanalysis, enforcement decision hay appeal. T26 chỉ có policy thuần. Phê duyệt V13/V15/V16/V17 trước đây không bao gồm V18.

## Phần triển khai độc lập, không cần schema

B: giữ outbox transactional, bounded provider retries, bảo toàn kết quả thật khi lưu lỗi để thử lưu lại, giới hạn nhận lại lease/cost, hiển thị rõ chưa persist. C: giải thích LOW/MEDIUM/HIGH bằng category flags/rule version; không tự đặt thang phần trăm hoặc bật ranking chưa hiệu chỉnh. D: queue/KPI từ jobs thật, model/date filters, detail scores và nguồn/Reports navigation hiện có. E: Test Lab ADMIN, text tổng hợp≤3000 UTF-16 units, UUID retry/rate/concurrency limits, cùng provider/model hiện có, không ghi production moderation history hoặc tạo nội dung/penalty/notification. F: tests/evaluation/doc tiếng Việt.

Không thêm provider/model trả phí hoặc image/video/audio pipeline. Không đọc Chat/voice/private Stories hoặc mở rộng quyền private media. Không backfill/reclassify lịch sử tự động, không enforcement mới. Không Android build/run/clean.

## V18 cần duyệt riêng: moderation_admin_requests

Nút Admin “Phân tích lại” cần ghi **ai yêu cầu, khi nào, job/analysis nào, lý do và UUID** trong cùng transaction requeue. V13 không có các cột đó; không nhét actor/audit vào category_scores, reasonCodes của model hoặc ruleVersion. Test Lab không cần bảng này và vẫn triển khai độc lập.

Đề xuất đúng **một bảng mới**, không ALTER/backfill các bảng hiện hữu:

```sql
CREATE TABLE moderation_admin_requests (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  requested_by_id BIGINT NOT NULL,
  client_request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  job_id BIGINT NOT NULL,
  source_analysis_id BIGINT NULL,
  source_fingerprint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  action_type VARCHAR(20) NOT NULL,
  reason_code VARCHAR(32) NOT NULL,
  attempt_baseline INT NOT NULL,
  requested_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CONSTRAINT fk_mod_request_actor FOREIGN KEY (requested_by_id) REFERENCES users(id) ON DELETE RESTRICT,
  CONSTRAINT fk_mod_request_job FOREIGN KEY (job_id) REFERENCES moderation_jobs(id) ON DELETE RESTRICT,
  CONSTRAINT fk_mod_request_analysis FOREIGN KEY (source_analysis_id) REFERENCES moderation_analyses(id) ON DELETE RESTRICT,
  CONSTRAINT uq_mod_admin_request UNIQUE (requested_by_id,client_request_id),
  CONSTRAINT chk_mod_request_action CHECK (action_type='REANALYZE'),
  CONSTRAINT chk_mod_request_reason CHECK (reason_code IN ('RETRY_FAILURE','REVIEW_AGAIN')),
  CONSTRAINT chk_mod_request_baseline CHECK (attempt_baseline>=0),
  INDEX idx_mod_request_job (job_id,requested_at,id),
  INDEX idx_mod_request_actor (requested_by_id,requested_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
```

Không raw text/media/key/JWT, không bảng TEST analysis. Chỉ FK đến users/jobs/analysis hiện có; service xác minh source_analysis_id thuộc job, fingerprint/model/rule hiện tại và actor ADMIN ACTIVE. Không client-supplied actor/target/model hoặc bulk IDs.

### Hợp đồng hành vi sau duyệt

- `POST /api/v1/admin/moderation/jobs/{id}/retry`: clientRequestId UUID, expectedAttemptCount, reasonCode. Request strict; cooldown và giới hạn3 yêu cầu/Admin/giờ, global provider budget như pipeline. Không đổi model hoặc policy qua API.
- Job lock, kiểm quyền/source/fingerprint/config mới; deleted/parent-deleted từ chối, HIDDEN theo quyền ADMIN sẵn có. QUEUED/PROCESSING hoặc đang chờ persist từ chối để tránh double charge. Expected attempt lệch→409.
- Ghi audit + requeue trong cùng transaction, submit AFTER_COMMIT; exact UUID/intent replay trả cùng request, không enqueue/call thêm. UUID khác khi job đang chạy→409. Không xóa history/attempt cũ.
- attempt_baseline giữ số claim tại yêu cầu; tối đa2 claim tự động bổ sung mỗi chu kỳ được Admin duyệt, số attempt lịch sử tiếp tục tăng, không reset và không đụng unique(job,attempt). Mỗi claim provider tối đa2 HTTP attempts; không hứa exactly-once provider billing qua crash/DB outage.
- `GET /api/v1/admin/moderation/jobs/{id}/requests`: audit phân trang metadata actorId/time/reason/status job thực; không source text/email. UI hiển thị retry/audit chỉ sau khi Backend/schema hỗ trợ, không fake success.

### Apply/rollback và dữ liệu cũ

V18 chỉ CREATE TABLE và indexes/FKs trên bảng mới, không sửa V1–V17, không thay quyền hay dữ liệu cũ, không DML/backfill main. Kiểm vendor/schema version và duplicate migration trước tạo file thật. Test trên schema riêng có V17, so snapshot dữ liệu cũ; nếu owner duyệt áp dụng main thì backup/checksum/restore xác minh trước apply + Flyway validate/replay/preservation.

MySQL DDL có implicit commit. Trước ghi audit có thể gỡ code/review DROP bảng mới nếu được duyệt; sau khi có audit rows ưu tiên forward fix hoặc backup/restore được owner duyệt, không tự xóa audit hay sửa Flyway history. Restore có thể mất writes sau backup, phải được chốt khi thực sự cần; không hứa rollback transaction cho DDL.

Việc duyệt bảng audit này **không** duyệt enforcement/appeals/notifications mới, numeric weights/calibration, private Chat/Stories moderation hoặc paid model/service. Các phần đó nằm ngoài T31.8 safe scope.
