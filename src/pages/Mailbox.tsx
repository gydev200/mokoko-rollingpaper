import PageHeader from '../components/PageHeader'
import { useCallback, useEffect, useState } from 'react'
import PaperBoard from '../components/PaperBoard'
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

  return (
    <>
      <PageHeader title={`${me.name}님의 편지함`} to="/write" linkText="편지 쓰기" />
      {letters ? (
        <>
          {letters.length === 0 ? (
            <p className="card text-center">도착한 편지가 없어요.</p>
          ) : (
            <PaperBoard name={me.name} letters={letters} />
          )}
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
