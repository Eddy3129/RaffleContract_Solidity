// Layout of the contract file:
// version
// imports
// errors
// interfaces, libraries, contract

// Inside Contract:
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// view & pure functions

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {VRFConsumerBaseV2Plus} from "@chainlink/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";

/**
 * @title Raffle contract
 * @author Eddy
 * @notice This contract is for creating a simple raffle
 * @dev Implements Chainlink VRFv2.5
 */
contract Raffle is VRFConsumerBaseV2Plus {
    error Raffle__SendMoreToEnterRaffle();
    error Raffle__NotEnoughTimePassed();
    error Raffle__NotEnoughPlayers();
    error Raffle__TransferFailed();
    error Raffle__NotOpen();
    error Raffle__UpkeepNotNeeded(uint256 currentBalance, uint256 numPlayers, RaffleState raffleState);

    /*Type declarations*/
    enum RaffleState {
        OPEN,
        CALCULATING
    }

    uint256 private immutable ENTRANCE_FEE;
    // @dev The interval at which the raffle is run
    uint256 private immutable INTERVAL;
    address payable[] private s_players;
    // @dev The timestamp at which the raffle was last run
    uint256 private s_lastTimestamp;
    bytes32 private immutable KEYHASH;
    uint256 private immutable SUB_ID;
    uint16 private constant REQUEST_CONFIRMATIONS = 3;
    uint32 private immutable CALLBACK_GAS_LIMIT;
    uint32 private constant NUM_WORDS = 1;
    address private s_recentWinner;
    RaffleState private s_raffleState;

    /*Events*/
    event EnteredRaffle(address indexed player);
    event WinnerPicked(address indexed winner);
    event RequestedRaffleWinner(uint256 indexed requestId);

    //inherits contract, need pass tge params in constructor from own constructor
    constructor(
        uint256 entranceFee,
        uint256 interval,
        address vrfCoordinator,
        bytes32 gasLane,
        uint256 subId,
        uint32 callbackGasLimit
    ) VRFConsumerBaseV2Plus(vrfCoordinator) {
        ENTRANCE_FEE = entranceFee;
        INTERVAL = interval;
        s_lastTimestamp = block.timestamp;
        KEYHASH = gasLane;
        SUB_ID = subId;
        CALLBACK_GAS_LIMIT = callbackGasLimit;
        s_raffleState = RaffleState.OPEN;
    }

    function enterRaffle() external payable {
        //this costs more gas (storing strings)
        //require(msg.value >= ENTRANCE_FEE, "Raffle: Not enough ETH");
        if (msg.value < ENTRANCE_FEE) {
            revert Raffle__SendMoreToEnterRaffle();
        }
        if (s_raffleState != RaffleState.OPEN) {
            revert Raffle__NotOpen();
        }
        s_players.push(payable(msg.sender));
        emit EnteredRaffle(msg.sender);
    }

    //When winner is picked
    //@dev This function is called by the Chainlink VRF Coordinator when it receives a valid VRF proof
    function checkUpkeep(bytes memory /* checkData */ )
        public
        view
        returns (bool upkeepNeeded, bytes memory /* performData */ )
    {
        bool timeHasPassed = (block.timestamp - s_lastTimestamp >= INTERVAL);
        bool hasPlayers = (s_players.length > 0);
        bool isOpen = (s_raffleState == RaffleState.OPEN);
        upkeepNeeded = (timeHasPassed && hasPlayers && isOpen);
        return (upkeepNeeded, "0x0");
    }

    // Get a random number, and pick a player, and automatically call
    function performUpkeep(bytes calldata /* performData */ ) external {
        // Check specific conditions for detailed error messages
        bool timeHasPassed = (block.timestamp - s_lastTimestamp >= INTERVAL);
        bool hasPlayers = (s_players.length > 0);
        bool isOpen = (s_raffleState == RaffleState.OPEN);
        
        if (!timeHasPassed) {
            revert Raffle__NotEnoughTimePassed();
        }
        if (!hasPlayers) {
            revert Raffle__NotEnoughPlayers();
        }
        if (!isOpen) {
            revert Raffle__NotOpen();
        }
        s_raffleState = RaffleState.CALCULATING;
        VRFV2PlusClient.RandomWordsRequest memory request = VRFV2PlusClient.RandomWordsRequest({
            keyHash: KEYHASH,
            subId: SUB_ID,
            requestConfirmations: REQUEST_CONFIRMATIONS,
            callbackGasLimit: CALLBACK_GAS_LIMIT,
            numWords: NUM_WORDS,
            extraArgs: VRFV2PlusClient._argsToBytes(VRFV2PlusClient.ExtraArgsV1({nativePayment: false})) // new parameter
        });
        uint256 requestId = s_vrfCoordinator.requestRandomWords(request); // Uncomment this!
        emit RequestedRaffleWinner(requestId);
    }

    //CEI: Check, Effects, Interactions
    function fulfillRandomWords(uint256 /* requestId */, uint256[] calldata randomWords) internal override {
        //Effect (State Changes)
        uint256 indexOfWinner = randomWords[0] % s_players.length;
        address payable winner = s_players[indexOfWinner];
        s_recentWinner = winner;
        s_raffleState = RaffleState.OPEN;
        //reset to blank array and new timestamp
        s_players = new address payable[](0);
        s_lastTimestamp = block.timestamp;
        emit WinnerPicked(winner);
        //Interaction (External Calls)
        (bool success,) = winner.call{value: address(this).balance}("");
        if (!success) {
            revert Raffle__TransferFailed();
        }
    }

    /**
     * Getter functions
     */
    function getEntranceFee() external view returns (uint256) {
        return ENTRANCE_FEE;
    }

    function getRaffleState() external view returns (RaffleState) {
        return s_raffleState;
    }

    function getPlayer(uint256 index) external view returns (address) {
        return s_players[index];
    }

    function getLastTimestamp() external view returns (uint256) {
        return s_lastTimestamp;
    }

    function getRecentWinner() external view returns (address) {
        return s_recentWinner;
    }
}
