export interface CenterInfo {
  name: string
  tagline: string
  logo: string | null
  background: string | null
  mascot: string | null
  theme: Record<string, string>
}

export const useCenter = () => useState<CenterInfo>('center', () => ({
  name: 'English', tagline: '', logo: null, background: null, mascot: null, theme: {},
}))
