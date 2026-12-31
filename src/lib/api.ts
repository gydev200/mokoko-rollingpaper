import { ApiError } from './errors'
import { supabase } from './supabase'
import type { InboxLetter, InviteInfo, Me, Recipient, SentLetter, Session } from './types'

async function call<T>(fn: string, params: object): Promise<T> {
  const { data, error } = await supabase.rpc(fn, params)
  if (error || !data) throw new ApiError('network')
  if (!data.ok) throw new ApiError(data.code)
  return data.data as T
}

const auth = (s: Session) => ({ p_invite_code: s.inviteCode, p_pin: s.pin })

export async function inviteInfo(code: string): Promise<InviteInfo> {
  const d = await call<{ name: string; has_pin: boolean }>('invite_info', { p_invite_code: code })
  return { name: d.name, hasPin: d.has_pin }
}

export async function setPin(code: string, pin: string): Promise<void> {
  await call('set_pin', { p_invite_code: code, p_pin: pin })
}

export async function login(s: Session): Promise<Me> {
  const d = await call<Record<string, never>>('login', auth(s))
  const r = d as unknown as {
    name: string; is_admin: boolean; revealed: boolean; reveal_at: string; writable: boolean; write_close_at: string
  }
  return {
    name: r.name,
    isAdmin: r.is_admin,
    revealed: r.revealed,
    revealAt: r.reveal_at,
    writable: r.writable,
    writeCloseAt: r.write_close_at,
  }
}

export const listRecipients = (s: Session) => call<Recipient[]>('list_recipients', auth(s))
export const publicStats = async (s: Session) => (await call<{ total: number }>('public_stats', auth(s))).total

export async function sendLetter(s: Session, to: string | null, body: string, design: string, photo: string | null): Promise<void> {
  await call('send_letter', { ...auth(s), p_to: to, p_body: body, p_design: design, p_photo: photo })
}
export async function updateLetter(s: Session, id: string, body: string): Promise<void> {
  await call('update_letter', { ...auth(s), p_letter_id: id, p_body: body })
}
export async function deleteLetter(s: Session, id: string): Promise<void> {
  await call('delete_letter', { ...auth(s), p_letter_id: id })
}

export async function mySent(s: Session): Promise<SentLetter[]> {
  const rows = await call<
    { id: string; to_member: string | null; to_name: string | null; body: string; created_at: string; status: SentLetter['status']; design: string; photo: string | null }[]
  >('my_sent', auth(s))
  return rows.map((r) => ({
    id: r.id, toMember: r.to_member, toName: r.to_name, body: r.body, createdAt: r.created_at, status: r.status, design: r.design, photo: r.photo,
  }))
}

export const inboxCount = (s: Session) => call<{ total: number; revealed: boolean }>('my_inbox_count', auth(s))

export async function myInbox(s: Session): Promise<InboxLetter[]> {
  const rows = await call<{ id: string; from_name: string; body: string; created_at: string; to_all: boolean; design: string; photo: string | null }[]>(
    'my_inbox', auth(s),
  )
  return rows.map((r) => ({ id: r.id, fromName: r.from_name, body: r.body, createdAt: r.created_at, toAll: r.to_all, design: r.design, photo: r.photo }))
}
