import PageHeader from '../components/PageHeader'
import DesignPicker from '../components/DesignPicker'
import PhotoPicker from '../components/PhotoPicker'
import { artOf, themeOf, type DesignId } from '../lib/designs'
import { useCallback, useEffect, useRef, useState, type FormEvent } from 'react'
import LetterPaper from '../components/LetterPaper'
import SentList from '../components/SentList'
import { deleteLetter, listRecipients, mySent, publicStats, sendLetter, updateLetter } from '../lib/api'
import { codeOf, errorMessage, formatKst } from '../lib/errors'
import { useMe } from '../lib/useMe'
import type { Recipient, SentLetter } from '../lib/types'

const ALL = 'all'

export default function Write() {
  const { session, me, setMe, error: meError } = useMe()
  const [recipients, setRecipients] = useState<Recipient[]>([])
  const [sent, setSent] = useState<SentLetter[]>([])
  const [total, setTotal] = useState<number | null>(null)
  const [to, setTo] = useState('')
  const [body, setBody] = useState('')
  const [design, setDesign] = useState<DesignId>('snow')
  const [photo, setPhoto] = useState<string | null>(null)
  const [notice, setNotice] = useState('')
  const [busy, setBusy] = useState(false)
  const sending = useRef(false)

  const fail = useCallback(
    (e: unknown) => {
      const code = codeOf(e)
      if (code === 'closed') setMe((m) => m && { ...m, writable: false })
      setNotice(errorMessage(code))
    },
    [setMe],
  )

  const refresh = useCallback(async () => {
    if (!session) return
    const [letters, count] = await Promise.all([mySent(session), publicStats(session)])
    setSent(letters)
    setTotal(count)
  }, [session])

  useEffect(() => {
    if (!session || !me?.name) return
    listRecipients(session).then(setRecipients).catch(fail)
    refresh().catch(fail)
  }, [session, me?.name, refresh, fail])

  async function change(action: () => Promise<void>, done: string) {
    try {
      await action()
    } catch (e) {
      fail(e)
      return false
    }
    setNotice(done)
    refresh().catch(fail)
    return true
  }

  async function submit(e: FormEvent) {
    e.preventDefault()
    if (!session || sending.current) return
    if (!to) return setNotice('받는 사람을 골라 주세요.')
    if (!body.trim()) return setNotice(errorMessage('empty'))
    sending.current = true
    setBusy(true)
    const ok = await change(() => sendLetter(session, to === ALL ? null : to, body, design, photo), '우체통에 넣었어요 💌')
    if (ok) {
      setBody('')
      setPhoto(null)
    }
    sending.current = false
    setBusy(false)
  }

  if (!session || !me) return <p className="pt-10 text-center">{meError || '불러오는 중…'}</p>

  return (
    <>
      <PageHeader title={`${me.name}님의 편지지`} to="/mailbox" linkText="내 편지함" />
      <p className="rounded-xl border border-edge/40 bg-white/10 px-4 py-3 text-center text-sm">
        {formatKst(me.writeCloseAt)}까지 쓸 수 있고, {formatKst(me.revealAt)}에 함께 열어요.
        {total !== null && ` 지금까지 길드에 ${total}통이 모였어요.`}
      </p>

      {me.writable ? (
        <form className="card space-y-3" onSubmit={submit}>
          <DesignPicker value={design} onChange={setDesign} />
          <label className="block text-sm font-bold">
            To. 받는 사람
            <select className="field mt-1" value={to} onChange={(e) => setTo(e.target.value)}>
              <option value="" disabled>골라 주세요</option>
              <option value={ALL}>길드 전체</option>
              {recipients.map((r) => (
                <option key={r.id} value={r.id}>{r.aliases ? `${r.name} (${r.aliases})` : r.name}</option>
              ))}
            </select>
          </label>
          <LetterPaper label="편지 내용" value={body} onChange={setBody} art={artOf(design)} style={themeOf(design)} />
          <PhotoPicker value={photo} onChange={setPhoto} />
          <p className="text-right font-bold">From. {me.name}</p>
          <p className="text-xs">
            받는 분에게 욕설, 비방하는 말은 작성해도 전달이 되지 않을 수 있습니다. 욕설이 감지된 편지는 운영자가 일부 확인할 수 있어요.
          </p>
          <button className="btn w-full" disabled={busy}>우체통에 넣기</button>
        </form>
      ) : (
        <div className="card space-y-3 text-center">
          <img className="art" src="/art/lantern.webp" alt="" />
          <p>편지 쓰기가 마감됐어요.</p>
        </div>
      )}

      {notice && <p role="status" className="text-center text-sm text-gold">{notice}</p>}

      <SentList
        letters={sent}
        canEdit={me.writable}
        onUpdate={(id, text) => change(() => updateLetter(session, id, text), '고쳤어요.')}
        onDelete={(id) => change(() => deleteLetter(session, id), '지웠어요.')}
      />
    </>
  )
}
