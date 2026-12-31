const MAX_SIDE = 480
const MAX_LENGTH = 200_000

/** 사진을 작게 줄인 JPEG data URL로 바꾼다. 다시 그리면서 위치 정보(EXIF)도 빠진다. */
export async function shrinkPhoto(file: File): Promise<string> {
  const bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' })
  const scale = Math.min(1, MAX_SIDE / Math.max(bitmap.width, bitmap.height))
  const canvas = document.createElement('canvas')
  canvas.width = Math.round(bitmap.width * scale)
  canvas.height = Math.round(bitmap.height * scale)
  const ctx = canvas.getContext('2d')!
  ctx.fillStyle = '#fff' // 투명 PNG가 검게 저장되지 않게
  ctx.fillRect(0, 0, canvas.width, canvas.height)
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height)
  bitmap.close()
  for (const quality of [0.75, 0.6, 0.45]) {
    const url = canvas.toDataURL('image/jpeg', quality)
    if (url.length <= MAX_LENGTH) return url
  }
  throw new Error('photo too large')
}
