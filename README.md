# Starknet Counter DApp

A live decentralized application on the Starknet Sepolia Testnet. This project demonstrates how to build a responsive Flutter frontend that interacts directly with Cairo smart contracts using **Starknet.js** logic for secure blockchain communication.

🔗 **Live Demo:** [starknetcounter.web.app](https://starknetcounter.web.app)

## ⚡ How to Use

1.  **Connect Wallet:** Open the app and click "Connect Wallet". It supports both **Argent X** and **Braavos**.
2.  **Check Balances:** The app automatically fetches your **STRK** and **USDC** balances from the blockchain.
3.  **Interact:**
    * Enter a number in the input field.
    * Click **Increment** or **Decrement**.
    * Approve the transaction in your wallet popup.
4.  **Real-Time Updates:** Wait for the green confirmation toast. The counter updates automatically once the transaction is confirmed on the network.

## 🛠️ Built With

* **Frontend:** Flutter (Web)
* **Blockchain Logic:** Starknet.js (for RPC and Wallet interactions)
* **Smart Contract:** Cairo v2
* **Network:** Starknet Sepolia

## 📜 Contract Details

You can verify the contract interactions on the block explorer:

* **Network:** Starknet Sepolia
* **Contract Address:** `0x0217cb95a4781c9c43f71d8cdeb71b98e3b353a4bf95bed4dd6016317b5ac802`

## 💻 Local Setup

If you want to run this locally:

1.  **Clone the repo:**
    ```bash
    git clone [https://github.com/stayzappy/starknet_africa_assignment.git](https://github.com/stayzappy/starknet_africa_assignment.git)
    cd starknet-counter-dapp
    ```

2.  **Install dependencies:**
    ```bash
    flutter pub get
    ```

3.  **Run:**
    ```bash
    flutter run -d chrome
    ```
