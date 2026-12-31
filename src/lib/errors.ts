export class ApiError extends Error {
  code: string
  constructor(code: string) {
    super(code)
    this.code = code
  }
}

const MESSAGES: Record<string, string> = {
  invalid_invite: '초대 링크가 올바르지 않아요. 받은 링크를 다시 확인해 주세요.',
  invalid_pin: '비밀번호가 맞지 않아요.',
  invalid_pin_format: '비밀번호는 숫자 4자리예요.',
  locked: '여러 번 틀려서 잠겼어요. 10분 뒤에 다시 시도해 주세요.',
  pin_already_set: '이미 비밀번호가 설정되어 있어요. 새로고침해 주세요.',
  not_found: '대상을 찾을 수 없어요.',
  forbidden: '할 수 없는 작업이에요.',
  empty: '편지 내용을 적어 주세요.',
  too_long: '편지는 500자까지예요.',
  bad_photo: '사진을 넣을 수 없어요. 다른 사진을 골라 주세요.',
  closed: '편지 쓰기가 마감됐어요.',
  not_revealed: '아직 편지를 열 수 없어요.',
}

export const errorMessage = (code: string) => MESSAGES[code] ?? '문제가 생겼어요. 잠시 후 다시 시도해 주세요.'
export const codeOf = (e: unknown) => (e instanceof ApiError ? e.code : 'network')

/** 서버의 char_length와 같은 기준(유니코드 코드 포인트) */
export const countChars = (text: string) => [...text].length
export const clampChars = (text: string, max: number) =>
  countChars(text) > max ? [...text].slice(0, max).join('') : text

export const formatKst = (iso: string) =>
  new Intl.DateTimeFormat('ko-KR', {
    timeZone: 'Asia/Seoul',
    month: 'long',
    day: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  }).format(new Date(iso))
