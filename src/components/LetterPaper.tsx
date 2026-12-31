import type { CSSProperties } from 'react'
import { clampChars, countChars } from '../lib/errors'

export const MAX_LENGTH = 500

export default function LetterPaper({ value, onChange, label, art, style }: { value: string; onChange: (v: string) => void; label: string; art?: string; style?: CSSProperties }) {
  return (
    <div>
      <div className={art ? 'themed overflow-hidden rounded-xl border-2 shadow-lg' : ''} style={style}>
        <textarea
          aria-label={label}
          className={`field lined min-h-52 resize-y ${art ? 'rounded-none border-0' : ''}`}
          value={value}
          onChange={(e) => onChange(clampChars(e.target.value, MAX_LENGTH))}
        />
        {art && <img className="h-36 w-full object-cover object-[center_75%]" src={art} alt="" />}
      </div>
      <p className="text-right text-xs">{countChars(value)}/{MAX_LENGTH}</p>
    </div>
  )
}
