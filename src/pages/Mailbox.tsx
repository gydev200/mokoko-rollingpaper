import { useCallback, useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { inboxCount, myInbox } from '../lib/api'
import { codeOf, errorMessage, formatKst } from '../lib/errors'
import { useMe } from '../lib/useMe'
import type { InboxLetter } from '../lib/types'

export default function Mailbox() {
  const { session, me, error: meError } = useMe()
  const [total, setTotal] = useState<number | null>(null)
  const [letters, setLetters] = useState<InboxLetter[] | null>(null)
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    if (!session) return
    try {
      const count = await inboxCount(session)
      setTotal(count.total)
      if (count.revealed) setLetters(await myInbox(session))
    } catch (e) {
      setError(errorMessage(codeOf(e)))
    }
  }, [session])

  useEffect(() => {
    if (me) load()
  }, [me, load])

  if (!session || !me) return <p className="pt-10 text-center">{meError || '불러오는 중…'}</p>

  const section = (title: string, list: InboxLetter[], art: string) =>
    list.length > 0 && (
      <section className="space-y-3">
        <h2 className="font-bold text-gold">{title}</h2>
        {list.map((l) => (
          <article key={l.id} className="card space-y-2">
            <img className="art h-28" src={art} alt="" />
            <p className="whitespace-pre-wrap break-words leading-8">{l.body}</p>
            <p className="text-right text-sm">from {l.fromName}</p>
          </article>
        ))}
      </section>
    )

  return (
    <>
      <header className="flex items-end justify-between">
        <h1 className="title">{me.name}님의 편지함</h1>
        <Link to="/write" className="btn-ghost">편지 쓰기</Link>
      </header>
      {letters ? (
        <>
          {letters.length === 0 && <p className="card text-center">도착한 편지가 없어요.</p>}
          {section('길드 전체에게', letters.filter((l) => l.toAll), '/art/stars.webp')}
          {section('나에게 온 편지', letters.filter((l) => !l.toAll), '/art/snow.webp')}
        </>
      ) : (
        <div className="card space-y-3 text-center">
          <img className="art" src="/art/sunrise.webp" alt="" />
          <p className="text-lg font-bold">도착한 편지 {total ?? '…'}통</p>
          <p className="text-sm">{formatKst(me.revealAt)}에 열려요.</p>
          <button className="btn-ghost" onClick={load}>새로고침</button>
        </div>
      )}
      {error && <p role="alert" className="text-center text-sm text-gold">{error}</p>}
    </>
  )
}
