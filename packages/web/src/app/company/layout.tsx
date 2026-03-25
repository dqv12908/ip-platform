'use client'

import { PasswordGate } from '@/components/ui/PasswordGate'
import type { ReactNode } from 'react'

export default function CompanyLayout({ children }: { children: ReactNode }) {
  return <PasswordGate type="company">{children}</PasswordGate>
}
