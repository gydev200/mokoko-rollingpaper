import { useState } from 'react'
import { artOf, themeOf } from '../lib/designs'
import type { InboxLetter } from '../lib/types'

const TILTS = ['-rotate-2', 'rotate-1', 'rotate-2', '-rotate-1']
const PINS = ['📌', '⭐', '❄️', '🌱']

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
                className={`relative block w-full rounded-md p-2 pb-3 text-left text-sm shadow-lg themed ${TILTS[i % TILTS.length]}`}
                style={themeOf(l.design)}
                onClick={() => setOpen(i)}
              >
                <span aria-hidden className="absolute -top-2 left-1/2 -translate-x-1/2 text-lg">{PINS[i % PINS.length]}</span>
                <img className="mb-2 aspect-[4/3] w-full rounded object-cover" src={artOf(l.design)} alt="" />
                {l.toAll && <span className="mb-1 block text-xs font-bold text-(--t-accent)">길드 모두에게</span>}
                {l.photo && (
                  <img className="mx-auto mb-2 h-20 w-20 rotate-3 border-4 border-white object-cover shadow-md" src={l.photo} alt="첨부한 사진" />
                )}
                <span className="line-clamp-8 whitespace-pre-wrap break-words">{l.body}</span>
                <span className="mt-2 block text-right text-xs font-bold">from {l.fromName}</span>
              </button>
            </li>
          ))}
        </ul>
      </section>

      {current && (
        <div className="fixed inset-0 z-10 flex items-center justify-center bg-black/70 p-5" onClick={() => setOpen(null)}>
          <div
            role="dialog"
            aria-label={`${current.fromName}의 편지`}
            className={`max-h-[80dvh] w-full max-w-sm overflow-y-auto rounded-lg p-5 shadow-2xl themed`}
            style={themeOf(current.design)}
            onClick={(e) => e.stopPropagation()}
          >
            <img className="art mb-3" src={artOf(current.design)} alt="" />
            <p className="lined whitespace-pre-wrap break-words">{current.body}</p>
            {current.photo && <img className="mx-auto mt-3 max-h-64 border-8 border-white object-contain shadow-lg" src={current.photo} alt="첨부한 사진" />}
            <p className="mt-3 text-right font-bold">from {current.fromName}</p>
            <button type="button" className="btn-ghost mt-4 w-full" onClick={() => setOpen(null)}>닫기</button>
          </div>
        </div>
      )}
    </>
  )
}
