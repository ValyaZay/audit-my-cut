# Title Unbound array of players may cause `OutOfGas` error and `DoS` attack

Impact: High
Likelihood: Low

# Root + Impact

## Description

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

## Risk

**Likelihood**:

* The issue occurs when more than 14430 players are sent to `ContestManager::createContest()` function.

**Impact**:

* If the user does not know about this limitation and attempts to create a contest, the contest will not be created and the gas will be spent.

## Proof of Concept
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
        ├─ [987656084] → new Pot@0x43e82d2718cA9eEF545A591dfbfD2035CD3eF9c0
            │   │   ├─ emit OwnershipTransferred(previousOwner: 0x0000000000000000000000000000000000000000, newOwner: ContestManager: [0x7BD1119CEC127eeCDBa5DCA7d1Bd59986f6d7353])
@>          │   │   └─ ← [OutOfGas] 0x608060405234801561000f575f80fd5b5060043610610086575f3560e01c8063715018a611610059578063715018a6146100ec5780638da5cb5b146100f6578063c946e5dc1461011457
```

## Recommended Mitigation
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
