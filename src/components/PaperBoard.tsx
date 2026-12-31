import { useState } from 'react'
import type { InboxLetter } from '../lib/types'

const PAPERS = ['bg-paper', 'bg-[#fdeeb0]', 'bg-[#fbe3dc]', 'bg-[#e3f0d8]', 'bg-[#dfeaf6]']
const TILTS = ['-rotate-2', 'rotate-1', 'rotate-2', '-rotate-1']
const PINS = ['📌', '⭐', '❄️', '🌱']

const paperOf = (l: InboxLetter, i: number) => (l.toAll ? 'bg-[#f7e3b0]' : PAPERS[i % PAPERS.length])

export default function PaperBoard({ name, letters }: { name: string; letters: InboxLetter[] }) {
  const [open, setOpen] = useState<number | null>(null)
  const current = open === null ? null : letters[open]

  return (
    <>
      <section className="rounded-2xl border-8 border-[#6b4423] bg-[#173a4a] p-3 shadow-2xl">
        <h2 className="py-2 text-center text-lg font-extrabold text-gold">✨ {name}님의 롤링페이퍼 ✨</h2>
        <ul className="columns-2 gap-3 pt-2">
          {letters.map((l, i) => (
            <li key={l.id} className="mb-4 break-inside-avoid">
              <button
                type="button"
                className={`relative block w-full rounded-sm px-3 pt-5 pb-3 text-left text-sm text-ink shadow-lg ${paperOf(l, i)} ${TILTS[i % TILTS.length]}`}
                onClick={() => setOpen(i)}
              >
                <span aria-hidden className="absolute -top-2 left-1/2 -translate-x-1/2 text-lg">{PINS[i % PINS.length]}</span>
                {l.toAll && <span className="mb-1 block text-xs font-bold text-stamp">길드 모두에게</span>}
                <span className="line-clamp-8 whitespace-pre-wrap break-words">{l.body}</span>
                <span className="mt-2 block text-right text-xs font-bold">from {l.fromName}</span>
              </button>
            </li>
          ))}
        </ul>
        <img className="art h-28 border-2 border-edge/60" src="/art/lantern.webp" alt="" />
      </section>

      {current && (
        <div className="fixed inset-0 z-10 flex items-center justify-center bg-black/70 p-5" onClick={() => setOpen(null)}>
          <div
            role="dialog"
            aria-label={`${current.fromName}의 편지`}
            className={`max-h-[80dvh] w-full max-w-sm overflow-y-auto rounded-lg p-6 text-ink shadow-2xl ${paperOf(current, open!)}`}
            onClick={(e) => e.stopPropagation()}
          >
            <p className="lined whitespace-pre-wrap break-words">{current.body}</p>
            <p className="mt-3 text-right font-bold">from {current.fromName}</p>
            <button type="button" className="btn-ghost mt-4 w-full" onClick={() => setOpen(null)}>닫기</button>
          </div>
        </div>
      )}
    </>
  )
}
