const frame = document.getElementById('game')

function reloadGame() {
  if (!frame) return
  const url = new URL(frame.getAttribute('src') || '/play/index.html', window.location.origin)
  url.searchParams.set('t', String(Date.now()))
  frame.src = url.pathname + url.search
}

if (import.meta.hot) {
  import.meta.hot.on('vite:beforeFullReload', () => {
    reloadGame()
  })
}
