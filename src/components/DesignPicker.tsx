import { artOf, DESIGNS, type DesignId } from '../lib/designs'

export default function DesignPicker({ value, onChange }: { value: DesignId; onChange: (v: DesignId) => void }) {
  return (
    <fieldset>
      <legend className="mb-2 text-sm font-bold">카드 디자인</legend>
      <div className="grid grid-cols-3 gap-2">
        {DESIGNS.map((d) => (
          <label key={d.id} className="cursor-pointer text-center text-[11px] leading-tight">
            <input
              type="radio"
              name="design"
              className="peer sr-only"
              checked={value === d.id}
              onChange={() => onChange(d.id)}
            />
            <img
              className="aspect-[4/3] w-full rounded-lg border-2 border-transparent object-cover peer-checked:border-stamp peer-checked:shadow-lg peer-focus-visible:outline-2"
              src={artOf(d.id)}
              alt=""
            />
            <span className="mt-1 block peer-checked:font-bold peer-checked:text-stamp">{d.label}</span>
          </label>
        ))}
      </div>
    </fieldset>
  )
}
