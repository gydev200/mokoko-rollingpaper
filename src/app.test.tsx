// @vitest-environment jsdom
import { cleanup, render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter } from 'react-router-dom'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'
import App from './App'
import { supabase } from './lib/supabase'

vi.mock('./lib/photo', () => ({ shrinkPhoto: async () => 'data:image/jpeg;base64,AAAA' }))
vi.mock('./lib/supabase', () => ({ supabase: { rpc: vi.fn() } }))

const rpc = vi.mocked(supabase.rpc) as unknown as ReturnType<typeof vi.fn>
const ok = (data: unknown) => ({ data: { ok: true, data }, error: null })
const me = {
  name: '테스터', is_admin: false, revealed: false, reveal_at: '2026-12-31T15:00:00Z',
  writable: true, write_close_at: '2026-12-31T03:00:00Z',
}
let replies: Record<string, unknown>

beforeEach(() => {
  replies = {
    invite_info: ok({ name: '테스터', has_pin: false }),
    set_pin: ok(null),
    login: ok(me),
    list_recipients: ok([{ id: 'b', name: '모코', aliases: '부캐' }]),
    my_sent: ok([]),
    public_stats: ok({ total: 17 }),
    send_letter: ok({ id: 'l1' }),
  }
  rpc.mockReset()
  rpc.mockImplementation((fn: string) => Promise.resolve(replies[fn]))
  sessionStorage.clear()
})
afterEach(cleanup)

const open = (path: string) => render(<MemoryRouter initialEntries={[path]}><App /></MemoryRouter>)
const calls = (fn: string) => rpc.mock.calls.filter((c) => c[0] === fn)
const signedIn = () => sessionStorage.setItem('rp_session', JSON.stringify({ inviteCode: 'CODE', pin: '1234' }))

test('new member sets a matching PIN twice and lands on the write page', async () => {
  open('/?c=CODE')
  await screen.findByText('테스터님 맞나요?')
  await userEvent.type(screen.getByLabelText('새 비밀번호'), '1234')
  await userEvent.type(screen.getByLabelText('비밀번호 한 번 더'), '12ab99')
  await userEvent.click(screen.getByText('들어가기'))
  expect(screen.getByRole('alert').textContent).toContain('달라요')
  expect(calls('set_pin')).toHaveLength(0)
  await userEvent.clear(screen.getByLabelText('비밀번호 한 번 더'))
  await userEvent.type(screen.getByLabelText('비밀번호 한 번 더'), '1234')
  await userEvent.click(screen.getByText('들어가기'))
  await screen.findByText('테스터님의 편지지')
  expect(JSON.parse(sessionStorage.getItem('rp_session')!)).toEqual({ inviteCode: 'CODE', pin: '1234' })
})

test('locked account shows the lock message', async () => {
  replies.invite_info = ok({ name: '테스터', has_pin: true })
  replies.login = { data: { ok: false, code: 'locked' }, error: null }
  open('/?c=CODE')
  await userEvent.type(await screen.findByLabelText('비밀번호'), '1234')
  await userEvent.click(screen.getByText('들어가기'))
  expect((await screen.findByRole('alert')).textContent).toContain('잠겼어요')
})

test('sends a letter once with invite code auth and clears the paper', async () => {
  signedIn()
  open('/write')
  await screen.findByText(/17통/)
  await screen.findByText('모코 (부캐)')
  await userEvent.selectOptions(screen.getByLabelText('To. 받는 사람'), 'all')
  await userEvent.type(screen.getByLabelText('편지 내용'), '고마웠어')
  await userEvent.click(screen.getByLabelText('별빛 밤하늘'))
  await userEvent.upload(screen.getByLabelText('📷 사진 넣기'), new File(['x'], 'a.png', { type: 'image/png' }))
  await screen.findByAltText('첨부한 사진')
  await userEvent.dblClick(screen.getByText('우체통에 넣기'))
  await waitFor(() => expect((screen.getByLabelText('편지 내용') as HTMLTextAreaElement).value).toBe(''))
  expect(calls('send_letter')).toHaveLength(1)
  expect(calls('send_letter')[0][1]).toEqual({
    p_invite_code: 'CODE', p_pin: '1234', p_to: null, p_body: '고마웠어', p_design: 'stars', p_photo: 'data:image/jpeg;base64,AAAA',
  })
})

test('counts emoji as one character and hides the form after the deadline', async () => {
  signedIn()
  open('/write')
  await userEvent.type(await screen.findByLabelText('편지 내용'), '😀😀')
  expect(screen.getByText('2/500')).toBeTruthy()
  cleanup()
  replies.login = ok({ ...me, writable: false })
  open('/write')
  await screen.findByText('편지 쓰기가 마감됐어요.')
  expect(screen.queryByLabelText('편지 내용')).toBeNull()
})

test('redirects to the entrance without a session', async () => {
  open('/write')
  expect(await screen.findByLabelText('초대 코드')).toBeTruthy()
})

test('shows received letters on one board and opens a letter', async () => {
  signedIn()
  replies.my_inbox_count = ok({ total: 2, revealed: true })
  replies.my_inbox = ok([
    { id: '1', from_name: '모코', body: '모두 고마워', created_at: '', to_all: true, design: 'stars' },
    { id: '2', from_name: '잎새', body: '너에게', created_at: '', to_all: false, design: 'wish' },
  ])
  open('/mailbox')
  await screen.findByText('길드 모두에게')
  await userEvent.click(screen.getByText('너에게'))
  expect(screen.getByRole('dialog', { name: '잎새의 편지' })).toBeTruthy()
  await userEvent.click(screen.getByText('닫기'))
  expect(screen.queryByRole('dialog')).toBeNull()
})
