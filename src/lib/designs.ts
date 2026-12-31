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
