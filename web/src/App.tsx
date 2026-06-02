import { useIsAuthenticated, useMsal } from '@azure/msal-react'
import { useEffect } from 'react'
import { loginRequest } from './auth/msalConfig'
import { ConversationsPage } from './features/conversations/ConversationsPage'
import { wsManager } from './ws/WebSocketManager'

export default function App() {
  const isAuthenticated = useIsAuthenticated()
  const { instance, accounts } = useMsal()

  useEffect(() => {
    if (isAuthenticated && accounts[0]) {
      instance
        .acquireTokenSilent({ ...loginRequest, account: accounts[0] })
        .then(result => wsManager.connect(result.accessToken))
        .catch(() => instance.loginRedirect(loginRequest))
    }
    return () => wsManager.disconnect()
  }, [isAuthenticated, accounts, instance])

  if (!isAuthenticated) {
    return (
      <div className="min-h-screen bg-snap-dark flex flex-col items-center justify-center gap-8">
        <div className="text-center">
          <div className="text-8xl mb-4">📸</div>
          <h1 className="text-4xl font-bold text-white mb-2">Snapinator</h1>
          <p className="text-white/60">End-to-end encrypted snaps</p>
        </div>
        <button
          onClick={() => instance.loginRedirect(loginRequest)}
          className="px-8 py-4 bg-snap-yellow text-snap-dark font-semibold rounded-2xl text-lg hover:opacity-90 transition-opacity"
        >
          Sign In
        </button>
      </div>
    )
  }

  return <ConversationsPage />
}
