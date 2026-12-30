import { clampChars, countChars } from '../lib/errors'

export const MAX_LENGTH = 500

export default function LetterPaper({ value, onChange, label }: { value: string; onChange: (v: string) => void; label: string }) {
  return (
    <div>
      <textarea
        aria-label={label}
        className="field min-h-48 resize-y bg-paper leading-8"
        value={value}
        onChange={(e) => onChange(clampChars(e.target.value, MAX_LENGTH))}
      />
      <p className="text-right text-xs">{countChars(value)}/{MAX_LENGTH}</p>
    </div>
  )
}
