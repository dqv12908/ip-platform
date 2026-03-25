import type { Metadata } from 'next'
import { Syne, DM_Sans } from 'next/font/google'
import { Providers } from '@/lib/providers'
import { Header } from '@/components/layout/Header'
import { AmbientBackground } from '@/components/ui/AmbientBackground'
import './globals.css'

const syne = Syne({
  subsets: ['latin'],
  variable: '--font-display',
  display: 'swap',
})

const dmSans = DM_Sans({
  subsets: ['latin'],
  variable: '--font-body',
  display: 'swap',
})

export const metadata: Metadata = {
  title: 'IP Launchpad — Tokenized Intellectual Property',
  description: 'The institutional-grade platform for tokenized IP fundraising on Ethereum',
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${syne.variable} ${dmSans.variable}`}>
      <body className="min-h-screen antialiased">
        <Providers>
          <AmbientBackground />
          <div className="relative z-10">
            <Header />
            <main className="mx-auto max-w-7xl px-5 pb-20 pt-8 sm:px-8 lg:px-10">
              {children}
            </main>
          </div>
        </Providers>
      </body>
    </html>
  )
}
