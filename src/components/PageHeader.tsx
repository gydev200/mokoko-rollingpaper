import { Link } from 'react-router-dom'

type Props = { title: string; to: string; linkText: string }

export default function PageHeader({ title, to, linkText }: Props) {
  return (
    <header className="space-y-3">
      <div className="flex justify-end">
        <Link to={to} className="btn-ghost rounded-full">{linkText}</Link>
      </div>
      <div className="text-center">
        <h1 className="title text-2xl">{title}</h1>
        <p className="mt-1 text-sm opacity-80">자라나는 모코코 · 연말 롤링페이퍼</p>
        <p aria-hidden className="mt-2 text-xs tracking-[0.8em] text-gold">✦ ❄ ✦</p>
      </div>
    </header>
  )
}
