export interface OptionPublic { id: string, label: string, body: string }
export interface OptionFeedback { id: string, label: string, is_correct: boolean, explanation: string | null, error_type: string | null }
export interface Feedback {
  correct_option_id: string
  options: OptionFeedback[]
  source: { title: string, publisher: string, url: string | null, ref: string | null } | null
}
export interface SessionItem {
  id: string
  context: string | null
  stem: string
  section: { slug: string, name: string }
  topic: string | null
  options: OptionPublic[]
  answer: null | { option_id: string, attempt_id: string, error_tag: string | null, is_correct?: boolean, feedback?: Feedback }
}
export interface SectionReport { section: string, slug: string, total: number, correct: number, points: number, max_points: number }
export interface SessionReport { total: number, answered: number, correct: number, avg_seconds: number | null, by_section: SectionReport[] }
export interface SessionData {
  id: string
  kind: 'diagnostic' | 'practice' | 'review' | 'mock'
  status: 'active' | 'finished' | 'abandoned'
  started_at: string
  time_limit_seconds: number | null
  server_now: string
  report: SessionReport | null
  items: SessionItem[]
}
export interface ProjectedScore {
  program: string, max_score: number, pass_score: number, score: number, low: number, high: number,
  attempts: number, evidence: 'limitada' | 'media' | 'buena',
  sections: { slug: string, name: string, attempts: number, p_correct: number, points: number, max_points: number }[]
}
export const KIND_LABEL: Record<SessionData['kind'], string> = {
  diagnostic: 'Diagnóstico', practice: 'Práctica', review: 'Repaso', mock: 'Simulacro',
}
export const ERROR_TAGS = [
  { value: 'lectura', label: 'No leí bien el caso' },
  { value: 'concepto', label: 'No dominaba el concepto' },
  { value: 'norma', label: 'No conocía la norma o el documento' },
  { value: 'distractor', label: 'Elegí la opción "más bonita"' },
  { value: 'tiempo', label: 'Me faltó tiempo' },
  { value: 'otro', label: 'Otro motivo' },
] as const

export interface JourneyTopic {
  id: string, name: string, section: string, section_slug: string, exam_pct: number,
  items: number, attempts: number, mastery: number,
  evidence: 'sin datos' | 'limitada' | 'media' | 'buena', last_at: string | null
}
export interface Journey {
  streak: number, daily_minutes: number, minutes_today: number,
  week: { day: string, minutes: number }[],
  active_session: { id: string, kind: SessionData['kind'], answered: number, total: number } | null
  topics: JourneyTopic[]
}
/** Nivel de dominio legible a partir de la probabilidad estimada de acierto */
export function masteryLevel(t: Pick<JourneyTopic, 'attempts' | 'mastery'>) {
  if (t.attempts === 0) return { label: 'Sin empezar', color: 'neutral' as const, step: 0 }
  if (t.mastery >= 0.8) return { label: 'Dominado', color: 'success' as const, step: 3 }
  if (t.mastery >= 0.6) return { label: 'En camino', color: 'primary' as const, step: 2 }
  return { label: 'Por reforzar', color: 'warning' as const, step: 1 }
}
