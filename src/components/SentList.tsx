import { useState } from 'react'
import type { SentLetter } from '../lib/types'
import LetterPaper from './LetterPaper'
import { artOf } from '../lib/designs'

const STATUS = { delivered: '전달됨', checking: '확인 중이에요', not_delivered: '전달되지 않았어요' }

type Props = {
  letters: SentLetter[]
  canEdit: boolean
  onUpdate: (id: string, body: string) => Promise<boolean>
  onDelete: (id: string) => Promise<boolean>
}

export default function SentList({ letters, canEdit, onUpdate, onDelete }: Props) {
  const [editing, setEditing] = useState<{ id: string; body: string } | null>(null)
  const [busy, setBusy] = useState(false)

  async function run(action: () => Promise<boolean>) {
    setBusy(true)
    const ok = await action()
    setBusy(false)
    if (ok) setEditing(null)
  }

  if (letters.length === 0) return null
  return (
    <section className="space-y-3">
      <h2 className="font-bold text-gold">내가 보낸 편지 {letters.length}통</h2>
      {letters.map((l) => (
        <article key={l.id} className="card space-y-2">
          <p className="flex justify-between text-sm">
            <b>{l.toMember ? `${l.toName}에게` : '길드 전체에게'}</b>
            <span>{STATUS[l.status]}</span>
          </p>
          {editing?.id === l.id ? (
            <>
              <LetterPaper label="편지 고치기" value={editing.body} onChange={(body) => setEditing({ id: l.id, body })} />
              <div className="flex justify-end gap-2">
                <button className="btn-ghost" onClick={() => setEditing(null)}>취소</button>
                <button className="btn" disabled={busy} onClick={() => run(() => onUpdate(l.id, editing.body))}>저장</button>
              </div>
            </>
          ) : (
            <>
              <img className="art h-20" src={artOf(l.design)} alt="" />
              <p className="whitespace-pre-wrap break-words">{l.body}</p>
              {l.photo && <img className="h-20 w-20 rounded-md object-cover" src={l.photo} alt="첨부한 사진" />}
              {canEdit && (
                <div className="flex justify-end gap-2">
                  <button className="btn-ghost" onClick={() => setEditing({ id: l.id, body: l.body })}>수정</button>
                  <button
                    className="btn-ghost"
                    disabled={busy}
                    onClick={() => window.confirm('이 편지를 지울까요?') && run(() => onDelete(l.id))}
                  >
                    삭제
                  </button>
                </div>
              )}
            </>
          )}
        </article>
      ))}
    </section>
  )
}
