import type { AlbumItem, SourceId, Track } from './types'

export const isLive = (t: Track): boolean => t.source === 'radio'

export const trackId = (t: Track): string => (t.source ? `${t.source}:${t.itemID}` : `${t.itemID}/${t.file}`)

export function trackUrl(t: Track): string {
  if (t.streamString) return t.streamString
  const enc = t.file.split('/').map(encodeURIComponent).join('/')
  return `https://archive.org/download/${t.itemID}/${enc}`
}

export function thumbUrl(t: Track): string | undefined {
  if (t.artworkString) return t.artworkString
  return t.source ? undefined : `https://archive.org/services/img/${t.itemID}`
}

export function detailsUrl(t: Track): string | undefined {
  if (t.pageString) return t.pageString
  return t.source ? undefined : `https://archive.org/details/${t.itemID}`
}

export function albumThumb(a: AlbumItem): string {
  return a.artworkString ?? `https://archive.org/services/img/${a.id}`
}

export const sourceLabel = (t: Track): string =>
  ({ audius: 'Audius', ccmixter: 'ccMixter', openverse: 'Openverse', radio: 'Radio' } as Record<string, string>)[
    t.source ?? ''
  ] ?? 'Internet Archive'

export const albumSourceLabel = (a: AlbumItem): string => (a.source === 'audius' ? 'Audius' : 'Internet Archive')

export const SOURCE_TITLES: Record<SourceId, string> = {
  all: 'Kaikki lähteet',
  archive: 'Internet Archive',
  audius: 'Audius',
  ccmixter: 'ccMixter',
  openverse: 'Openverse (Jamendo ym.)',
  radio: 'Nettiradiot'
}

export function formatTime(sec: number): string {
  if (!isFinite(sec) || sec <= 0) return '0:00'
  const s = Math.floor(sec)
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`
}

// --- Nuottien nimet ---

export const uuid = (): string => crypto.randomUUID()
