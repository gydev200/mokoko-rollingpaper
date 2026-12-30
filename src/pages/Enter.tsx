import { useEffect, useState, type FormEvent } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { inviteInfo, login, setPin } from '../lib/api'
import { codeOf, errorMessage } from '../lib/errors'
import { loadSession, saveSession } from '../lib/session'
import type { InviteInfo } from '../lib/types'

const digits = (v: string) => v.replace(/\D/g, '').slice(0, 4)

export default function Enter() {
  const [params, setParams] = useSearchParams()
  const code = params.get('c') ?? ''
  const navigate = useNavigate()
  const [info, setInfo] = useState<InviteInfo | null>(null)
  const [typedCode, setTypedCode] = useState('')
  const [pin, setPinValue] = useState('')
  const [pin2, setPin2] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  useEffect(() => {
    if (!code) {
      if (loadSession()) navigate('/write', { replace: true })
      return
    }
    let alive = true
    setInfo(null)
    setError('')
    inviteInfo(code)
      .then((i) => alive && setInfo(i))
      .catch((e) => alive && setError(errorMessage(codeOf(e))))
    return () => {
      alive = false
    }
  }, [code, navigate])

  async function submit(e: FormEvent) {
    e.preventDefault()
    if (!info || busy) return
    if (pin.length !== 4) return setError(errorMessage('invalid_pin_format'))
    if (!info.hasPin && pin !== pin2) return setError('두 비밀번호가 서로 달라요.')
    setBusy(true)
    setError('')
    try {
      if (!info.hasPin) {
        await setPin(code, pin)
        setInfo({ ...info, hasPin: true })
      }
      await login({ inviteCode: code, pin })
      saveSession({ inviteCode: code, pin })
      navigate('/write')
    } catch (err) {
      setError(errorMessage(codeOf(err)))
    } finally {
      setBusy(false)
    }
  }

  const pinInput = (label: string, value: string, set: (v: string) => void) => (
    <label className="block text-sm">
      {label}
      <input
        className="field mt-1 text-center tracking-[0.6em]"
        type="password"
        inputMode="numeric"
        autoComplete="off"
        value={value}
        onChange={(e) => set(digits(e.target.value))}
      />
    </label>
  )

  return (
    <>
      <header className="pt-8 text-center">
        <p className="text-4xl" aria-hidden>🌱</p>
        <h1 className="mt-2 text-2xl font-bold">모코코 연말 우체통</h1>
        <p className="mt-1 text-sm">올해도 같이해서 고마웠어</p>
      </header>

      {!code && (
        <form
          className="card space-y-3"
          onSubmit={(e) => {
            e.preventDefault()
            if (typedCode.trim()) setParams({ c: typedCode.trim() })
          }}
        >
          <label className="block text-sm">
            초대 코드
            <input className="field mt-1" value={typedCode} onChange={(e) => setTypedCode(e.target.value)} />
          </label>
          <button className="btn w-full">확인</button>
        </form>
      )}

      {info && (
        <form className="card space-y-3" onSubmit={submit}>
          <p className="text-lg font-bold">{info.name}님 맞나요?</p>
          {!info.hasPin && <p className="text-sm">처음이네요. 앞으로 쓸 숫자 4자리 비밀번호를 정해 주세요.</p>}
          {pinInput(info.hasPin ? '비밀번호' : '새 비밀번호', pin, setPinValue)}
          {!info.hasPin && pinInput('비밀번호 한 번 더', pin2, setPin2)}
          <button className="btn w-full" disabled={busy}>들어가기</button>
        </form>
      )}

      {error && <p role="alert" className="text-center text-sm text-stamp">{error}</p>}
    </>
  )
}
