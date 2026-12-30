import { Navigate, Route, Routes } from 'react-router-dom'
import Enter from './pages/Enter'
import Mailbox from './pages/Mailbox'
import Write from './pages/Write'

export default function App() {
  return (
    <main className="mx-auto min-h-dvh max-w-md space-y-4 px-4 py-6">
      <Routes>
        <Route path="/" element={<Enter />} />
        <Route path="/write" element={<Write />} />
        <Route path="/mailbox" element={<Mailbox />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </main>
  )
}
