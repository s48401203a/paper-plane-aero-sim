import fs from 'node:fs'
import path from 'node:path'
import { defineConfig } from 'vite'

const GODOT_DIR = path.resolve('export/web')
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream',
  '.png': 'image/png',
  '.json': 'application/json',
}

function godotFile(urlPath) {
  let rel
  try {
    rel = decodeURIComponent((urlPath || '/').split('?')[0])
  } catch {
    return null
  }
  if (rel.includes('\0')) return null
  if (rel.startsWith('/play/')) rel = rel.slice(5) || '/'
  if (rel === '/' || rel === '') rel = '/index.html'
  const file = path.resolve(GODOT_DIR, rel.replace(/^\/+/, ''))
  const inside = path.relative(GODOT_DIR, file)
  if (inside === '' || inside.startsWith('..') || path.isAbsolute(inside)) return null
  if (!fs.existsSync(file) || !fs.statSync(file).isFile()) return null
  return file
}

export default defineConfig({
  server: {
    host: '127.0.0.1',
    port: 5183,
    strictPort: true,
    headers: {
      'Cross-Origin-Opener-Policy': 'same-origin',
      'Cross-Origin-Embedder-Policy': 'credentialless',
    },
  },
  plugins: [
    {
      name: 'godot-at-root',
      configureServer(server) {
        server.middlewares.use((req, res, next) => {
          const raw = req.url || '/'
          if (raw.startsWith('/src/') || raw.startsWith('/@') || raw.startsWith('/node_modules')) {
            return next()
          }
          const file = godotFile(raw)
          if (!file) return next()
          const ext = path.extname(file)
          res.setHeader('Content-Type', MIME[ext] || 'application/octet-stream')
          res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate')
          res.setHeader('Cross-Origin-Resource-Policy', 'same-origin')
          fs.createReadStream(file).pipe(res)
        })
        if (fs.existsSync(GODOT_DIR)) {
          server.watcher.add(GODOT_DIR)
        }
        server.watcher.on('change', (file) => {
          if (file.includes(`${path.sep}export${path.sep}web${path.sep}`)) {
            server.ws.send({ type: 'full-reload' })
          }
        })
      },
    },
  ],
})
