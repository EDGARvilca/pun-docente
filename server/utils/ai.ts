import Anthropic from '@anthropic-ai/sdk'

/**
 * Proveedores de IA intercambiables para el tutor.
 * - gemini (por defecto en la beta): nivel gratuito de Google AI Studio.
 *   Ojo: en el nivel gratuito Google puede usar los mensajes para mejorar sus productos;
 *   por eso al tutor nunca se le envían datos personales (solo la pregunta y el texto del docente).
 * - anthropic: Claude, para cuando haya presupuesto (mejor calidad).
 */
export type ChatMsg = { role: 'user' | 'assistant', content: string }
export type Usage = { input: number, output: number, cacheRead: number }
export type AiEvent = { type: 'text', text: string } | { type: 'refusal' } | { type: 'done', usage: Usage }

export interface AiRequest {
  provider: string
  model: string
  apiKey: string
  system: string
  messages: ChatMsg[]
  maxTokens: number
  signal: AbortSignal
}

export function streamAi(req: AiRequest): AsyncGenerator<AiEvent> {
  if (req.provider === 'anthropic') return streamAnthropic(req)
  if (req.provider === 'gemini') return streamGemini(req)
  throw new Error(`Proveedor de IA desconocido: ${req.provider}`)
}

async function* streamAnthropic(req: AiRequest): AsyncGenerator<AiEvent> {
  const client = new Anthropic({ apiKey: req.apiKey, maxRetries: 1, timeout: 60_000 })
  const stream = client.beta.messages.stream({
    model: req.model,
    max_tokens: req.maxTokens,
    system: [{ type: 'text', text: req.system, cache_control: { type: 'ephemeral' } }],
    output_config: { effort: 'low' },
    betas: ['server-side-fallback-2026-07-01'],
    fallbacks: 'default',
    messages: req.messages,
  }, { signal: req.signal })
  for await (const ev of stream) {
    if (ev.type === 'content_block_delta' && ev.delta.type === 'text_delta') yield { type: 'text', text: ev.delta.text }
  }
  const final = await stream.finalMessage()
  if (final.stop_reason === 'refusal') yield { type: 'refusal' }
  const u = final.usage
  yield {
    type: 'done',
    usage: { input: u.input_tokens + (u.cache_creation_input_tokens ?? 0), output: u.output_tokens, cacheRead: u.cache_read_input_tokens ?? 0 },
  }
}

async function* streamGemini(req: AiRequest): AsyncGenerator<AiEvent> {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(req.model)}:streamGenerateContent?alt=sse`
  const res = await fetch(url, {
    method: 'POST',
    signal: AbortSignal.any([req.signal, AbortSignal.timeout(60_000)]),
    headers: { 'content-type': 'application/json', 'x-goog-api-key': req.apiKey },
    body: JSON.stringify({
      systemInstruction: { parts: [{ text: req.system }] },
      contents: req.messages.map(m => ({ role: m.role === 'assistant' ? 'model' : 'user', parts: [{ text: m.content }] })),
      generationConfig: { maxOutputTokens: req.maxTokens },
    }),
  })
  if (!res.ok || !res.body) throw new Error(`gemini ${res.status}`)

  const usage: Usage = { input: 0, output: 0, cacheRead: 0 }
  let blocked = false
  let buf = ''
  const decoder = new TextDecoder()
  for await (const chunk of res.body as unknown as AsyncIterable<Uint8Array>) {
    buf += decoder.decode(chunk, { stream: true })
    let idx
    while ((idx = buf.indexOf('\n')) >= 0) {
      const line = buf.slice(0, idx).trim()
      buf = buf.slice(idx + 1)
      if (!line.startsWith('data:')) continue
      let data: any
      try { data = JSON.parse(line.slice(5)) } catch { continue }
      if (data.promptFeedback?.blockReason) blocked = true
      for (const c of data.candidates ?? []) {
        if (c.finishReason === 'SAFETY' || c.finishReason === 'PROHIBITED_CONTENT') blocked = true
        for (const p of c.content?.parts ?? []) {
          if (typeof p.text === 'string' && !p.thought) yield { type: 'text', text: p.text }
        }
      }
      if (data.usageMetadata) {
        usage.input = data.usageMetadata.promptTokenCount ?? usage.input
        usage.output = (data.usageMetadata.candidatesTokenCount ?? 0) + (data.usageMetadata.thoughtsTokenCount ?? 0)
        usage.cacheRead = data.usageMetadata.cachedContentTokenCount ?? 0
      }
    }
  }
  if (blocked) yield { type: 'refusal' }
  yield { type: 'done', usage }
}
