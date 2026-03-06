// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Import ERC721 standard to create NFTs
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";

// Import Base64 library to convert SVGs (images) into strings
import {Base64} from "@openzeppelin/contracts/utils/Base64.sol";

// Import Strings library to turn numbers or addresses into strings
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";

// Import interface to get token symbol and decimals
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";

// Import Vault contract to read how much money is inside the vault
import {Vault} from "./Vault.sol";

// Contract for Vault NFTs
contract VaultNFT is ERC721 {
    using Strings for uint256; // Allows us to convert numbers to strings easily

    // Custom errors to save gas instead of using require()
    error NotFactory();    // When someone who is not the factory tries to call
    error ZeroAddress();   // When an address is 0x0
    error AlreadySet();    // When we try to set factory but it is already set

    // The address of the VaultFactory that can mint NFTs
    address public factory;

    // Keeps track of NFT IDs
    uint256 public nextTokenId;

    // Information about each vault
    struct VaultInfo {
        address vault;   // Vault contract address
        address token;   // ERC20 token the vault holds
        string  symbol;  // Token symbol like USDC
        uint8   decimals; // How many decimal places the token has
    }

    // Map NFT ID to vault info
    mapping(uint256 => VaultInfo) public vaultInfo;

    // ----------------------
    // Only the factory can call
    // ----------------------
    modifier onlyFactory() {
        if (msg.sender != factory) revert NotFactory();
        _;
    }

    // ----------------------
    // Constructor runs once when deploying this contract
    // ----------------------
    constructor() ERC721("VaultNFT", "VNFT") {} // Set NFT name and symbol

    // ----------------------
    // Set factory address (can only do this once)
    // ----------------------
    function setFactory(address _factory) external {
        if (_factory == address(0)) revert ZeroAddress(); // Check address is not 0
        if (factory  != address(0)) revert AlreadySet();  // Only set once
        factory = _factory; // Save factory address
    }

    // ----------------------
    // Mint a new NFT for a vault
    // ----------------------
    function mint(
        address to,       // Who will receive the NFT
        address vault,    // Vault contract address
        address token,    // Token used in the vault
        uint256 /*amount — no longer stored, read live*/ 
    ) external onlyFactory returns (uint256 id) {
        id = nextTokenId++; // Assign next NFT ID and increase the counter

        string memory symbol;
        uint8  decimals;

        // Try to read token symbol, default "???" if it fails
        try IERC20Metadata(token).symbol() returns (string memory s) { symbol = s; } catch { symbol = "???"; }

        // Try to read token decimals, default 18 if it fails
        try IERC20Metadata(token).decimals() returns (uint8 d) { decimals = d; } catch { decimals = 18; }

        // Save vault info for this NFT
        vaultInfo[id] = VaultInfo(vault, token, symbol, decimals);

        // Mint the NFT to the user
        _safeMint(to, id);
    }

    // ----------------------
    // Get NFT metadata (image + info)
    // ----------------------
    function tokenURI(uint256 id) public view override returns (string memory) {
        _requireOwned(id);                  // Check NFT exists
        VaultInfo memory v = vaultInfo[id]; // Get vault info

        // Read live total liquidity from the vault (how much money inside)
        uint256 liquidity = Vault(v.vault).totalLiquidity();

        // Create a simple SVG image for the NFT
        string memory svg = string(abi.encodePacked(
            '<svg xmlns="http://www.w3.org/2000/svg" width="350" height="350">',
            '<rect width="350" height="350" fill="#0f0c29" rx="16"/>',
            '<text x="175" y="60"  font-family="monospace" font-size="22" fill="#e0c3fc" text-anchor="middle" font-weight="bold">VAULT</text>',
            '<text x="175" y="100" font-family="monospace" font-size="16" fill="#a78bca" text-anchor="middle">', v.symbol, '</text>',
            '<text x="175" y="150" font-family="monospace" font-size="10" fill="#7b5ea7" text-anchor="middle">', Strings.toHexString(uint160(v.vault), 20), '</text>',
            '<text x="175" y="200" font-family="monospace" font-size="10" fill="#7b5ea7" text-anchor="middle">', Strings.toHexString(uint160(v.token), 20), '</text>',
            '<text x="175" y="260" font-family="monospace" font-size="14" fill="#e0c3fc" text-anchor="middle">TVL: ', _format(liquidity, v.decimals), " ", v.symbol, '</text>',
            '</svg>'
        ));

        // Convert the SVG into JSON metadata for the NFT
        string memory json = string(abi.encodePacked(
            '{"name":"Vault #', id.toString(), ' (', v.symbol, ')",',
            '"description":"On-chain vault NFT",',
            '"attributes":[{"trait_type":"Symbol","value":"', v.symbol, '"},',
            '{"trait_type":"TVL","value":"', _format(liquidity, v.decimals), '"}],',
            '"image":"data:image/svg+xml;base64,', Base64.encode(bytes(svg)), '"}'
        ));

        // Return metadata as base64 string
        return string(abi.encodePacked("data:application/json;base64,", Base64.encode(bytes(json))));
    }

    // ----------------------
    // Format token amount with decimals
    // ----------------------
    function _format(uint256 amount, uint8 decimals) internal pure returns (string memory) {
        if (decimals == 0) return amount.toString(); // If no decimals, just show number

        uint256 factor   = 10 ** decimals;          // Factor to separate whole & fraction
        uint256 whole    = amount / factor;         // Whole number part
        uint256 fraction = amount % factor;         // Fractional part

        bytes memory frac   = bytes(fraction.toString());       // Convert fraction to string
        bytes memory padded = new bytes(decimals);             // Preallocate string for padding
        uint256 pad = decimals - frac.length;                  // Number of leading zeros

        // Add leading zeros
        for (uint256 i = 0; i < pad; i++) padded[i] = "0";

        // Add the fractional digits
        for (uint256 i = 0; i < frac.length; i++) padded[pad + i] = frac[i];

        // Combine whole + "." + fraction
        return string(abi.encodePacked(whole.toString(), ".", string(padded)));
    }
}