# Title Tokens are trapped in `ContestManager.sol` forever because no function allow to withdraw them
Impact: High
Likelihood: High

# Root + Impact

## Description

* When a contest is over, a user calls `ContestManager::closeContest` to close a Pot. This function calls `Pot::closePot()` where `managerCut` is calculated and trasfered back to the `ContestManager.sol`. There is no way to withdraw tokens from `ContestManager.sol`.

Here are functions from `ContestManager.sol`:
```solidity
function closeContest(address contest) public onlyOwner {
    _closeContest(contest);
}

function _closeContest(address contest) internal {
    Pot pot = Pot(contest);
@>    pot.closePot();
}
```
Here is `Pot::closePot()` function, where tokens are transferred to msg.sender which is a `ContestManager.sol`:
```solidity
function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
        if (remainingRewards > 0) {
            uint256 managerCut = remainingRewards / managerCutPercent;
@>          i_token.transfer(msg.sender, managerCut);

            uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
            for (uint256 i = 0; i < claimants.length; i++) {
                _transferReward(claimants[i], claimantCut);
            }
        }
```

## Risk

**Likelihood**:

* The issue occurs every time a contest is closed by an owner.

**Impact**:

* Transferred tokens to `ContestManager.sol` cannot be withdrawn and are trapped in the protocol forever.

## Proof of Concept

There is no way to withdraw funds from `ContestManager.sol`.

## Recommended Mitigation
Add a `withdraw` function to `ContestManager.sol`:

```diff
+event FundsWithdrawn(address indexed to, uint256 indexed amount);

+function withdraw() public onlyOwner {
+        token.safeTransfer(msg.sender, token.balanceOf(address(this)));
+        emit FundsWithdrawn(msg.sender, token.balanceOf(address(this)));
+    }
```

