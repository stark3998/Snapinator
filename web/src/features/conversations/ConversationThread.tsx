import { useEffect, useRef, useState } from 'react'
import { wsManager } from '../../ws/WebSocketManager'

interface Message {
  id: string
  text?: string
  isOutgoing: boolean
  timestamp: Date
  status: 'sending' | 'sent' | 'delivered' | 'failed'
}

interface Props {
  conversationId: string
  participantName: string
  participantId: string
}

export function ConversationThread({ conversationId, participantName }: Props) {
  const [messages, setMessages] = useState<Message[]>([])
  const [draft, setDraft] = useState('')
  const bottomRef = useRef<HTMLDivElement>(null)

  useEffect(() => {
    const unsub = wsManager.subscribe(event => {
      if (
        event.type === 'message.new' &&
        (event.payload as Record<string, unknown>)?.['conversation_id'] === conversationId
      ) {
        // Decryption handled here in production — stub for scaffold
        const payload = event.payload as Record<string, unknown>
        setMessages(prev => [
          ...prev,
          {
            id: payload['message_id'] as string,
            text: '[encrypted]',
            isOutgoing: false,
            timestamp: new Date(),
            status: 'delivered',
          },
        ])
      }
    })
    return unsub
  }, [conversationId])

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages.length])

  const sendMessage = async () => {
    const text = draft.trim()
    if (!text) return
    setDraft('')

    const tempId = crypto.randomUUID()
    setMessages(prev => [
      ...prev,
      { id: tempId, text, isOutgoing: true, timestamp: new Date(), status: 'sending' },
    ])

    // TODO: encrypt text, POST to /messages, update status
    setTimeout(() => {
      setMessages(prev =>
        prev.map(m => (m.id === tempId ? { ...m, status: 'sent' } : m))
      )
    }, 500)
  }

  return (
    <div className="flex flex-col h-full">
      {/* Header */}
      <div className="flex items-center gap-3 p-4 border-b border-white/10 bg-snap-dark">
        <div className="w-9 h-9 rounded-full bg-snap-yellow/20 flex items-center justify-center">
          <span className="text-snap-yellow font-bold">{participantName[0].toUpperCase()}</span>
        </div>
        <span className="font-semibold text-white">{participantName}</span>
      </div>

      {/* Messages */}
      <div className="flex-1 overflow-y-auto p-4 space-y-3">
        {messages.map(msg => (
          <div key={msg.id} className={`flex ${msg.isOutgoing ? 'justify-end' : 'justify-start'}`}>
            <div
              className={`max-w-xs px-4 py-2 rounded-2xl text-sm ${
                msg.isOutgoing
                  ? 'bg-snap-yellow text-snap-dark font-medium rounded-br-sm'
                  : 'bg-white/15 text-white rounded-bl-sm'
              }`}
            >
              {msg.text}
            </div>
          </div>
        ))}
        <div ref={bottomRef} />
      </div>

      {/* Input */}
      <div className="flex items-center gap-3 p-4 border-t border-white/10 bg-snap-dark/80 backdrop-blur">
        <input
          value={draft}
          onChange={e => setDraft(e.target.value)}
          onKeyDown={e => e.key === 'Enter' && !e.shiftKey && sendMessage()}
          placeholder="Message..."
          className="flex-1 bg-white/10 text-white placeholder:text-white/40 px-4 py-2.5 rounded-full outline-none focus:ring-2 focus:ring-snap-yellow/50 transition-all"
        />
        <button
          onClick={sendMessage}
          disabled={!draft.trim()}
          className="w-10 h-10 rounded-full bg-snap-yellow flex items-center justify-center text-snap-dark font-bold disabled:opacity-40 transition-opacity hover:opacity-90"
        >
          ↑
        </button>
      </div>
    </div>
  )
}
