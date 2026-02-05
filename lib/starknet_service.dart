import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe'; 

@JS('window')
external JSObject get window;

@JS()
extension type StarknetWallet._(JSObject _) implements JSObject {
  external JSPromise enable(); 
  external JSPromise isPreauthorized(); 
  external JSObject? get account;
  external JSAny? get selectedAddress; 
}

class StarknetService {
  final String contractAddress = "0x0217cb95a4781c9c43f71d8cdeb71b98e3b353a4bf95bed4dd6016317b5ac802";
  
  final String selectorGetCounter = "0x03370263ab53343580e77063a719a5865004caff7f367ec136a6cdd34b6786ca";
  final String selectorBalanceOf = "0x02e4263afad30923c891518314c3c95dbe830a16874e8abc5777a9a20b54c76e"; 

  final String strkAddress = "0x04718f5a0fc34cc1af16a1cdee98ffb20c31f5cd61d6ab07201858f4287c938d";
  final String usdcAddress = "0x0512feac6339ff7889822cb5aa2a86c848e9d392bb0e3e237c008674feed8343"; 
  
  // Confirmed Working RPC
  final String publicRpcUrl = "https://starknet-sepolia.infura.io/v3/d04233b670d4486cb34545d9049505d5";

  final List<String> knownUsdcAddresses = [
    "0x053b40a647cedfca6ca84f542a0fe36736031905a9639a7f19a3c1e66bfd5080", 
    "0x053c91253bc9682c04929ca02ed00b3e423f6710d2ee7e0d5ebb06f3ecf368a8", 
    "0x0512feac6339ff7889822cb5aa2a86c848e9d392bb0e3e237c008674feed8343", 
  ];

  String? _connectedWalletId; 

  List<String> getInstalledWallets() {
    List<String> installed = [];
    if (window.has('starknet_braavos')) installed.add('braavos');
    if (window.has('starknet_argentX')) installed.add('argentX');
    return installed;
  }

  void disconnect() => _connectedWalletId = null;

  String getExplorerLink(String txHash) => "https://sepolia.voyager.online/tx/$txHash";

  StarknetWallet? _getWallet() {
    if (_connectedWalletId == null) return null;
    final key = 'starknet_$_connectedWalletId';
    if (!window.has(key)) return null;
    return window.getProperty(key.toJS) as StarknetWallet;
  }

  Future<bool> isPreauthorized(String walletId) async {
    if (!window.has('starknet_$walletId')) return false;
    final wallet = window.getProperty('starknet_$walletId'.toJS) as StarknetWallet;
    try {
      final result = await (wallet.callMethod('isPreauthorized'.toJS) as JSPromise).toDart;
      return (result as JSBoolean).toDart;
    } catch (e) { return false; }
  }

  Future<String?> connectTo(String walletId) async {
    if (!window.has('starknet_$walletId')) throw Exception("$walletId not installed");
    _connectedWalletId = walletId;
    final wallet = _getWallet()!;
    try {
      await wallet.enable().toDart;
      final rawAddr = wallet.selectedAddress;
      if (rawAddr.isA<JSArray>()) return ((rawAddr as JSArray).toDart[0] as JSString).toDart;
      if (rawAddr.isA<JSString>()) return (rawAddr as JSString).toDart;
      return null;
    } catch (e) { return null; }
  }

  Future<int> getCounter() async {
    return _readContract(contractAddress, selectorGetCounter, []);
  }

  Future<double> getTokenBalance(String tokenAddress, String userAddress) async {
    try {
      final rawVal = await _readContract(tokenAddress, selectorBalanceOf, [userAddress]);
      
      final cleanAddr = tokenAddress.toLowerCase().replaceFirst("0x", "");
      final isUsdc = knownUsdcAddresses.any((k) => k.toLowerCase().contains(cleanAddr));

      if (isUsdc) return rawVal / 1e6; 
      else return rawVal / 1e18; 
    } catch (e) {
      return 0.0;
    }
  }

