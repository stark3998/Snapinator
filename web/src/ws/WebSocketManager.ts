type WSListener = (event: Record<string, unknown>) => void

class WebSocketManager {
  private ws: WebSocket | null = null
  private listeners: WSListener[] = []
  private reconnectAttempt = 0
  private maxDelay = 30_000

  connect(token: string): void {
    const baseUrl = import.meta.env.VITE_WS_BASE_URL || `ws://${location.host}`
    const url = `${baseUrl}/ws?token=${encodeURIComponent(token)}`
    this.ws = new WebSocket(url)

    this.ws.onmessage = (e) => {
      try {
        const data = JSON.parse(e.data) as Record<string, unknown>
        this.listeners.forEach(l => l(data))
      } catch { /* ignore malformed */ }
    }

    this.ws.onopen = () => {
      this.reconnectAttempt = 0
      console.log('[WS] Connected')
    }

    this.ws.onclose = () => {
      console.log('[WS] Disconnected — reconnecting...')
      const delay = Math.min(1000 * 2 ** this.reconnectAttempt, this.maxDelay)
      this.reconnectAttempt++
      setTimeout(() => this.connect(token), delay)
    }
  }

  disconnect(): void {
    this.ws?.close(1000)
    this.ws = null
  }

  send(payload: Record<string, unknown>): void {
    if (this.ws?.readyState === WebSocket.OPEN) {
      this.ws.send(JSON.stringify(payload))
    }
  }

  subscribe(listener: WSListener): () => void {
    this.listeners.push(listener)
    return () => {
      this.listeners = this.listeners.filter(l => l !== listener)
    }
  }
}

export const wsManager = new WebSocketManager()
