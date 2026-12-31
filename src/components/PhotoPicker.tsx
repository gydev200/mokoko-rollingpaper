import { useState } from 'react'
import { shrinkPhoto } from '../lib/photo'

export default function PhotoPicker({ value, onChange }: { value: string | null; onChange: (v: string | null) => void }) {
  const [error, setError] = useState('')

  async function pick(input: HTMLInputElement) {
    const file = input.files?.[0]
    input.value = '' // 같은 사진을 다시 고를 수 있게
    if (!file) return
    setError('')
    try {
      onChange(await shrinkPhoto(file))
    } catch {
      setError('이 사진은 넣을 수 없어요. 다른 사진(JPG, PNG)을 골라 주세요.')
    }
  }

  return (
    <div className="space-y-1">
      {value ? (
        <div className="flex items-center gap-3">
          <img className="h-16 w-16 rounded-md border-4 border-white object-cover shadow-md" src={value} alt="첨부한 사진" />
          <button type="button" className="btn-ghost" onClick={() => onChange(null)}>사진 빼기</button>
        </div>
      ) : (
        <label className="btn-ghost inline-block cursor-pointer">
          📷 사진 넣기
          <input type="file" accept="image/*" className="sr-only" onChange={(e) => pick(e.target)} />
        </label>
      )}
      {error && <p role="alert" className="text-xs text-stamp">{error}</p>}
    </div>
  )
}
