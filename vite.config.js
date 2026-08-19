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
  let rel = decodeURIComponent((urlPath || '/').split('?')[0])
  if (rel.startsWith('/play/')) rel = rel.slice(5) || '/'
  if (rel === '/' || rel === '') rel = '/index.html'
  const file = path.join(GODOT_DIR, rel.replace(/^\/+/, ''))
  if (!file.startsWith(GODOT_DIR)) return null
  try {
    if (!fs.statSync(file).isFile()) return null
  } catch (err) {
    if (err.code !== 'ENOENT') {
      console.error(`[godot-at-root] 无法读取 ${file}: ${err.message}`)
    }
    return null
  }
  return file
}

export default defineConfig({
  server: {
    host: true,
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
          const stream = fs.createReadStream(file)
          stream.on('error', (err) => {
            console.error(`[godot-at-root] 传输 ${file} 失败: ${err.message}`)
            if (!res.headersSent) {
              res.statusCode = 500
              res.end(`无法读取导出产物: ${err.message}`)
            } else {
              res.destroy(err)
            }
          })
          stream.pipe(res)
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
