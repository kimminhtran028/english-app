// Build bộ game Flutter rồi chép vào public/games để Nuxt phục vụ.
import { execSync } from 'node:child_process'
import { cpSync, rmSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const games = fileURLToPath(new URL('../../games', import.meta.url))
const out = fileURLToPath(new URL('../public/games', import.meta.url))
execSync('flutter build web --release --no-wasm-dry-run --base-href /games/', { cwd: games, stdio: 'inherit' })
rmSync(out, { recursive: true, force: true })
cpSync(`${games}/build/web`, out, { recursive: true, filter: (f) => !f.endsWith('.symbols') })
