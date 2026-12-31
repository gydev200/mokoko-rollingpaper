export type Session = { inviteCode: string; pin: string }
export type Me = {
  name: string
  isAdmin: boolean
  revealed: boolean
  revealAt: string
  writable: boolean
  writeCloseAt: string
}
export type InviteInfo = { name: string; hasPin: boolean }
export type Recipient = { id: string; name: string; aliases: string | null }
export type SentLetter = {
  id: string
  toMember: string | null
  toName: string | null
  body: string
  createdAt: string
  status: 'delivered' | 'checking' | 'not_delivered'
  design: string
  photo: string | null
}
export type InboxLetter = { id: string; fromName: string; body: string; createdAt: string; toAll: boolean; design: string; photo: string | null }
