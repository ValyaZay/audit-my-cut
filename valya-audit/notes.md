1. rewards = [3, 1] - absolute values or parts?

2. the manager takes a cut of the remaining pool - where is it?
3. authorized claimants - is it so?
4. is claim period is always 90 days ?
5. is it possible to closeContest without any claim?


flow

address[] players = [player1, player2];
rewards           = [500, 500];
totalRewards      = 1000;

| flow              | conManBalance | player1bal | player2bal | remainingRewards | potBal |
| ----------------- | ------------- | ---------- | ---------- | ---------------- | ------ |
| create contest    | 0             | 0          | 0          | 1000             | 0      |
| fund contest      | 0             | 0          | 0          | 1000             | 1000   |
| claimCut(palyer1) | 0             | 500        | 0          | 500              | 500    |
| 90 days passed    |               |            |            |                  |        |
| closeContest      | 50            | 725        | 0          | 500              | 225    |

1. from which balance weth are sent to player1 on claimCut?
2. why remaininRewards do not change after closeContest?
3. why player1 received +225 after closeContest - looks like (remainingRewards - conManBalance)  /  2
                                                                                 why exactly 50?   why 2? 
                                                                                    it is 10%      after cut "the remainder is distributed equally to those who  claimed in time!" 
                                                                                                   -> 1 should be?
                                                                                                   -> where is the second half? - in a pot
4. INVARIANT ? : `conManBalance + player1bal + player2bal + remainingRewards = totalRewards` - no!
5. INVARIANT 1: `conManBalance + player1bal + player2bal + potBal = totalRewards`
6. where do "Pot" balance go? is it possible to withdraw it? - no
7. where do "ContestManager" balance go? is it possible to withdraw it? - no
8. is it possible to prevent claim or close?
9. INVARIANT 2: when funded `remainingRewards should be == potBalance`


| #   | contract            | finding                                                    | severity | composed |     | posted |
| --- | ------------------- | ---------------------------------------------------------- | -------- | -------- | --- | ------ |
| 1   |                     | INVARIANT 1  (stateful fuzz)                               | H        |          |     |        |
| 2   |                     | INVARIANT 2 (may be checked in unit test)                  | H        | +        | +   |        |
| 3   | Pot                 | closePot may be called several times                       | H        | +        | +   |        |
| 4   | ContestManager,Pot  | loop on an array of an arbitrary length - possible DoS     | M        | +        |     |        |
| 5   | ContestManger       | possible inconsistency in players and rewards length       | M        | +        | +   |        |
| 6   | ContestManager      | funds trapped forever                                      | H        | +        |     |        |
| 7   | Pot                 | claimants receive less than deserve                        | H        | +        | +   |        |
| 8   | Pot                 | funds a trapped forever                                    | H        | +        |     |        |
| 9   | ContestManager      | possible discrepancy between sumOfRewards and totalRewards | H        | +        | +   |        |
| 10  | Pot                 | economically impractical to close a contest                | H        | +        |     |        |
| 11  | ContestManager, Pot | not evaluated return value of transfer                     | L        | +        | +   |        |
| 12  | Pot                 | not needed vars                                            | L        |          |     |        |
