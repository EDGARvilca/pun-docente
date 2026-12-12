<script setup lang="ts">
// Muestra el texto de Yachi con un markdown mínimo (negritas, cursivas, listas,
// títulos y código en línea). Se construye con nodos de Vue, nunca con v-html,
// así que lo que escriba la IA no puede inyectar HTML.
import { h, type VNode } from 'vue'

const props = defineProps<{ text: string }>()

function inline(s: string): (VNode | string)[] {
  const out: (VNode | string)[] = []
  const re = /(\*\*[^*\n]+\*\*|__[^_\n]+__|`[^`\n]+`|\*[^*\n]+\*|_[^_\n]+_)/g
  let last = 0
  for (const m of s.matchAll(re)) {
    if (m.index! > last) out.push(s.slice(last, m.index))
    const t = m[0]
    if (t.startsWith('**') || t.startsWith('__')) out.push(h('strong', { class: 'font-semibold' }, t.slice(2, -2)))
    else if (t.startsWith('`')) out.push(h('code', { class: 'rounded bg-elevated px-1 text-[0.9em]' }, t.slice(1, -1)))
    else out.push(h('em', t.slice(1, -1)))
    last = m.index! + t.length
  }
  if (last < s.length) out.push(s.slice(last))
  return out
}

function render(): VNode[] {
  const lines = props.text.replace(/\r/g, '').split('\n')
  const blocks: VNode[] = []
  let list: { ordered: boolean, items: string[] } | null = null
  let para: string[] = []
  const flushPara = () => {
    if (para.length) blocks.push(h('p', inline(para.join(' '))))
    para = []
  }
  const flushList = () => {
    if (list) {
      blocks.push(h(list.ordered ? 'ol' : 'ul',
        { class: list.ordered ? 'list-decimal pl-5 space-y-1' : 'list-disc pl-5 space-y-1' },
        list.items.map(i => h('li', inline(i)))))
    }
    list = null
  }
  for (const raw of lines) {
    const line = raw.trim()
    const ul = line.match(/^[-*•]\s+(.*)$/)
    const ol = line.match(/^\d+[.)]\s+(.*)$/)
    const hd = line.match(/^#{1,6}\s+(.*)$/)
    if (!line) { flushPara(); flushList(); continue }
    if (ul || ol) {
      flushPara()
      const ordered = !!ol
      if (!list || list.ordered !== ordered) { flushList(); list = { ordered, items: [] } }
      list.items.push((ul ?? ol)![1]!)
      continue
    }
    flushList()
    if (hd) { flushPara(); blocks.push(h('p', { class: 'font-semibold' }, inline(hd[1]!))); continue }
    para.push(line)
  }
  flushPara(); flushList()
  return blocks
}
</script>

<template>
  <div class="space-y-2 break-words">
    <component :is="() => render()" />
  </div>
</template>
