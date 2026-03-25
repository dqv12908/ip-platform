'use client'

import { useState } from 'react'
import { parseEther } from 'viem'
import { useAccount, useWriteContract } from 'wagmi'
import { campaignFactoryAbi } from '@/generated'
import { TransactionButton } from '@/components/shared/TransactionButton'
import { ConnectWalletPrompt } from '@/components/shared/ConnectWalletPrompt'

const FACTORY_ADDRESS = process.env.NEXT_PUBLIC_FACTORY_ADDRESS as `0x${string}` | undefined

export default function NewCampaignPage() {
  const { isConnected } = useAccount()

  const [form, setForm] = useState({
    name: '',
    symbol: '',
    metadataURI: '',
    minRaise: '',
    maxRaise: '',
    tokenPrice: '',
    startDate: '',
    startTime: '',
    endDate: '',
    endTime: '',
  })

  const { data: hash, isPending, writeContract } = useWriteContract()

  function update(field: string, value: string) {
    setForm((prev) => ({ ...prev, [field]: value }))
  }

  function handleSubmit() {
    if (!FACTORY_ADDRESS) {
      alert('Factory address not configured')
      return
    }
    const startTimestamp = Math.floor(new Date(`${form.startDate}T${form.startTime}`).getTime() / 1000)
    const endTimestamp = Math.floor(new Date(`${form.endDate}T${form.endTime}`).getTime() / 1000)

    writeContract({
      address: FACTORY_ADDRESS,
      abi: campaignFactoryAbi,
      functionName: 'createCampaign',
      args: [
        form.name,
        form.symbol,
        form.metadataURI,
        parseEther(form.minRaise),
        parseEther(form.maxRaise),
        parseEther(form.tokenPrice),
        BigInt(startTimestamp),
        BigInt(endTimestamp),
        '0x0000000000000000000000000000000000000000' as `0x${string}`,
      ],
    })
  }

  if (!isConnected) {
    return (
      <div>
        <h1 className="mb-6 text-xl font-bold" style={{ fontFamily: 'var(--font-display)' }}>
          Create Campaign
        </h1>
        <ConnectWalletPrompt message="Connect your wallet to create a campaign." />
      </div>
    )
  }

  const isValid = form.name && form.symbol && form.minRaise && form.maxRaise && form.tokenPrice && form.startDate && form.startTime && form.endDate && form.endTime

  return (
    <div className="mx-auto max-w-2xl animate-fade-in">
      <h1 className="mb-8 text-xl font-bold" style={{ fontFamily: 'var(--font-display)' }}>
        Create Campaign
      </h1>

      <div className="panel p-6 space-y-7">
        {/* Token Info */}
        <div>
          <p className="label-caps mb-3 text-accent">Token Information</p>
          <div className="grid gap-3 sm:grid-cols-2">
            <div>
              <label className="mb-1.5 block text-xs text-text-secondary">Token Name</label>
              <input
                type="text"
                placeholder="My IP Token"
                value={form.name}
                onChange={(e) => update('name', e.target.value)}
                className="input-dark"
              />
            </div>
            <div>
              <label className="mb-1.5 block text-xs text-text-secondary">Token Symbol</label>
              <input
                type="text"
                placeholder="MIPT"
                value={form.symbol}
                onChange={(e) => update('symbol', e.target.value)}
                className="input-dark"
              />
            </div>
          </div>
        </div>

        {/* Metadata */}
        <div>
          <label className="mb-1.5 block text-xs text-text-secondary">Metadata URI (optional)</label>
          <input
            type="text"
            placeholder="ipfs://..."
            value={form.metadataURI}
            onChange={(e) => update('metadataURI', e.target.value)}
            className="input-dark"
          />
        </div>

        {/* Raise Parameters */}
        <div>
          <p className="label-caps mb-3 text-positive">Fundraising Parameters</p>
          <div className="grid gap-3 sm:grid-cols-3">
            {[
              { field: 'minRaise', label: 'Min Raise (ETH)', placeholder: '10' },
              { field: 'maxRaise', label: 'Max Raise (ETH)', placeholder: '100' },
              { field: 'tokenPrice', label: 'Token Price (ETH)', placeholder: '0.01' },
            ].map((input) => (
              <div key={input.field}>
                <label className="mb-1.5 block text-xs text-text-secondary">{input.label}</label>
                <input
                  type="number"
                  step="0.001"
                  min="0"
                  placeholder={input.placeholder}
                  value={form[input.field as keyof typeof form]}
                  onChange={(e) => update(input.field, e.target.value)}
                  className="input-dark tabular-nums"
                />
              </div>
            ))}
          </div>
        </div>

        {/* Timeline */}
        <div>
          <p className="label-caps mb-3 text-info">Campaign Timeline</p>
          <div className="grid gap-3 sm:grid-cols-2">
            {[
              { field: 'startDate', label: 'Start Date', type: 'date' },
              { field: 'startTime', label: 'Start Time', type: 'time' },
              { field: 'endDate', label: 'End Date', type: 'date' },
              { field: 'endTime', label: 'End Time', type: 'time' },
            ].map((input) => (
              <div key={input.field}>
                <label className="mb-1.5 block text-xs text-text-secondary">{input.label}</label>
                <input
                  type={input.type}
                  value={form[input.field as keyof typeof form]}
                  onChange={(e) => update(input.field, e.target.value)}
                  className="input-dark"
                />
              </div>
            ))}
          </div>
        </div>

        <TransactionButton
          hash={hash}
          isPending={isPending}
          disabled={!isValid}
          onClick={handleSubmit}
        >
          Create Campaign
        </TransactionButton>
      </div>
    </div>
  )
}