  Future<String> updateCountBy(int amount, bool isIncrease) async {
    final wallet = _getWallet();
    if (wallet == null) throw Exception("Wallet disconnected");
    
    await wallet.enable().toDart; 

    final account = wallet.account; 
    if (account == null) throw Exception("Account not accessible");
    
    final tx = JSObject();
    tx.setProperty('contractAddress'.toJS, contractAddress.toJS);
    tx.setProperty('entrypoint'.toJS, (isIncrease ? 'increase_count_by' : 'decrease_count_by').toJS);
    tx.setProperty('calldata'.toJS, <JSString>[amount.toString().toJS].toJS);

    try {
      final promise = account.callMethod('execute'.toJS, <JSObject>[tx].toJS);
      
      // 5 Minute Timeout for Signing
      final response = await (promise as JSPromise).toDart.timeout(
        const Duration(seconds: 300), 
        onTimeout: () => throw Exception("Signing timed out.")
      );
      
      return (response as JSObject).getProperty('transaction_hash'.toJS).toString();
    } catch (e) {
      rethrow; 
    }
  }

  Future<int> _readContract(String contract, String selector, List<String> calldata) async {

    final requestBody = {
      "jsonrpc": "2.0", "method": "starknet_call",
      "params": [
        { "contract_address": contract, "entry_point_selector": selector, "calldata": calldata },
        "latest"
      ], "id": 1
    };

    try {
      final options = JSObject();
      options.setProperty('method'.toJS, 'POST'.toJS);
      options.setProperty('headers'.toJS, JSObject()..setProperty('Content-Type'.toJS, 'application/json'.toJS));
      options.setProperty('body'.toJS, jsonEncode(requestBody).toJS);

      final response = await (window.callMethod('fetch'.toJS, publicRpcUrl.toJS, options) as JSPromise).toDart;
      final text = await ((response as JSObject).callMethod('text'.toJS) as JSPromise).toDart;
      
      // Explicitly type the decoded JSON map
      final Map<String, dynamic> data = jsonDecode(text as String);
      
      if (data.containsKey('error')) return 0;

      final result = data['result']; 
      
      // ✅ FIX: Explicitly cast 'result' to List, and the item to String
      if (result is List && result.isNotEmpty) {
        final hexString = result[0] as String; // This prevents the 'minified' crash
        return int.parse(hexString.replaceFirst('0x', ''), radix: 16);
      }
      return 0;
    } catch (e) { 
      print("RPC Error: $e");
      return 0; 
    }
  }

  Future<void> waitForTransaction(String txHash) async {
    int attempts = 0;
    while (attempts < 60) {
      attempts++;
      final req = {"jsonrpc": "2.0", "method": "starknet_getTransactionReceipt", "params": [txHash], "id": 1};
      try {
        final options = JSObject();
        options.setProperty('method'.toJS, 'POST'.toJS);
        options.setProperty('headers'.toJS, JSObject()..setProperty('Content-Type'.toJS, 'application/json'.toJS));
        options.setProperty('body'.toJS, jsonEncode(req).toJS);
        
        final res = await (window.callMethod('fetch'.toJS, publicRpcUrl.toJS, options) as JSPromise).toDart;
        final text = await ((res as JSObject).callMethod('text'.toJS) as JSPromise).toDart;
        final data = jsonDecode(text as String);
        
        if (!data.containsKey('error')) {
          final status = data['result']['finality_status'] ?? data['result']['execution_status'];
          if (status == 'SUCCEEDED' || status == 'ACCEPTED_ON_L2') return;
          if (status == 'REVERTED' || status == 'REJECTED') throw Exception("Tx Failed");
        }
      } catch (e) { /* ignore */ }
      await Future.delayed(const Duration(seconds: 2));
    }
    throw Exception("Transaction Verification Timeout");
  }
}