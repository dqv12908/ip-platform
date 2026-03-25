#!/usr/bin/env bash
# End-to-end headless test of all campaign mechanisms against local Anvil
# Tests: success + claim, failure + refund, oversubscription + pro-rata
set -euo pipefail

FORGE="forge"
CAST="cast"
RPC="http://localhost:8545"

# Anvil default accounts
export DEPLOYER_PRIVATE_KEY="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
ADMIN_PK="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
ADMIN_ADDR="0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"
COMPANY_PK="0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d"
COMPANY_ADDR="0x70997970C51812dc3A010C7d01b50e0d17dc79C8"
INVESTOR1_PK="0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a"
INVESTOR1_ADDR="0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC"
INVESTOR2_PK="0x7c852118294e51e653712a81e05800f419141751be58f605c371e15141b007a6"
INVESTOR2_ADDR="0x90F79bf6EB2c4f870365E785982E1f101E93b906"

PASS=0
FAIL=0

pass() { echo "  ✓ $1"; PASS=$((PASS + 1)); }
fail() { echo "  ✗ $1"; FAIL=$((FAIL + 1)); }

# Strip cast annotations: "5000000000000000000 [5e18]" → "5000000000000000000"
clean() { echo "$1" | awk '{print $1}'; }

assert_eq() {
  local actual; actual=$(clean "$1")
  local expected; expected=$(clean "$2")
  if [ "$actual" = "$expected" ]; then pass "$3"; else fail "$3 (expected $expected, got $actual)"; fi
}

assert_gt() {
  local actual; actual=$(clean "$1")
  local expected; expected=$(clean "$2")
  if node -e "process.exit(BigInt('$actual') > BigInt('$expected') ? 0 : 1)"; then pass "$3"; else fail "$3 ($actual not > $expected)"; fi
}

echo "============================================"
echo "  IP Platform — Headless E2E Mechanism Test"
echo "============================================"
echo ""

# --- Deploy ---
echo "[1/7] Deploying CampaignFactory..."
DEPLOY_OUT=$($FORGE script script/Deploy.s.sol --broadcast --rpc-url $RPC --private-key $ADMIN_PK 2>&1)
FACTORY_ADDR=$(echo "$DEPLOY_OUT" | grep "CampaignFactory deployed at:" | awk '{print $NF}')
echo "  Factory: $FACTORY_ADDR"

if [ -z "$FACTORY_ADDR" ]; then
  echo "FATAL: deployment failed"
  echo "$DEPLOY_OUT"
  exit 1
fi

# Timestamps: start in 5 seconds, end in 10 seconds
NOW=$($CAST block latest --rpc-url $RPC --json | node -e "let d='';process.stdin.on('data',c=>d+=c);process.stdin.on('end',()=>process.stdout.write(String(Number(JSON.parse(d).timestamp))))")
START=$((NOW + 5))
END=$((NOW + 15))

# ========================================
# TEST CASE A: Successful campaign + claim
# ========================================
echo ""
echo "[2/7] Case A: Successful campaign (meets min raise)"

# Create campaign: min=1 ETH, max=10 ETH, price=0.01 ETH
$CAST send $FACTORY_ADDR "createCampaign(string,string,string,uint256,uint256,uint256,uint256,uint256,address)" \
  "Test Token A" "TTA" "ipfs://a" \
  $(cast to-wei 1) $(cast to-wei 10) $(cast to-wei 0.01) \
  $START $END "0x0000000000000000000000000000000000000000" \
  --rpc-url $RPC --private-key $COMPANY_PK > /dev/null 2>&1

CAMPAIGN_A=$(clean "$($CAST call $FACTORY_ADDR "getCampaign(uint256)(address)" 0 --rpc-url $RPC)")
echo "  Campaign A: $CAMPAIGN_A"

# Approve
$CAST send $FACTORY_ADDR "approveCampaign(uint256)" 0 --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1

STATUS_A=$($CAST call $CAMPAIGN_A "getStatus()(uint8)" --rpc-url $RPC)
assert_eq "$STATUS_A" "1" "Campaign A approved (status=1)"

# Wait for start
echo "  Waiting for campaign to go live..."
sleep 6

STATUS_A=$($CAST call $CAMPAIGN_A "getStatus()(uint8)" --rpc-url $RPC)
assert_eq "$STATUS_A" "3" "Campaign A live (status=3)"

# Investor1 commits 5 ETH
$CAST send $CAMPAIGN_A "commitETH()" --value $(cast to-wei 5) --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1

COMMITTED=$($CAST call $CAMPAIGN_A "totalCommitted()(uint256)" --rpc-url $RPC)
assert_eq "$COMMITTED" "$(cast to-wei 5)" "5 ETH committed"

