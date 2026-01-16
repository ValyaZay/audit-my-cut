# Title Tokens are trapped in `Pot.sol` forever because no function allow to withdraw them
Impact: High
Likelihood: High

# Root + Impact

## Description

* `Pot.sol` contract can be funded several times and that donations are not accounted in `remainingRewards`, so tokens just stay in a contract.
* Along with this, `Pot.sol` balance increases now when `Pot::closePot()` is called - there is incorrect calculation of claimantCut, which leads to that some tokens stay in `Pot.sol`

Here is `Pot::closePot()` function, where tokens are transferred to msg.sender which is a `ContestManager.sol`:
```solidity
function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
        if (remainingRewards > 0) {
            uint256 managerCut = remainingRewards / managerCutPercent;
            i_token.transfer(msg.sender, managerCut);

@>          uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
            for (uint256 i = 0; i < claimants.length; i++) {
                _transferReward(claimants[i], claimantCut);
            }
        }
```

## Risk

**Likelihood**:

* The issue occurs every time a contest is closed by an owner or the Pot is funded severul times via `ContestManager::fundContest()` function.

**Impact**:

* Tokens in `Pot.sol` cannot be withdrawn and are trapped in the protocol forever.

## Proof of Concept

There is no way to withdraw funds from `Pot.sol`. Tokens stay in `Pot.sol` after a contest is closed. Here is a test that proves that `Pot.sol` balance is not zero when contest is closed:

```solidity
function test_tokensStayInPot_whenContestIsClosed() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);
        
        uint256 potBalBefore = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalBefore ", potBalBefore.toString());
        
        ContestManager(conMan).fundContest(0); // + 1000 
        vm.stopPrank();        
        
        uint256 potBalBeforeClaim = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalBeforeClaim ", potBalBeforeClaim.toString());

        vm.startPrank(player1);
        Pot(contest).claimCut(); // -500 
        vm.stopPrank();

        uint256 potBalAfterClaim = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfterClaim ", potBalAfterClaim.toString());

        vm.prank(user);
        ContestManager(conMan).fundContest(0); // + 1000 

        uint256 potBalAfterFund2 = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfterFund2 ", potBalAfterFund2.toString());

        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest); // (500 - 50) / 2 = 225, i.e. -225 as claimantCut
        vm.stopPrank();

        uint256 expectedPotBalanceAfter = 1225;
        uint256 potBalAfter = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfter ", potBalAfter.toString());

        assertEq(potBalBefore, 0);
        assertEq(expectedPotBalanceAfter, potBalAfter);
        assertGt(potBalAfter, potBalBefore);
    }
```

## Recommended Mitigation
1. Add a `withdraw` function to `Pot.sol` and withdraw tokens to `ContestManager.sol`:

```diff
+event FundsWithdrawn(address indexed to, uint256 indexed amount);

+function withdraw() public onlyOwner {
+        token.safeTransfer(msg.sender, token.balanceOf(address(this)));
+        emit FundsWithdrawn(msg.sender, token.balanceOf(address(this)));
+    }
```

2. Also, it may be acceptable to account additionally transferred funds in `Pot::remainingRewards` and fix incorrect `claimantCut` calculation:
3. 
```diff
-uint256 private remainingRewards;

constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
    i_players = players;
    i_rewards = rewards;
    i_token = token;
    i_totalRewards = totalRewards;
-    remainingRewards = totalRewards;
    i_deployedAt = block.timestamp;

    // i_token.transfer(address(this), i_totalRewards);
    for (uint256 i = 0; i < i_players.length; i++) {
        playersToRewards[i_players[i]] = i_rewards[i];
    }
}

function closePot() external onlyOwner {
    if (block.timestamp - i_deployedAt < 90 days) {
        revert Pot__StillOpenForClaim();
    }
+   uint256 remainingRewards = i_token.balanceOf(address(this));
    if (remainingRewards > 0) {
        uint256 managerCut = remainingRewards / managerCutPercent;
        i_token.transfer(msg.sender, managerCut);
-       uint256 claimantCut = (remainingRewards - managerCut) / i_players.length; 
+       uint256 claimantCut = (remainingRewards - managerCut) / claimants.length; 
        for (uint256 i = 0; i < claimants.length; i++) {
            _transferReward(claimants[i], claimantCut);
        }
    }
}

```