import type { AnalysisStatus, Priority, SourceState } from '../domain/moderation'
const categoryLabels: Readonly<Record<string, string>> = {
  sexual: 'Nội dung tình dục', 'sexual/minors': 'Tình dục liên quan người chưa thành niên',
  harassment: 'Quấy rối', 'harassment/threatening': 'Quấy rối, đe dọa',
  hate: 'Thù ghét', 'hate/threatening': 'Thù ghét, đe dọa',
  illicit: 'Hướng dẫn hành vi trái pháp luật', 'illicit/violent': 'Hành vi trái pháp luật có yếu tố bạo lực',
  'self-harm': 'Tự gây hại', 'self-harm/intent': 'Ý định tự gây hại', 'self-harm/instructions': 'Hướng dẫn tự gây hại',
  violence: 'Bạo lực', 'violence/graphic': 'Bạo lực được mô tả trực diện'
}
export const categoryLabel = (code: string) => categoryLabels[code] ?? code
export const sourceLabel = (state: SourceState) => ({ CURRENT: 'Phiên bản hiện tại', EDITED: 'Nội dung đã chỉnh sửa', DELETED: 'Nội dung đã xóa', PARENT_DELETED: 'Bài viết gốc đã xóa', UNAVAILABLE: 'Nội dung không còn khả dụng', ANALYSIS_SUPERSEDED: 'Bản phân tích đã được thay thế' })[state]
export const sourceMessage = (state: SourceState) => ({ CURRENT: 'Đây là nội dung của phiên bản đã được phân tích.', EDITED: 'Nội dung đã được chỉnh sửa sau lần phân tích này. Kết quả thuộc phiên bản cũ; văn bản mới không được gắn với kết quả cũ.', DELETED: 'Nội dung đã bị xóa. Văn bản đã xóa không được hiển thị lại từ lịch sử AI.', PARENT_DELETED: 'Bài viết chứa bình luận này đã bị xóa. Văn bản bình luận không được hiển thị trong ngữ cảnh đã xóa.', UNAVAILABLE: 'Không lấy được nội dung gốc. Chưa có bằng chứng để kết luận nội dung đã bị xóa.', ANALYSIS_SUPERSEDED: 'Văn bản vẫn cùng fingerprint, nhưng bản phân tích này đã được thay thế. Xem kết quả hiện tại để đánh giá nội dung.' })[state]
export function reasonLabel(code: string) {
  if (code.startsWith('CATEGORY:')) return `Phát hiện: ${categoryLabel(code.slice('CATEGORY:'.length))}`
  if (code.startsWith('CATEGORY_UNAVAILABLE:')) return `Chưa đánh giá được: ${categoryLabel(code.slice('CATEGORY_UNAVAILABLE:'.length))}`
  if (code.startsWith('NOT_SCANNED:')) return providerError(code.slice('NOT_SCANNED:'.length))
  return ({ RANKING_INPUT_UNAVAILABLE: 'Thiếu tín hiệu để tính điểm theo cấu hình', PROVIDER_FLAGGED: 'AI gắn cờ nội dung', SEVERE_CATEGORY_OVERRIDE: 'Ưu tiên theo nhóm nghiêm trọng', NO_PROVIDER_FLAG_ADVISORY_ONLY: 'AI chưa gắn cờ vi phạm' } as Record<string, string>)[code] ?? code
}
export const analysisLabel = (value: AnalysisStatus) => ({ COMPLETED: 'Đã phân tích', FAILED: 'Lỗi phân tích', UNAVAILABLE: 'Chưa thể phân tích' })[value]
export const analysisSeverity = (value: AnalysisStatus) => ({ COMPLETED: 'success', FAILED: 'danger', UNAVAILABLE: 'warn' } as const)[value]
export const priorityLabel = (value: Priority | null) => value ? ({ LOW: 'Thấp', MEDIUM: 'Trung bình', HIGH: 'Cao' })[value] : '—'
export const prioritySeverity = (value: Priority) => ({ LOW: 'success', MEDIUM: 'warn', HIGH: 'danger' } as const)[value]
export const actionLabel = (value: string | null) => value === 'REVIEW' ? 'Cần Admin xem xét' : value === 'ALLOW' ? 'Chưa cần xem xét' : value === 'WARNING' ? 'Gợi ý cảnh báo' : 'Chưa có gợi ý'
export const score = (value: number | null) => value === null ? 'Không áp dụng' : value.toLocaleString('vi-VN', { maximumFractionDigits: 3 })
export const jobLabel = (value: string) => ({ QUEUED: 'Đang chờ', PROCESSING: 'Đang xử lý', COMPLETED: 'Hoàn tất', FAILED: 'Chưa hoàn tất', SUPERSEDED: 'Phiên bản cũ' } as Record<string, string>)[value] ?? value
export const probability = (value: number | undefined) => value === undefined ? '—' : value.toLocaleString('vi-VN', { maximumSignificantDigits: 6 })
export function providerError(code: string) {
  const extra: Record<string, string> = { MODEL_UNAVAILABLE: 'Model không tồn tại hoặc key chưa có quyền sử dụng', CIRVIA_RATE_LIMITED: 'Đã đạt ngân sách hoặc số lượt xử lý đồng thời của Cirvia', WORKER_OUTCOME_UNKNOWN: 'Worker bị gián đoạn; chưa có kết quả được lưu cho lần xử lý cuối' }
  if (extra[code]) return extra[code]
  return ({ DISABLED: 'AI đang tắt', MISSING_API_KEY: 'Chưa cấu hình API key', INVALID_CONFIGURATION: 'Cấu hình AI chưa hợp lệ', TIMEOUT: 'OpenAI hết thời gian chờ', AUTHENTICATION_ERROR: 'OpenAI từ chối thông tin xác thực', QUOTA_EXCEEDED: 'OpenAI đã hết hạn mức', RATE_LIMITED: 'OpenAI giới hạn tần suất', UPSTREAM_UNAVAILABLE: 'OpenAI tạm thời không khả dụng', NETWORK_ERROR: 'Backend không kết nối được OpenAI', INVALID_RESPONSE: 'OpenAI trả dữ liệu không hợp lệ', CLIENT_ERROR: 'Lỗi khi xử lý yêu cầu OpenAI', RESPONSE_TOO_LARGE: 'Phản hồi AI vượt giới hạn', INTERRUPTED: 'Phân tích bị gián đoạn', RETRY_EXHAUSTED: 'AI đã hết số lần thử', PROVIDER_FAILURE: 'Lỗi nhà cung cấp AI', INVALID_INPUT: 'Văn bản chưa hợp lệ để phân tích' } as Record<string, string>)[code] ?? `Lỗi AI: ${code}`
}
export const types = [{ label: 'Tất cả nội dung', value: '' }, { label: 'Bài viết', value: 'POST' }, { label: 'Bình luận', value: 'COMMENT' }]
export const statuses = [{ label: 'Tất cả trạng thái AI', value: '' }, ...(['COMPLETED', 'FAILED', 'UNAVAILABLE'] as const).map(value => ({ label: analysisLabel(value), value }))]
export const priorities = [{ label: 'Tất cả mức ưu tiên', value: '' }, ...(['LOW', 'MEDIUM', 'HIGH'] as const).map(value => ({ label: priorityLabel(value), value }))]
export const categories = [{ label: 'Tất cả nhóm vi phạm', value: '' }, ...Object.keys(categoryLabels).map(value => ({ label: categoryLabel(value), value }))]
export const scopes = [{ label: 'Phiên bản hiện tại', value: 'current' }, { label: 'Toàn bộ lịch sử', value: 'history' }]
export const orders = [{ label: 'Ưu tiên cao trước', value: 'PRIORITY_DESC' }, { label: 'Mới nhất trước', value: 'EVALUATED_AT_DESC' }]