# Wait for end
echo "  Waiting for campaign to end..."
sleep 12

STATUS_A=$($CAST call $CAMPAIGN_A "getStatus()(uint8)" --rpc-url $RPC)
assert_eq "$STATUS_A" "4" "Campaign A ended (status=4)"

# Finalize
$CAST send $CAMPAIGN_A "finalize()" --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1

FINALIZED=$($CAST call $CAMPAIGN_A "finalized()(bool)" --rpc-url $RPC)
SUCCESSFUL=$($CAST call $CAMPAIGN_A "successful()(bool)" --rpc-url $RPC)
assert_eq "$FINALIZED" "true" "Campaign A finalized"
assert_eq "$SUCCESSFUL" "true" "Campaign A successful"

# Claim tokens
TOKEN_A=$(clean "$($CAST call $CAMPAIGN_A "token()(address)" --rpc-url $RPC)")
$CAST send $CAMPAIGN_A "claimTokens()" --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1
TOKEN_BAL=$($CAST call $TOKEN_A "balanceOf(address)(uint256)" $INVESTOR1_ADDR --rpc-url $RPC)
assert_gt "$TOKEN_BAL" "0" "Investor1 received tokens ($TOKEN_BAL)"

CLAIMED=$($CAST call $CAMPAIGN_A "tokensClaimed(address)(bool)" $INVESTOR1_ADDR --rpc-url $RPC)
assert_eq "$CLAIMED" "true" "Investor1 tokens marked claimed"

# Company withdraw
$CAST send $CAMPAIGN_A "withdrawFunds()" --rpc-url $RPC --private-key $COMPANY_PK > /dev/null 2>&1
WITHDRAWN=$($CAST call $CAMPAIGN_A "fundsWithdrawn()(bool)" --rpc-url $RPC)
assert_eq "$WITHDRAWN" "true" "Company withdrew funds"

# ========================================
# TEST CASE B: Failed campaign + refund
# ========================================
echo ""
echo "[3/7] Case B: Failed campaign (below min raise)"

NOW=$($CAST block latest --rpc-url $RPC --json | node -e "let d='';process.stdin.on('data',c=>d+=c);process.stdin.on('end',()=>process.stdout.write(String(Number(JSON.parse(d).timestamp))))")
START_B=$((NOW + 5))
END_B=$((NOW + 15))

# Create campaign: min=10 ETH, max=100 ETH
$CAST send $FACTORY_ADDR "createCampaign(string,string,string,uint256,uint256,uint256,uint256,uint256,address)" \
  "Test Token B" "TTB" "ipfs://b" \
  $(cast to-wei 10) $(cast to-wei 100) $(cast to-wei 0.01) \
  $START_B $END_B "0x0000000000000000000000000000000000000000" \
  --rpc-url $RPC --private-key $COMPANY_PK > /dev/null 2>&1

CAMPAIGN_B=$(clean "$($CAST call $FACTORY_ADDR "getCampaign(uint256)(address)" 1 --rpc-url $RPC)")
echo "  Campaign B: $CAMPAIGN_B"

# Approve
$CAST send $FACTORY_ADDR "approveCampaign(uint256)" 1 --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1

sleep 6

# Investor1 commits only 5 ETH (below 10 ETH min)
INVESTOR1_BAL_BEFORE=$($CAST balance $INVESTOR1_ADDR --rpc-url $RPC)
$CAST send $CAMPAIGN_B "commitETH()" --value $(cast to-wei 5) --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1

echo "  Waiting for campaign to end..."
sleep 12

# Finalize — should fail
$CAST send $CAMPAIGN_B "finalize()" --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1

SUCCESSFUL_B=$($CAST call $CAMPAIGN_B "successful()(bool)" --rpc-url $RPC)
assert_eq "$SUCCESSFUL_B" "false" "Campaign B failed (below min)"

# Claim refund
$CAST send $CAMPAIGN_B "claimRefund()" --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1

REFUNDED=$($CAST call $CAMPAIGN_B "refundClaimed(address)(bool)" $INVESTOR1_ADDR --rpc-url $RPC)
assert_eq "$REFUNDED" "true" "Investor1 refund claimed"

# ========================================
# TEST CASE C: Oversubscribed + pro-rata
# ========================================
echo ""
echo "[4/7] Case C: Oversubscribed campaign (pro-rata allocation)"

NOW=$($CAST block latest --rpc-url $RPC --json | node -e "let d='';process.stdin.on('data',c=>d+=c);process.stdin.on('end',()=>process.stdout.write(String(Number(JSON.parse(d).timestamp))))")
START_C=$((NOW + 5))
END_C=$((NOW + 15))

