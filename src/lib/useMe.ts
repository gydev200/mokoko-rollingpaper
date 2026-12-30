import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { login } from './api'
import { codeOf, errorMessage } from './errors'
import { clearSession, loadSession } from './session'
import type { Me } from './types'

/** 세션을 서버에서 다시 확인한다. 세션이 없거나 더 이상 맞지 않으면 입장 화면으로 보낸다. */
export function useMe() {
  const navigate = useNavigate()
  const [session] = useState(loadSession)
  const [me, setMe] = useState<Me | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!session) {
      navigate('/', { replace: true })
      return
    }
    login(session)
      .then(setMe)
      .catch((e) => {
        const code = codeOf(e)
        if (code === 'invalid_pin' || code === 'locked') {
          clearSession()
          navigate(`/?c=${encodeURIComponent(session.inviteCode)}`, { replace: true })
        } else setError(errorMessage(code))
      })
  }, [session, navigate])

  return { session, me, setMe, error }
}
