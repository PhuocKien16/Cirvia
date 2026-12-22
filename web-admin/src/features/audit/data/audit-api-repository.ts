import { httpClient } from '@/core/http/client'
import { apiOnly, invalid, nonNegative, positive, record, optionalText } from '@/shared/data/content-api'
import { actions, targets, type AuditEvent, type AuditQuery, type AuditRepository } from '../domain/audit'

const path = '/admin/audit-events'

function parseEvent(row: unknown): AuditEvent {
  if (!record(row) || typeof row.eventKey !== 'string' || !row.eventKey ||
    typeof row.occurredAt !== 'string' || !Number.isFinite(Date.parse(row.occurredAt)) ||
    typeof row.eventSource !== 'string' || !positive(row.actorId) || !positive(row.targetId) ||
    typeof row.actionType !== 'string' || !Object.prototype.hasOwnProperty.call(actions, row.actionType) ||
    typeof row.targetType !== 'string' || !Object.prototype.hasOwnProperty.call(targets, row.targetType)) return invalid()

  const actor = row.actor
  if (actor != null && (!record(actor) || actor.id !== row.actorId || typeof actor.displayName !== 'string')) return invalid()
  const id = (v: unknown) => v == null ? null : positive(v) ? v : invalid()
  return {
    eventKey: row.eventKey, auditId: id(row.auditId), eventSource: row.eventSource,
    actorId: row.actorId, actor: actor == null ? null : {
      id: row.actorId, displayName: actor.displayName as string, avatarId: optionalText(actor.avatarId)
    },
    actionType: row.actionType as AuditEvent['actionType'],
    targetType: row.targetType as AuditEvent['targetType'], targetId: row.targetId,
    occurredAt: row.occurredAt, previousState: optionalText(row.previousState),
    newState: optionalText(row.newState), reason: optionalText(row.reason),
    relatedType: optionalText(row.relatedType), relatedId: id(row.relatedId),
    correlationId: optionalText(row.correlationId)
  }
}

export class AuditApiRepository implements AuditRepository {
  async list(params: AuditQuery) {
    apiOnly()
    const { data } = await httpClient.get<unknown>(path, { params })
    if (!record(data) || data.number !== params.page || data.size !== params.size ||
      !nonNegative(data.totalElements) || !nonNegative(data.totalPages) ||
      data.totalPages !== Math.ceil(data.totalElements / params.size) ||
      !Array.isArray(data.content) || data.content.length > params.size) return invalid()
    const content = data.content.map(parseEvent)
    if (new Set(content.map(row => row.eventKey)).size !== content.length) return invalid()
    return { number: params.page, size: params.size, totalPages: data.totalPages, totalElements: data.totalElements, content }
  }

  async detail(key: string) {
    apiOnly()
    const { data } = await httpClient.get<unknown>(path + '/' + encodeURIComponent(key))
    const event = parseEvent(data)
    return event.eventKey === key ? event : invalid()
  }
}
