//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Script, console} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {Raffle} from "../src/Raffle.sol";
import {DevOpsTools} from "lib/foundry-devops/src/DevOpsTools.sol";

contract EnterRaffle is Script {
    function enterRaffleUsingConfig() public {
        HelperConfig helperConfig = new HelperConfig();
        uint256 entranceFee = helperConfig.getConfig().entranceFee;
        address account = helperConfig.getConfig().account;
        address mostRecentRaffle = DevOpsTools.get_most_recent_deployment("Raffle", block.chainid);
        enterRaffle(mostRecentRaffle, entranceFee, account);
    }

    function enterRaffle(address raffleAddress, uint256 entranceFee, address account) public {
        console.log("Entering raffle at address: ", raffleAddress);
        console.log("With entrance fee: ", entranceFee);
        console.log("Using account: ", account);
        
        vm.startBroadcast(account);
        Raffle(payable(raffleAddress)).enterRaffle{value: entranceFee}();
        vm.stopBroadcast();
        
        console.log("Successfully entered the raffle!");
    }

    function run() external {
        enterRaffleUsingConfig();
    }
}