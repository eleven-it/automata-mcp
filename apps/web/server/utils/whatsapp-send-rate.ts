import { takeMcpBudget } from './mcp-rate-limit'

/**
 * Per-connection cap on outbound WhatsApp sends (Evolution `/message/*`), to
 * reduce ban risk from runaway agents. Independent of the MCP per-minute
 * budgets in mcp-rate-limit.ts: those limit RPC volume; this limits messages
 * that actually reach WhatsApp.
 *
 * `NUXT_WHATSAPP_SEND_PER_MINUTE` — default 20, `0` turns the cap off.
 */
const DEFAULT_SENDS_PER_MINUTE = 20

let perMinute: number | undefined

function sendsPerMinute(): number {
  if (perMinute !== undefined) return perMinute
  const raw = String(useRuntimeConfig().whatsappSendPerMinute ?? '').trim()
  if (!raw) {
    perMinute = DEFAULT_SENDS_PER_MINUTE
    return perMinute
  }
  const parsed = Number(raw)
  perMinute = Number.isFinite(parsed) ? Math.max(0, Math.floor(parsed)) : DEFAULT_SENDS_PER_MINUTE
  return perMinute
}

/** `undefined` when the send may proceed; otherwise milliseconds until it fits. */
export async function whatsappSendBudgetWaitMs(instanceId: string): Promise<number | undefined> {
  const budget = sendsPerMinute()
  if (!budget) return undefined

  const refusal = await takeMcpBudget([{
    scope: 'connection',
    key: `wa-send:${instanceId}`,
    perMinute: budget,
    cost: 1,
  }])

  if (!refusal) return undefined
  return refusal.oversized ? 60_000 : refusal.retryAfterMs
}

export function refuseWhatsappSendRateLimited(waitMs: number): never {
  const retryAfter = Math.max(1, Math.ceil(waitMs / 1000))
  throw createError({
    statusCode: 429,
    statusMessage: `WhatsApp send rate limit: wait ${retryAfter}s before sending again (set NUXT_WHATSAPP_SEND_PER_MINUTE to adjust).`,
    message: `WhatsApp send rate limit: wait ${retryAfter}s before sending again.`,
    data: { retryAfter },
  })
}