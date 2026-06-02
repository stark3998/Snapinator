import { useState } from 'react'
import { ConversationThread } from './ConversationThread'

interface Conversation {
  id: string
  participantName: string
  participantId: string
  lastMessageAt?: string
}

export function ConversationsPage() {
  const [activeConversation, setActiveConversation] = useState<Conversation | null>(null)
  const [conversations] = useState<Conversation[]>([])

  return (
    <div className="flex h-screen bg-snap-dark">
      {/* Sidebar */}
      <div className="w-80 border-r border-white/10 flex flex-col">
        <div className="p-4 border-b border-white/10">
          <h1 className="text-xl font-bold text-white">Chats</h1>
        </div>

        <div className="flex-1 overflow-y-auto">
          {conversations.length === 0 ? (
            <div className="flex flex-col items-center justify-center h-full text-white/40 gap-3">
              <span className="text-4xl">💬</span>
              <p className="text-sm">No conversations yet</p>
            </div>
          ) : (
            conversations.map(conv => (
              <button
                key={conv.id}
                onClick={() => setActiveConversation(conv)}
                className={`w-full flex items-center gap-3 p-4 hover:bg-white/5 transition-colors ${
                  activeConversation?.id === conv.id ? 'bg-white/10' : ''
                }`}
              >
                <div className="w-10 h-10 rounded-full bg-snap-yellow/20 flex items-center justify-center flex-shrink-0">
                  <span className="text-snap-yellow font-bold">
                    {conv.participantName[0].toUpperCase()}
                  </span>
                </div>
                <div className="text-left min-w-0">
                  <p className="font-semibold text-white truncate">{conv.participantName}</p>
                  {conv.lastMessageAt && (
                    <p className="text-xs text-white/40 truncate">
                      {new Date(conv.lastMessageAt).toLocaleDateString()}
                    </p>
                  )}
                </div>
              </button>
            ))
          )}
        </div>
      </div>

      {/* Main area */}
      <div className="flex-1 flex flex-col">
        {activeConversation ? (
          <ConversationThread
            conversationId={activeConversation.id}
            participantName={activeConversation.participantName}
            participantId={activeConversation.participantId}
          />
        ) : (
          <div className="flex-1 flex flex-col items-center justify-center gap-4 text-white/40">
            <span className="text-6xl">📸</span>
            <p>Select a conversation to start snapping</p>
          </div>
        )}
      </div>
    </div>
  )
}
