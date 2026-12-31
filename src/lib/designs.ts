import type { CSSProperties } from 'react'

export const DESIGNS = [
  { id: 'snow', label: '눈 내리는 아크라시아' },
  { id: 'stars', label: '별빛 밤하늘' },
  { id: 'snowman', label: '모코코와 눈사람' },
  { id: 'wish', label: '새해 소망 편지' },
  { id: 'lantern', label: '따뜻한 겨울 랜턴' },
  { id: 'sunrise', label: '모코코 새해 일출' },
] as const

export type DesignId = (typeof DESIGNS)[number]['id']

export const artOf = (design: string) => `/art/${DESIGNS.some((d) => d.id === design) ? design : 'snow'}.webp`
export const paperOf = (design: string) =>
  ({
    stars: 'bg-[#1d3158] text-paper',
    snowman: 'bg-[#f4e3c4] text-ink',
    wish: 'bg-[#fbf0d4] text-ink',
    lantern: 'bg-[#f7dfb4] text-ink',
    sunrise: 'bg-[#f6e3ea] text-ink',
  })[design] ?? 'bg-paper text-ink'

/** 편지지 전체에 입히는 색. [바탕, 글자, 테두리, 입력칸, 줄, 강조, 버튼 위, 버튼 아래, 버튼 글자] */
const THEMES: Record<DesignId, string[]> = {
  snow: ['#eef4f8', '#27415a', '#a9c3d6', '#fbfdff', '#cfdfea', '#2f6f9f', '#ffffff', '#b9d6ea', '#1d3a55'],
  stars: ['#172a52', '#f4ecd2', '#c9a75c', '#0f1f40', '#33487a', '#f1cf87', '#f7dc99', '#c9973f', '#2b1d05'],
  snowman: ['#ecdcbc', '#4a2f17', '#a9774a', '#fbf4e3', '#d9c39a', '#8a4b22', '#c98a55', '#96592b', '#fff8ea'],
  wish: ['#fbf1d6', '#5a3d0c', '#d3a84c', '#fffaf0', '#ead9ab', '#9a6a08', '#f6dc8f', '#d7a63a', '#3d2a04'],
  lantern: ['#f6d9a6', '#4d2606', '#c9822f', '#fdebc8', '#e6bd7a', '#a34a06', '#e98f34', '#b95f12', '#fff6e6'],
  sunrise: ['#f8e4ec', '#4b2a55', '#c99bc0', '#fff6fa', '#e9cddd', '#a2457a', '#f7a8a0', '#c46fa0', '#ffffff'],
}
const VARS = ['--t-paper', '--t-ink', '--t-edge', '--t-field', '--t-line', '--t-accent', '--t-btn1', '--t-btn2', '--t-btntext']

export const themeOf = (design: DesignId) =>
  Object.fromEntries(THEMES[design].map((v, i) => [VARS[i], v])) as CSSProperties