# Create campaign: min=1 ETH, max=5 ETH
$CAST send $FACTORY_ADDR "createCampaign(string,string,string,uint256,uint256,uint256,uint256,uint256,address)" \
  "Test Token C" "TTC" "ipfs://c" \
  $(cast to-wei 1) $(cast to-wei 5) $(cast to-wei 0.01) \
  $START_C $END_C "0x0000000000000000000000000000000000000000" \
  --rpc-url $RPC --private-key $COMPANY_PK > /dev/null 2>&1

CAMPAIGN_C=$(clean "$($CAST call $FACTORY_ADDR "getCampaign(uint256)(address)" 2 --rpc-url $RPC)")
echo "  Campaign C: $CAMPAIGN_C"

$CAST send $FACTORY_ADDR "approveCampaign(uint256)" 2 --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1

sleep 6

# Investor1 commits 6 ETH, Investor2 commits 4 ETH → total 10, max 5 → 2x oversubscribed
$CAST send $CAMPAIGN_C "commitETH()" --value $(cast to-wei 6) --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1
$CAST send $CAMPAIGN_C "commitETH()" --value $(cast to-wei 4) --rpc-url $RPC --private-key $INVESTOR2_PK > /dev/null 2>&1

TOTAL_C=$($CAST call $CAMPAIGN_C "totalCommitted()(uint256)" --rpc-url $RPC)
assert_eq "$TOTAL_C" "$(cast to-wei 10)" "10 ETH total committed"

echo "  Waiting for campaign to end..."
sleep 12

$CAST send $CAMPAIGN_C "finalize()" --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1

SUCCESSFUL_C=$($CAST call $CAMPAIGN_C "successful()(bool)" --rpc-url $RPC)
assert_eq "$SUCCESSFUL_C" "true" "Campaign C successful"

# Check pro-rata allocation
# Investor1: 6/10 * 5 = 3 ETH accepted, 3 ETH refund
# Investor2: 4/10 * 5 = 2 ETH accepted, 2 ETH refund
ALLOC1=$($CAST call $CAMPAIGN_C "getAllocation(address)(uint256,uint256,uint256)" $INVESTOR1_ADDR --rpc-url $RPC)
ACCEPTED1=$(echo "$ALLOC1" | sed -n '1p')
REFUND1=$(echo "$ALLOC1" | sed -n '3p')
assert_eq "$ACCEPTED1" "$(cast to-wei 3)" "Investor1 accepted=3 ETH (pro-rata)"
assert_eq "$REFUND1" "$(cast to-wei 3)" "Investor1 refund=3 ETH"

ALLOC2=$($CAST call $CAMPAIGN_C "getAllocation(address)(uint256,uint256,uint256)" $INVESTOR2_ADDR --rpc-url $RPC)
ACCEPTED2=$(echo "$ALLOC2" | sed -n '1p')
REFUND2=$(echo "$ALLOC2" | sed -n '3p')
assert_eq "$ACCEPTED2" "$(cast to-wei 2)" "Investor2 accepted=2 ETH (pro-rata)"
assert_eq "$REFUND2" "$(cast to-wei 2)" "Investor2 refund=2 ETH"

# Claim tokens + refunds
$CAST send $CAMPAIGN_C "claimTokens()" --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1
$CAST send $CAMPAIGN_C "claimRefund()" --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1
$CAST send $CAMPAIGN_C "claimTokens()" --rpc-url $RPC --private-key $INVESTOR2_PK > /dev/null 2>&1
$CAST send $CAMPAIGN_C "claimRefund()" --rpc-url $RPC --private-key $INVESTOR2_PK > /dev/null 2>&1

TOKEN_C=$(clean "$($CAST call $CAMPAIGN_C "token()(address)" --rpc-url $RPC)")
TOK_BAL1=$($CAST call $TOKEN_C "balanceOf(address)(uint256)" $INVESTOR1_ADDR --rpc-url $RPC)
TOK_BAL2=$($CAST call $TOKEN_C "balanceOf(address)(uint256)" $INVESTOR2_ADDR --rpc-url $RPC)
assert_gt "$TOK_BAL1" "0" "Investor1 received tokens"
assert_gt "$TOK_BAL2" "0" "Investor2 received tokens"

REFUND_CLAIMED1=$($CAST call $CAMPAIGN_C "refundClaimed(address)(bool)" $INVESTOR1_ADDR --rpc-url $RPC)
REFUND_CLAIMED2=$($CAST call $CAMPAIGN_C "refundClaimed(address)(bool)" $INVESTOR2_ADDR --rpc-url $RPC)
assert_eq "$REFUND_CLAIMED1" "true" "Investor1 refund claimed"
assert_eq "$REFUND_CLAIMED2" "true" "Investor2 refund claimed"

