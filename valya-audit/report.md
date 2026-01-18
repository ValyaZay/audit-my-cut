---
title: MyCut Security Review
author: Valya Zaitseva
date: January 16, 2026
header-includes:
  - \usepackage{titling}
  - \usepackage{graphicx}
---

\begin{titlepage}
    \centering
    \begin{figure}[h]
        \centering
        \includegraphics[width=0.5\textwidth]{logo.pdf} 
    \end{figure}
    \vspace*{2cm}
    {\Huge\bfseries MyCut Security Review\par}
    \vspace{1cm}
    {\Large Initial Version\par}
    \vspace{2cm}
    {\Large\itshape Valya Zaitseva\par}
    \vfill
    {\large \today\par}
\end{titlepage}

\maketitle

<!-- Your report starts here! -->

Prepared by: [Valya Zaitseva](linkedin.com/in/vallzay/)

# Table of Contents
- [Table of Contents](#table-of-contents)
- [Protocol Summary](#protocol-summary)
- [Disclaimer](#disclaimer)
- [Risk Classification](#risk-classification)
- [Audit Details](#audit-details)
  - [Scope](#scope)
  - [Roles](#roles)
- [Executive Summary](#executive-summary)
  - [Issues found](#issues-found)
- [Findings](#findings)
  - [High](#high)
    - [\[H-1\] `Pot::remainingRewards` should be equal to a balance of `Pot.sol` as it reflects the internal accounting of a protocol](#h-1-potremainingrewards-should-be-equal-to-a-balance-of-potsol-as-it-reflects-the-internal-accounting-of-a-protocol)
    - [\[H-2\] `Pot::closePot()` may be called several times causing inflation of pot balance and players balance](#h-2-potclosepot-may-be-called-several-times-causing-inflation-of-pot-balance-and-players-balance)
    - [\[H-3\] Tokens are trapped in `ContestManager.sol` forever because no function allow to withdraw them](#h-3-tokens-are-trapped-in-contestmanagersol-forever-because-no-function-allow-to-withdraw-them)
    - [\[H-4\] Claimants receive less rewards than they deserve due to incorrect `claimantCut` calculation in `Pot::closePot` and `Pot.sol` holds the difference](#h-4-claimants-receive-less-rewards-than-they-deserve-due-to-incorrect-claimantcut-calculation-in-potclosepot-and-potsol-holds-the-difference)
    - [\[H-5\] Tokens are trapped in `Pot.sol` forever because no function allow to withdraw them](#h-5-tokens-are-trapped-in-potsol-forever-because-no-function-allow-to-withdraw-them)
    - [\[H-6\] Possible discrepancy between sum of all rewards and `totalRewards` causes incorrect accounting and may lead to underflow error](#h-6-possible-discrepancy-between-sum-of-all-rewards-and-totalrewards-causes-incorrect-accounting-and-may-lead-to-underflow-error)
    - [\[H-7\] No protocol profit and it may be economically impractical to close a contest](#h-7-no-protocol-profit-and-it-may-be-economically-impractical-to-close-a-contest)
    - [\[M-1\] Unbound array of players may cause `OutOfGas` error and `DoS` attack](#m-1-unbound-array-of-players-may-cause-outofgas-error-and-dos-attack)
    - [\[M-2\] Possible inconsistency in `players` and `rewards` arrays length prevents contest creation](#m-2-possible-inconsistency-in-players-and-rewards-arrays-length-prevents-contest-creation)
    - [\[L-1\] The return value of `ERC20:transfer()` and `ERC20:transferFrom()` functions in never evaluated which may lead to silent fail of token transfer.](#l-1-the-return-value-of-erc20transfer-and-erc20transferfrom-functions-in-never-evaluated-which-may-lead-to-silent-fail-of-token-transfer)

# Protocol Summary

MyCut is a contest rewards distribution protocol which allows the set up and management of multiple rewards distributions, allowing authorized claimants 90 days to claim before the manager takes a cut of the remaining pool and the remainder is distributed equally to those who claimed in time!

# Disclaimer

As a solo reviewer, I make every effort to identify as many vulnerabilities in the code within the given time period, but hold no responsibility for the findings provided in this document. A security audit is not an endorsement of the underlying business or product. The audit was time-boxed, and the review of the code was solely on the security aspects of the Solidity implementation of the contracts.

# Risk Classification

|            |        | Impact |        |     |
| ---------- | ------ | ------ | ------ | --- |
|            |        | High   | Medium | Low |
|            | High   | H      | H/M    | M   |
| Likelihood | Medium | H/M    | M      | M/L |
|            | Low    | M      | M/L    | L   |

We use the [CodeHawks](https://docs.codehawks.com/hawks-auditors/how-to-evaluate-a-finding-severity) severity matrix to determine severity. See the documentation for more details.

# Audit Details 
## Scope 
- src/
- *ContestManager.sol*
- *Pot.sol*

## Roles
Owner/Admin (Trusted) - Is able to create new Pots, close old Pots when the claim period has elapsed and fund Pots
User/Player - Can claim their cut of a Pot

# Executive Summary
## Issues found
| Severity | Number of issues found |
| -------- | ---------------------- |
| High     | 7                      |
| Medium   | 2                      |
| Low      | 1                      |

# Findings
## High

### [H-1] `Pot::remainingRewards` should be equal to a balance of `Pot.sol` as it reflects the internal accounting of a protocol
- *Impact: High*
- *Likelihood: High*

**Root + Impact**

**Description**

* The protocol's invariant `remainingRewards should be equal to pot balance` proves a protocol solvency.
  
* When a Pot is created, the value of `remainingRewards` is assigned equal to `totalRewards`. When a Pot is funded, exactly `totalRewards` amount is transferred to `Pot.sol`. This means that `remainingRewards` reflects `balanceOf(pot)` and these two values should be synchronized.

* A pot may be funded several times, but `remainingRewards` is not synchronized with a new balance.
  
* `remainingRewards` value is not assigned to zero or synchronized with a pot balance when `Pot::closePot()` function is called.

`Pot.sol` constructo assignes `remainingRewards` equal to `totalRewards` in constructor:
```solidity
constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
        i_players = players;
        i_rewards = rewards;
        i_token = token;
        i_totalRewards = totalRewards;
@>      remainingRewards = totalRewards;
        i_deployedAt = block.timestamp;

        // i_token.transfer(address(this), i_totalRewards);
        for (uint256 i = 0; i < i_players.length; i++) {
            playersToRewards[i_players[i]] = i_rewards[i];
        }
    }
```

`ContestManager::fundContest` transfers `totalRewards` and sets a `Pot.sol` balance:
```solidity
function fundContest(uint256 index) public onlyOwner {        
        Pot pot = Pot(contests[index]);
        IERC20 token = pot.getToken();
        uint256 totalRewards = contestToTotalRewards[address(pot)];

        if (token.balanceOf(msg.sender) < totalRewards) {
            revert ContestManager__InsufficientFunds();
        }
@>        token.transferFrom(msg.sender, address(pot), totalRewards);
    }
```

`remainingRewards` is not zeroed or synchronized with a pot balance, allowing it to be more than balance and causing a protocol insolvency:
```solidity
function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
@>        if (remainingRewards > 0) {
            uint256 managerCut = remainingRewards / managerCutPercent;
            i_token.transfer(msg.sender, managerCut);
            uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
            for (uint256 i = 0; i < claimants.length; i++) {
                _transferReward(claimants[i], claimantCut);
            }
        }
    }
```

**Risk**

**Likelihood:**

* The issue occurs at the very beginning of the contest, when not-funded pot already has `remainingRewards` which means that a contest is ready to be started, but it was not funded yet and it is insolvent.
* Once a pot is funded, the invariant `remainingRewards should be equal to pot balance` holds till a `Pot::closePot()` function is called - `remainingRewards` is never zeroed or synchronized with a pot balance.

**Impact:**

* The issue breaks invariant `remainingRewards should be equal to pot balance` and reveals a protocol insolvency when remainingRewards exceed balance, which mean that it will not be possible to pay claimants cuts.

**Proof of Concept:**
Values of `remainingRewards` and `Pot.sol` balance are not equal during a protocol lifecycle. 
Please, add the following test to `TestMyCut.t.sol`:

```solidity
function test_remainingRewardsIsNotEqualToPotBalance() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);
        
        uint256 potBalInitial = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsInitial = Pot(contest).getRemainingRewards();
        // remainingRewards != pot balance
        assertGt(remainingRewardsInitial, potBalInitial);
        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        uint256 potBalFunded = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsFunded = Pot(contest).getRemainingRewards();
        // remainingRewards == pot balance
        assertEq(potBalFunded, remainingRewardsFunded);

        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();

        uint256 potBalClaimed = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsClaimed = Pot(contest).getRemainingRewards();
        // remainingRewards == pot balance
        assertEq(potBalClaimed, remainingRewardsClaimed);

        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest); 
        vm.stopPrank();

        uint256 potBalFinal = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsFinal = Pot(contest).getRemainingRewards();
        // remainingRewards != pot balance
        assertGt(remainingRewardsFinal, potBalFinal);
    }
```

**Recommended Mitigation:**
It is recommended to synchronize `remainingRewards` with a pot balance and account additionally transferred funds in `Pot::remainingRewards`:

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
        uint256 claimantCut = (remainingRewards - managerCut) / i_players.length; 
        for (uint256 i = 0; i < claimants.length; i++) {
            _transferReward(claimants[i], claimantCut);
        }
    }
}
```

### [H-2] `Pot::closePot()` may be called several times causing inflation of pot balance and players balance
- *Impact: High*
- *Likelihood: High*

**Root + Impact**

**Description:**

* When the contest is considered as done, the owner calls `Pot::closePot()` and the rewards should be distributed among claimants and a contest manager, and it is logically correct that the `remainingRewards` should be assigned to zero, but this never happens.

```solidity
function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
@>      if (remainingRewards > 0) {
@>          uint256 managerCut = remainingRewards / managerCutPercent;
            i_token.transfer(msg.sender, managerCut);

@>          uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
            for (uint256 i = 0; i < claimants.length; i++) {
                _transferReward(claimants[i], claimantCut);
            }
        }
    }
```

**Risk**

**Likelihood**:

* The issue occurs because `remainingRewards` value is not zeroed when `Pot::closePot()` is called.

**Impact**:

* It it possible to call `Pot::closePot()` several times and the same amount of `remainingRewards` is used to calculate `managerCut` and `claimantCut`, so a manager and claimants receive extra funds and this may be done till there is enough tokens in the Pot.* 
* Also, it is possible to call `Pot::claimCut()` after `Pot::closePot()` and receive a reward back because `remainingRewards` is not zeroed.

**Proof of Concept:**
Please, add the following test `test_closeContestSeveralTimes` to `TestMyCut.t.sol`:

```solidity
address player3 = makeAddr("player3");
address player4 = makeAddr("player4");
address[] playersLocal = [player1, player2, player3, player4];

    function test_closeContestSeveralTimes_callClaimAfterCloseContest() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500, 500, 500];
        totalRewards = 2000;
        
        contest = ContestManager(conMan).createContest(playersLocal, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
               
        // one player claimed
        vm.startPrank(player1);
        Pot(contest).claimCut(); // 3 rewards are left
        vm.stopPrank();
        
        vm.warp(91 days);

        // close contest first time
        uint256 conManBalanceBeforeCloseContest1 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceBeforeCloseContest1 = ERC20Mock(weth).balanceOf(player1);
        vm.prank(user);
        ContestManager(conMan).closeContest(contest);
        uint256 conManBalanceAfterCloseContest1 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceAfterCloseContest1 = ERC20Mock(weth).balanceOf(player1);
        
        uint256 managerCut1 = conManBalanceAfterCloseContest1 - conManBalanceBeforeCloseContest1;
        console.log("managerCut1 ", managerCut1.toString());

        uint256 playerProfit1 = playerBalanceAfterCloseContest1 - playerBalanceBeforeCloseContest1;
        console.log("playerProfit1 ", playerProfit1.toString());

        // close contest second time
        uint256 conManBalanceBeforeCloseContest2 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceBeforeCloseContest2 = ERC20Mock(weth).balanceOf(player1);
        vm.prank(user);
        ContestManager(conMan).closeContest(contest);
        uint256 comManBalanceAfterCloseContest2 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceAfterCloseContest2 = ERC20Mock(weth).balanceOf(player1);

        uint256 managerCut2 = comManBalanceAfterCloseContest2 - conManBalanceBeforeCloseContest2;
        console.log("managerCut2 ", managerCut2.toString());

        uint256 playerProfit2 = playerBalanceAfterCloseContest2 - playerBalanceBeforeCloseContest2;
        console.log("playerProfit2 ", playerProfit2.toString());

        assertLt(managerCut1, managerCut1 + managerCut2);
        assertLt(playerProfit1, playerProfit1 + playerProfit2);

        // second player claimed
        uint256 player2BalanceBeforeClaim = ERC20Mock(weth).balanceOf(player2);
        vm.prank(player2);
        Pot(contest).claimCut(); 
        uint256 player2BalanceAfterClaim = ERC20Mock(weth).balanceOf(player2);
        uint256 player2ProfitAfterClaim = player2BalanceAfterClaim - player2BalanceBeforeClaim;
        console.log("player2ProfitAfterClaim ", player2ProfitAfterClaim.toString());
        assertGt(player2ProfitAfterClaim, 0);
    }
```
The logs show the actual doubled profit for a manager and a player after 2 consequent closings:
```
  managerCut1  150
  playerProfit1  337
  managerCut2  150
  playerProfit2  337
  player2ProfitAfterClaim  500
```

**Recommended Mitigation:**
The `remainingRewards` value should be assigned to zero once a contest is closed. Follow check-effect-interact pattern:

```diff
function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
-       if (remainingRewards > 0) {
+       if (remainingRewards == 0) {
+           return;
+       }
        uint256 managerCut = remainingRewards / managerCutPercent;
        uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
+       remainingRewards = 0;

        i_token.transfer(msg.sender, managerCut);
            
        for (uint256 i = 0; i < claimants.length; i++) {
            _transferReward(claimants[i], claimantCut);
        }
    }
}
```

### [H-3] Tokens are trapped in `ContestManager.sol` forever because no function allow to withdraw them
- *Impact: High*
- *Likelihood: High*

**Root + Impact**

**Description**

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

**Risk**

**Likelihood**:

* The issue occurs every time a contest is closed by an owner.

**Impact**:

* Transferred tokens to `ContestManager.sol` cannot be withdrawn and are trapped in the protocol forever.

**Proof of Concept:**

There is no way to withdraw funds from `ContestManager.sol`.

**Recommended Mitigation**
Add a `withdraw` function to `ContestManager.sol`:

```diff
+event FundsWithdrawn(address indexed to, uint256 indexed amount);

+function withdraw() public onlyOwner {
+        token.safeTransfer(msg.sender, token.balanceOf(address(this)));
+        emit FundsWithdrawn(msg.sender, token.balanceOf(address(this)));
+    }
```


### [H-4] Claimants receive less rewards than they deserve due to incorrect `claimantCut` calculation in `Pot::closePot` and `Pot.sol` holds the difference
- *Impact: High*
- *Likelihood: High*

**Root + Impact**

**Description:**

* It is stated in a protocol documentation that when a contest is closed and a manager takes his cut, 'the remainder is distributed equally to those who claimed in time!' but it is not distributed fairly.
* The remainder is divided by an amount of all players, not claimant, and this means that an eligible claimant will receive less than he should.
* The pot balance holds climantCuts for players that didn't claim.

```solidity
function closePot() external onlyOwner {
    if (block.timestamp - i_deployedAt < 90 days) {
        revert Pot__StillOpenForClaim();
    }
    if (remainingRewards > 0) {
        uint256 managerCut = remainingRewards / managerCutPercent;
        i_token.transfer(msg.sender, managerCut);
        
@>        uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
        for (uint256 i = 0; i < claimants.length; i++) {
            _transferReward(claimants[i], claimantCut);
        }
    }
```

**Risk**

**Likelihood**:

* The issue occurs every time the contest is closed and the remainder of a pool is distributed among claimants.

**Impact**:

* Eligible claimants receive less tokens than they deserve.

**Proof of Concept:**
Please, add the following test to `TestMyCut.sol`:

```solidity
function test_claimantReceiveLess_potHoldsDifference() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);
        
        uint256 potBalBefore = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalBefore ", potBalBefore.toString());
        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        // only one claimant
        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();

        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest); 
        vm.stopPrank();

        uint256 remainingRewards = Pot(contest).getRemainingRewards();
        uint256 managerPercent = 10;
        uint256 amountOfClaimers = 1;
        uint256 managerCut = remainingRewards / managerPercent;
        uint256 userClaimCutExpected = (remainingRewards - managerCut) / amountOfClaimers;
        uint256 userClaimCutActual = (remainingRewards - managerCut) / players.length;

        assertGt(userClaimCutExpected, userClaimCutActual);

        uint256 potBalAfter = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfter ", potBalAfter.toString());

        assertEq(potBalBefore, 0);
        assertEq(potBalAfter, userClaimCutActual);
    }
```

**Recommended Mitigation:**
Consider to divide remaining pool by the amount of claimants, not all players:

```diff
function closePot() external onlyOwner {
    if (block.timestamp - i_deployedAt < 90 days) {
        revert Pot__StillOpenForClaim();
    }
    if (remainingRewards > 0) {
        uint256 managerCut = remainingRewards / managerCutPercent;
        i_token.transfer(msg.sender, managerCut);
        
-        uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
+        uint256 claimantCut = (remainingRewards - managerCut) / claimants.length;

        for (uint256 i = 0; i < claimants.length; i++) {
            _transferReward(claimants[i], claimantCut);
        }
    }
```

### [H-5] Tokens are trapped in `Pot.sol` forever because no function allow to withdraw them
- *Impact: High*
- *Likelihood: High*

**Root + Impact:**

**Description:**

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

**Risk**

**Likelihood**:

* The issue occurs every time a contest is closed by an owner or the Pot is funded severul times via `ContestManager::fundContest()` function.

**Impact**:

* Tokens in `Pot.sol` cannot be withdrawn and are trapped in the protocol forever.

**Proof of Concept:**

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

**Recommended Mitigation**
1. Add a `withdraw` function to `Pot.sol` and withdraw tokens to `ContestManager.sol`:

```diff
+event FundsWithdrawn(address indexed to, uint256 indexed amount);

+function withdraw() public onlyOwner {
+        token.safeTransfer(msg.sender, token.balanceOf(address(this)));
+        emit FundsWithdrawn(msg.sender, token.balanceOf(address(this)));
+    }
```

2. Also, it may be acceptable to account additionally transferred funds in `Pot::remainingRewards` and fix incorrect `claimantCut` calculation:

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


### [H-6] Possible discrepancy between sum of all rewards and `totalRewards` causes incorrect accounting and may lead to underflow error
- *Impact: High*
- *Likelihood: High*

**Root + Impact**

**Description**

* To create a contest, user should pass an array of rewards for every player `uint256[] memory rewards` and the total rewards amount `uint256 totalRewards`. The total rewards amount is assigned to `remainingRewards` in the constructor of `Pot.sol` and this amount is decremented on every player's claim. If the sum of rewards from an array is not the same as `totalRewards` amount, the incorrect accounting and possible underflow will be when `Pot::claimCut()` and `Pot::closePot()` are called.

```solidity
constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
        i_players = players;
        i_rewards = rewards;
        i_token = token;
        i_totalRewards = totalRewards;
@>        remainingRewards = totalRewards;
        i_deployedAt = block.timestamp;

        // i_token.transfer(address(this), i_totalRewards);

        for (uint256 i = 0; i < i_players.length; i++) {
            playersToRewards[i_players[i]] = i_rewards[i];
        }
    }

function claimCut() public {
        address player = msg.sender;
        uint256 reward = playersToRewards[player];
        if (reward <= 0) {
            revert Pot__RewardNotFound();
        }
        playersToRewards[player] = 0;
@>        remainingRewards -= reward;
        claimants.push(player);
        _transferReward(player, reward);
    }
```

**Risk:**

**Likelihood**:

* The issue occurs when the sum of rewards is not equal to `totalRewards` parameter in `ContestManager::createContest()` function.

**Impact**:

* Depending of whether `totalRewards` is less or more than the sum of rewards in the array `uint256[] memory rewards`, the following scenarios may develop (remember that `totalRewards` value is assigned to `remainingRewards` in a Pot):
* - if (`totalRewards` < sum of rewards) - possible underflow in `Pot::claimCut()` when `remainingRewards -= reward;`;
* - if (`totalRewards` > sum of rewards) - the remaining amount will be more than it should be, then wrong 10% of manager's cut and wrong claimant cut will be sent to participants.

**Proof of Concept:**
Please, add the following test to `TestMyCut.t.sol` to see that the issue causes:
1. panic: arithmetic underflow or overflow when `totalRewards` < sum of rewards
2. wrong calculating of `remainingRewards` and `managersCut` when `totalRewards` > sum of rewards

```solidity
 function test_totalRewardAndRewardsSumDiscrepancy() public mintAndApproveTokens {
        // contest with totalRewards < sum of rewards
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 950;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();

        vm.startPrank(player2);
        vm.expectRevert(stdError.arithmeticError); // reverts with 'panic: arithmetic underflow or overflow'
        Pot(contest).claimCut();
        vm.stopPrank();

        // contest2 with totalRewards > sum of rewards
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1950;
        address contest2 = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(1);
        vm.stopPrank();

        vm.startPrank(player1);
        Pot(contest2).claimCut();
        vm.stopPrank();

        uint256 expectedRemainingRewards = 500;
        uint256 actualRemainingRewards = Pot(contest2).getRemainingRewards();
        assertGt(actualRemainingRewards, expectedRemainingRewards);

        vm.warp(91 days);

        // contest manager balance before close contest
        uint256 conManBalanceBeforeCloseContest = ERC20Mock(weth).balanceOf(conMan);

        vm.prank(user);
        ContestManager(conMan).closeContest(contest2);

        // contest manager balance after close contest
        uint256 conManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);

        uint256 managerCutPercent = 10;
        uint256 expectedManagerCut = expectedRemainingRewards / managerCutPercent;
        uint256 actualManagerCut = conManBalanceAfterCloseContest - conManBalanceBeforeCloseContest;
        assertGt(actualManagerCut, expectedManagerCut);
    }
```

**Recommended Mitigation:**

It will be more reliable to calculate `remainingRewards` in `Pot.sol` constructor based on values of rewards in `rewards` array rather than pass `totalRewards` to `ContestManager::createContest()` function and `Pot.sol` constructor:

Consider these changes in `Pot.sol`:
```diff
- uint256 private immutable i_totalRewards;

- constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
+ constructor(address[] memory players, uint256[] memory rewards, IERC20 token) {
        i_players = players;
        i_rewards = rewards;
        i_token = token;
-       i_totalRewards = totalRewards;
-       remainingRewards = totalRewards;
        i_deployedAt = block.timestamp;

        // i_token.transfer(address(this), i_totalRewards);

        for (uint256 i = 0; i < i_players.length; i++) {
            playersToRewards[i_players[i]] = i_rewards[i];
+           remainingRewards += i_rewards[i];
        }
    }
```

Consider these changes in `ContestManager::createContest()`:
```diff
-function createContest(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards)
+function createContest(address[] memory players, uint256[] memory rewards, IERC20 token)
        public
        onlyOwner
        returns (address)
    {
-        Pot pot = new Pot(players, rewards, token, totalRewards);
+        Pot pot = new Pot(players, rewards, token);

        contests.push(address(pot));
-       contestToTotalRewards[address(pot)] = totalRewards;
+       contestToTotalRewards[address(pot)] = pot.getRemainingRewards()
        return address(pot);
    }
```

### [H-7] No protocol profit and it may be economically impractical to close a contest
- *Impact: High*
- *Likelihood: High*

**Root + Impact**

**Description:**

* By design, a `ContestManager.sol` contract receives 10% reward from pot's remaining rewards after the owner closed a contest. Before that during 90 days the participants are allowed to claim their reward. A contract will receive nothing if all participants decided to claim their reward or if the remaining reward is too small to cover even gas expenses.

```solidity
function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
        if (remainingRewards > 0) {
@>            uint256 managerCut = remainingRewards / managerCutPercent;
@>            i_token.transfer(msg.sender, managerCut);
            
            uint256 claimantCut = (remainingRewards - managerCut) / i_players.length; 
            for (uint256 i = 0; i < claimants.length; i++) {
                _transferReward(claimants[i], claimantCut);
            }
        }
}
```

**Risk**

**Likelihood**:

* The issue occurs when all players claimed their rewards before the contest is closed or when the manager's cut, which is 10% from remaining rewards, is too low to cover even gas expenses.

**Impact**:

* The purpose of the protocol is to have profit for players and an owner. The current design allows financial loss or absence of any profit for an owner.

**Proof of Concept:**
Pleade, add the following tests to `TestMyCut.t.sol`:
1. `test_economicallyImpracticalToCloseContest_whenAllPlayersClaimed` shows that when all players claimed their reward, there is nothing left for `managerCut`.
2. `test_economicallyImpracticalToCloseContest_whenRewardIsLessThanGasUsed` shows that `managerCut` is too small even to cover gas usage for `closeContest()` transaction.

```solidity
function test_economicallyImpracticalToCloseContest_whenAllPlayersClaimed() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        // all players claimed
        uint256 playersAmount = players.length;
        for(uint256 i = 0; i < playersAmount; i++){
            vm.startPrank(players[i]);
            Pot(contest).claimCut();
            vm.stopPrank();
        }
        uint256 conManBalanceBeforeCloseContest = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceBeforeCloseContest ", conManBalanceBeforeCloseContest.toString());        
        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest);
        vm.stopPrank();
        
        uint256 conManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceAfterCloseContest ", conManBalanceAfterCloseContest.toString());
        
        assertEq(conManBalanceAfterCloseContest - conManBalanceBeforeCloseContest, 0);
    }

    function test_economicallyImpracticalToCloseContest_whenRewardIsLessThanGasUsed() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
               
        // one player claimed
        vm.startPrank(player1);
        Pot(contest).claimCut(); // one reward is left -> is 10% is more than  gas used?
        vm.stopPrank();
        
        vm.warp(91 days);

        uint256 conManBalanceBeforeCloseContest = ERC20Mock(weth).balanceOf(conMan);

        //gas
        uint256 gasStart = gasleft();
        vm.txGasPrice(960000000);//0.96 gwei per unit of gas
        vm.prank(user);
        ContestManager(conMan).closeContest(contest);
        uint256 gasEnd = gasleft();
        uint256 gasUsed = (gasStart - gasEnd) * tx.gasprice;
        console.log("gas units used ", (gasStart - gasEnd).toString());
        console.log("gasUsed ", gasUsed.toString());

        uint256 comManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);

        uint256 managerCut = comManBalanceAfterCloseContest - conManBalanceBeforeCloseContest;
        console.log("managerCut ", managerCut.toString());

        assertGt(gasUsed, managerCut);
    }

```

**Recommended Mitigation:**

1. It may be acceptable to allow not all players to claim, so at least 1 reward of one player stays in the protocol.
2. Specify the minimum reward to cover at least gas expenses by 10% from it (at least 0.0005 ether)

```diff
+ uint256 public constant MINIMUM_REWARD_AMOUNT = 0.0005 ether;
+ error Pot__RewardIsLessThanMininumAllowed();
+ error Pot__CannotClaimTheLastReward();

constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
        i_players = players;
        i_rewards = rewards;
        i_token = token;
        i_totalRewards = totalRewards;
        remainingRewards = totalRewards;
        i_deployedAt = block.timestamp;

        // i_token.transfer(address(this), i_totalRewards);
        
        for (uint256 i = 0; i < i_players.length; i++) {
+           require(i_rewards[i] >= MINIMUM_REWARD_AMOUNT, Pot__RewardIsLessThanMininumAllowed());
            playersToRewards[i_players[i]] = i_rewards[i];
        }
    }

function claimCut() public {
        address player = msg.sender;
        uint256 reward = playersToRewards[player];
        if (reward <= 0) {
            revert Pot__RewardNotFound();
        }
        playersToRewards[player] = 0;
+        require((remainingRewards - reward) > 0, Pot__CannotClaimTheLastReward());
        remainingRewards -= reward;
        claimants.push(player);
        _transferReward(player, reward);
    }
```

### [M-1] Unbound array of players may cause `OutOfGas` error and `DoS` attack
- *Impact: High*
- *Likelihood: Low*

**Root + Impact**

**Description**

* To create a contest, user calls `ContestManager::createContest()` function, which accepts an array of players of arbitraty length and passes it to a `Pot.sol` constructor, where `for loop` iterates over players. If there are more than 14430 members in `address[] memory players`, the `OutOfGas` error occurs, contest creation will revert and a lot of gas will be spent. 

Here is `ContestManager::createContest()` function:
```solidity
@>    function createContest(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards)
            public
            onlyOwner
            returns (address)
        {        
            // Create a new Pot contract
            Pot pot = new Pot(players, rewards, token, totalRewards);
            contests.push(address(pot));
            contestToTotalRewards[address(pot)] = totalRewards;
            return address(pot);
        }
```

Here is a `Pot.sol` constructor:
```solidity
constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
        i_players = players;
        i_rewards = rewards;
        i_token = token;
        i_totalRewards = totalRewards;
        remainingRewards = totalRewards;
        i_deployedAt = block.timestamp;

        // i_token.transfer(address(this), i_totalRewards);
        
@>        for (uint256 i = 0; i < i_players.length; i++) {
            playersToRewards[i_players[i]] = i_rewards[i];
        }
    }
```

**Risk**

**Likelihood**:

* The issue occurs when more than 14430 players are sent to `ContestManager::createContest()` function.

**Impact**:

* If the user does not know about this limitation and attempts to create a contest, the contest will not be created and the gas will be spent.

**Proof of Concept:**
Please add the following fuzz test to the `TestMyCut.t.sol`. The max amount of `totalRewards` is type(uint96).max since it is big enough for any balance. The minimum amount of players, when the function `ContestManager::createContest()`  does not revert is 14429, so the test uses 14430 players to show the revert.

```solidity
function test_unboundPlayersAmount_cause_OutOfGas_and_memoryOOG_fuzz(uint256 totalRewardsFuzz, uint256 playersAmount) public {
        uint256 playersAmountWhenOutOfGaz = 14430;
        
        totalRewardsFuzz = bound(totalRewardsFuzz, playersAmountWhenOutOfGaz, type(uint96).max);
        playersAmount = bound(playersAmount, 0, playersAmountWhenOutOfGaz); //zero players is tested, 1 wei reward is tested
      
        // arrange owner
        uint256 currentUserBalance = ERC20Mock(address(weth)).balanceOf(user); 
        uint256 wethTotalSupply = weth.totalSupply();
        
        //to prevent overflow on mint consider totalSupply as well
        if(currentUserBalance + wethTotalSupply < totalRewardsFuzz){
            ERC20Mock(address(weth)).mint(user, totalRewardsFuzz - currentUserBalance - wethTotalSupply);
        }
        
        weth.approve(address(conMan), totalRewardsFuzz);

        uint256 oneReward = playersAmount == 0 ? totalRewardsFuzz : totalRewardsFuzz / playersAmount;
        uint256 totalRewardsRounded = playersAmount == 0 ? totalRewardsFuzz : oneReward * playersAmount;
      
        address[] memory playersLocal = new address[](playersAmount);
        uint256[] memory rewardsLocal = new uint256[](playersAmount);

         for(uint256 i = 0; i < playersAmount; i++){
            address player = vm.randomAddress();
            playersLocal[i] = player;
            rewardsLocal[i] = oneReward;
         }
        vm.prank(user);
        ContestManager(conMan).createContest(playersLocal, rewardsLocal, IERC20(ERC20Mock(weth)), totalRewardsRounded);
    }
```
The output of the test above is the following:

```
        -- [987656084] - new Pot@0x43e82d2718cA9eEF545A591dfbfD2035CD3eF9c0
                  -- emit OwnershipTransferred(previousOwner: 0x0000000000000000000000000000000000000000, newOwner: ContestManager: [0x7BD1119CEC127eeCDBa5DCA7d1Bd59986f6d7353])
@>                -- - [OutOfGas] 0x608060405234801561000f575f80fd5b5060043610610086575f3560e01c8063715018a611610059578063715018a6146100ec5780638da5cb5b146100f6578063c946e5dc1461011457
```

**Recommended Mitigation:**
To avoid this issue it is recommended:
1. Add the maximum amount of players as a constant. 
2. Add a custom error to notify about the issue.
3. Check a length of `players` array when a user attempts to create a new contest.

```diff
+ error ContestManager__MaximumAmountOfPlayersExceeded();
+ uint256 public constant MAXIMUM_AMOUNT_OF_PLAYERS = 1429;

function createContest(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards)
        public
        onlyOwner
        returns (address)
    {
+        require(players.length < MAXIMUM_AMOUNT_OF_PLAYERS, ContestManager__MaximumAmountOfPlayersExceeded());
        // Create a new Pot contract
        Pot pot = new Pot(players, rewards, token, totalRewards);
        contests.push(address(pot));
        contestToTotalRewards[address(pot)] = totalRewards;
        return address(pot);
    }
```
Also consider that it may be too gas intensive to create a contes and expenses on gas will not be covered by manager's cut, which may be even zero.


### [M-2] Possible inconsistency in `players` and `rewards` arrays length prevents contest creation
- *Impact: Medium*
- *Likelihood: Medium*

**Root + Impact**

**Description:**

* It is possible to pass arrays `address[] memory players` and `uint256[] memory rewards` of different length as params to `ContestManager::createContest()`, where the lengths are never validated.
* Later these arrays are passed to a `Pot.sol` constructor, where for each player from `address[] memory players` array a corresponding reward is assigned from a `uint256[] memory rewards` array and stored in a mapping `mapping(address => uint256) private playersToRewards`.

Here is `ContestManager::createContest()`:
```solidity
@> function createContest(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards)
        public
        onlyOwner
        returns (address)
    {
        // Create a new Pot contract
        Pot pot = new Pot(players, rewards, token, totalRewards);
        contests.push(address(pot));
        contestToTotalRewards[address(pot)] = totalRewards;
        return address(pot);
    }
```

Here is `Pot.sol` constructor:
```solidity
constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
        i_players = players;
        i_rewards = rewards;
        i_token = token;
        i_totalRewards = totalRewards;
        remainingRewards = totalRewards;
        i_deployedAt = block.timestamp;

        // i_token.transfer(address(this), i_totalRewards);

        for (uint256 i = 0; i < i_players.length; i++) {
@>            playersToRewards[i_players[i]] = i_rewards[i];
        }
    }
```

**Risk**

**Likelihood**:

* The issue will occur when amount of members in `players` array is more than an amount of members in `rewards` array in params of `ContestManager::createContest`

**Impact**:

* It will not be possible to create a Pot, the transaction will revert but gas for the previous actions in `createContest()` function and `Pot.sol` constructor will be vasted.

**Proof of Concept:**
Please, add the following test `test_revertsWhen_playersAndRewardsArraysLengthIsDifferent` to `TestMyCut.t.sol`.
The amount of players is less than amount of rewards in arrays - players.length > rewards.length.

```solidity
address player3 = makeAddr("player3");
address player4 = makeAddr("player4");
address[] playersLocal = [player1, player2, player3, player4];

function test_revertsWhen_playersAndRewardsArraysLengthIsDifferent() public mintAndApproveTokens {
        uint256 playersLocalLength = playersLocal.length;
        rewards = [500, 500, 500];
        uint256 rewardsLength = rewards.length;
        console.log("playersLocalLength ", playersLocalLength.toString()); // 4
        console.log("rewardsLength ", rewardsLength.toString()); // 3
        
        assertLt(rewardsLength, playersLocalLength);
        totalRewards = 2500;

        vm.prank(user);
        vm.expectRevert(stdError.indexOOBError);// fail with 'panic: array out-of-bounds access'
        contest = ContestManager(conMan).createContest(playersLocal, rewards, IERC20(ERC20Mock(weth)), totalRewards);
    }
```

**Recommended Mitigation:**
Check length of both arrays and revert if the lengths are not equal:

```diff
+error ContestManager__PlayersAmountIsNotEqualRewardsAmount();

function createContest(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards)
        public
        onlyOwner
        returns (address)
    {
+        require(players.length == rewards.length, ContestManager__PlayersAmountIsNotEqualRewardsAmount());
        // Create a new Pot contract
        Pot pot = new Pot(players, rewards, token, totalRewards);
        contests.push(address(pot));
        contestToTotalRewards[address(pot)] = totalRewards;
        return address(pot);
    }
```

### [L-1] The return value of `ERC20:transfer()` and `ERC20:transferFrom()` functions in never evaluated which may lead to silent fail of token transfer.
- *Impact: Low*
- *Likelihood: Low*

**Root + Impact**

**Description:**

* Some ERC20 tokens return `false` on failed transaction and do not revert. The return bool value of transfer() function is not checked and this may lead to wrong assumption that tokens are transferred when transfer() or transferFrom() returns false.

The issue is in the following code lines:
1. `Pot::closePot()`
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
    }
```
2. `Pot::_transferReward()`
```solidity
function _transferReward(address player, uint256 reward) internal {
@>        i_token.transfer(player, reward);
    }
```

3. `ContestManager::fundContest()`:
```solidity
function fundContest(uint256 index) public onlyOwner {
        Pot pot = Pot(contests[index]);
        IERC20 token = pot.getToken();
        uint256 totalRewards = contestToTotalRewards[address(pot)];

        if (token.balanceOf(msg.sender) < totalRewards) {
            revert ContestManager__InsufficientFunds();
        }

@>        token.transferFrom(msg.sender, address(pot), totalRewards);
    }
```

**Risk**

**Likelihood**:

* The issue occurs when there is an attempt to transfer a token that returns `false` when a transfer failed.

**Impact**:
* The protocol and user may compose a false assumption that transfer is successful, but it is not.

**Proof of Concept:**
Some tokens do not return revert of transfer failure - [ERC-20:no revert on failure](https://github.com/d-xo/weird-erc20?tab=readme-ov-file#no-revert-on-failure)

**Recommended Mitigation**
Use SafeERC20 from OpenZeppelin and the transaction will revert if the tranfer is not successful:

```diff
+ using SafeERC20 for IERC20;

function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
        if (remainingRewards > 0) {
            uint256 managerCut = remainingRewards / managerCutPercent;
-          i_token.transfer(msg.sender, managerCut);
+          i_token.safeTransfer(msg.sender, managerCut);
            uint256 claimantCut = (remainingRewards - managerCut) / i_players.length;
            for (uint256 i = 0; i < claimants.length; i++) {
                _transferReward(claimants[i], claimantCut);
            }
        }
    }

function _transferReward(address player, uint256 reward) internal {
-        i_token.transfer(player, reward);
+        i_token.safeTransfer(player, reward);
    }

function fundContest(uint256 index) public onlyOwner {
        Pot pot = Pot(contests[index]);
        IERC20 token = pot.getToken();
        uint256 totalRewards = contestToTotalRewards[address(pot)];

        if (token.balanceOf(msg.sender) < totalRewards) {
            revert ContestManager__InsufficientFunds();
        }

-        token.transferFrom(msg.sender, address(pot), totalRewards);
+        token.safeTransferFrom(msg.sender, address(pot), totalRewards);
    }
```

