import { clampChars, countChars } from '../lib/errors'

export const MAX_LENGTH = 500

export default function LetterPaper({ value, onChange, label, art }: { value: string; onChange: (v: string) => void; label: string; art?: string }) {
  return (
    <div>
      <div className={art ? 'overflow-hidden rounded-xl border-2 border-(--t-edge) bg-(--t-field) shadow-lg' : ''}>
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