# ========================================
# TEST CASE D: Emergency pause
# ========================================
echo ""
echo "[5/7] Case D: Emergency pause blocks operations"

NOW=$($CAST block latest --rpc-url $RPC --json | node -e "let d='';process.stdin.on('data',c=>d+=c);process.stdin.on('end',()=>process.stdout.write(String(Number(JSON.parse(d).timestamp))))")
START_D=$((NOW + 5))
END_D=$((NOW + 60))

$CAST send $FACTORY_ADDR "createCampaign(string,string,string,uint256,uint256,uint256,uint256,uint256,address)" \
  "Test Token D" "TTD" "ipfs://d" \
  $(cast to-wei 1) $(cast to-wei 10) $(cast to-wei 0.01) \
  $START_D $END_D "0x0000000000000000000000000000000000000000" \
  --rpc-url $RPC --private-key $COMPANY_PK > /dev/null 2>&1

CAMPAIGN_D=$(clean "$($CAST call $FACTORY_ADDR "getCampaign(uint256)(address)" 3 --rpc-url $RPC)")
$CAST send $FACTORY_ADDR "approveCampaign(uint256)" 3 --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1

sleep 6

# Pause
$CAST send $FACTORY_ADDR "pause()" --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1
PAUSED=$($CAST call $FACTORY_ADDR "paused()(bool)" --rpc-url $RPC)
assert_eq "$PAUSED" "true" "Factory paused"

# Try to commit — should fail
COMMIT_RESULT=$($CAST send $CAMPAIGN_D "commitETH()" --value $(cast to-wei 1) --rpc-url $RPC --private-key $INVESTOR1_PK 2>&1 || true)
if echo "$COMMIT_RESULT" | grep -qi "revert\|error\|fail"; then
  pass "Commit blocked while paused"
else
  fail "Commit should have been blocked while paused"
fi

# Unpause
$CAST send $FACTORY_ADDR "unpause()" --rpc-url $RPC --private-key $ADMIN_PK > /dev/null 2>&1
PAUSED=$($CAST call $FACTORY_ADDR "paused()(bool)" --rpc-url $RPC)
assert_eq "$PAUSED" "false" "Factory unpaused"

# Commit should work now
$CAST send $CAMPAIGN_D "commitETH()" --value $(cast to-wei 1) --rpc-url $RPC --private-key $INVESTOR1_PK > /dev/null 2>&1
COMMITTED_D=$($CAST call $CAMPAIGN_D "totalCommitted()(uint256)" --rpc-url $RPC)
assert_eq "$COMMITTED_D" "$(cast to-wei 1)" "Commit succeeds after unpause"

# ========================================
# TEST CASE E: Access control
# ========================================
echo ""
echo "[6/7] Case E: Access control enforcement"

# Non-admin tries to approve
APPROVE_RESULT=$($CAST send $FACTORY_ADDR "approveCampaign(uint256)" 3 --rpc-url $RPC --private-key $INVESTOR1_PK 2>&1 || true)
if echo "$APPROVE_RESULT" | grep -qi "revert\|error\|fail"; then
  pass "Non-admin cannot approve"
else
  fail "Non-admin should not be able to approve"
fi

# Non-admin tries to pause
PAUSE_RESULT=$($CAST send $FACTORY_ADDR "pause()" --rpc-url $RPC --private-key $INVESTOR1_PK 2>&1 || true)
if echo "$PAUSE_RESULT" | grep -qi "revert\|error\|fail"; then
  pass "Non-admin cannot pause"
else
  fail "Non-admin should not be able to pause"
fi

# Non-company tries to withdraw from campaign A
WITHDRAW_RESULT=$($CAST send $CAMPAIGN_A "withdrawFunds()" --rpc-url $RPC --private-key $INVESTOR1_PK 2>&1 || true)
if echo "$WITHDRAW_RESULT" | grep -qi "revert\|error\|fail"; then
  pass "Non-company cannot withdraw"
else
  fail "Non-company should not be able to withdraw"
fi

# ========================================
# RESULTS
# ========================================
echo ""
echo "[7/7] Campaign count verification"
COUNT=$($CAST call $FACTORY_ADDR "campaignCount()(uint256)" --rpc-url $RPC)
assert_eq "$COUNT" "4" "Factory has 4 campaigns"

echo ""
echo "============================================"
echo "  Results: $PASS passed, $FAIL failed"
echo "============================================"

if [ "$FAIL" -gt 0 ]; then exit 1; fi
