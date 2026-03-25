import { type Log, getAddress, formatUnits } from 'viem'
import { prisma } from '../db/client.js'
import { publicClient } from '../lib/viem.js'
import { campaignAbi } from '../lib/contracts.js'

export async function handleCampaignCreated(log: Log & { args: any }) {
  const { campaignId, campaignAddress, company } = log.args

  // Read campaign config from chain
  const address = getAddress(campaignAddress)
  const [name, symbol, metadataURI, minRaise, maxRaise, tokenPrice, startTime, endTime, acceptedAsset] =
    await Promise.all([
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'name' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'symbol' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'metadataURI' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'minRaise' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'maxRaise' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'tokenPrice' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'startTime' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'endTime' }),
      publicClient.readContract({ address, abi: campaignAbi, functionName: 'acceptedAsset' }),
    ] as const)

  await prisma.campaign.upsert({
    where: { onChainId: Number(campaignId) },
    update: {},
    create: {
      onChainId: Number(campaignId),
      contractAddress: address,
      company: getAddress(company),
      name: name as string,
      symbol: symbol as string,
      metadataURI: metadataURI as string,
      minRaise: (minRaise as bigint).toString(),
      maxRaise: (maxRaise as bigint).toString(),
      tokenPrice: (tokenPrice as bigint).toString(),
      startTime: new Date(Number(startTime as bigint) * 1000),
      endTime: new Date(Number(endTime as bigint) * 1000),
      acceptedAsset: getAddress(acceptedAsset as string),
    },
  })

  console.log(`[indexer] Campaign #${campaignId} created at ${address}`)
}

export async function handleCampaignApproved(campaignAddress: string) {
  await prisma.campaign.update({
    where: { contractAddress: getAddress(campaignAddress) },
    data: { status: 'APPROVED' },
  })
  console.log(`[indexer] Campaign ${campaignAddress} approved`)
}

export async function handleCampaignRejected(campaignAddress: string) {
  await prisma.campaign.update({
    where: { contractAddress: getAddress(campaignAddress) },
    data: { status: 'REJECTED' },
  })
  console.log(`[indexer] Campaign ${campaignAddress} rejected`)
}

export async function handleFundsCommitted(
  campaignAddress: string,
  log: Log & { args: any },
) {
  const { investor, amount } = log.args
  const address = getAddress(campaignAddress)

  await prisma.$transaction([
    prisma.commitment.create({
      data: {
        campaign: { connect: { contractAddress: address } },
        investor: getAddress(investor),
        amount: (amount as bigint).toString(),
        blockNumber: Number(log.blockNumber),
        txHash: log.transactionHash!,
      },
    }),
    prisma.campaign.update({
      where: { contractAddress: address },
      data: {
        totalCommitted: String(
          await publicClient.readContract({
            address: address as `0x${string}`,
            abi: campaignAbi,
            functionName: 'totalCommitted',
          }),
        ),
      },
    }),
  ])

  console.log(`[indexer] ${investor} committed ${formatUnits(amount, 18)} to ${address}`)
}

export async function handleCampaignFinalized(
  campaignAddress: string,
  log: Log & { args: any },
) {
  const { successful, totalRaised } = log.args
  const address = getAddress(campaignAddress)

  let tokenAddress: string | null = null
  if (successful) {
    tokenAddress = (await publicClient.readContract({
      address: address as `0x${string}`,
      abi: campaignAbi,
      functionName: 'token',
    })) as string
  }

  await prisma.campaign.update({
    where: { contractAddress: address },
    data: {
      finalized: true,
      successful,
      status: successful ? 'FINALIZED_SUCCESS' : 'FINALIZED_FAIL',
      totalCommitted: (totalRaised as bigint).toString(),
      tokenAddress: tokenAddress ? getAddress(tokenAddress) : null,
    },
  })

  console.log(
    `[indexer] Campaign ${address} finalized: ${successful ? 'SUCCESS' : 'FAIL'}`,
  )
}

export async function handleTokensClaimed(
  campaignAddress: string,
  log: Log & { args: any },
) {
  const { investor } = log.args
  await prisma.commitment.updateMany({
    where: {
      campaign: { contractAddress: getAddress(campaignAddress) },
      investor: getAddress(investor),
    },
    data: { claimed: true },
  })
}

export async function handleRefundClaimed(
  campaignAddress: string,
  log: Log & { args: any },
) {
  const { investor } = log.args
  await prisma.commitment.updateMany({
    where: {
      campaign: { contractAddress: getAddress(campaignAddress) },
      investor: getAddress(investor),
    },
    data: { refunded: true },
  })
}
