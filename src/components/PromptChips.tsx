const PROMPTS = ['올해 같이 했던 레이드', '고마웠던 순간', '내년에 같이 하고 싶은 것']

export default function PromptChips({ onPick }: { onPick: (text: string) => void }) {
  return (
    <div className="flex flex-wrap gap-2">
      {PROMPTS.map((p) => (
        <button key={p} type="button" className="btn-ghost rounded-full" onClick={() => onPick(p)}>
          {p}
        </button>
      ))}
    </div>
  )
}
