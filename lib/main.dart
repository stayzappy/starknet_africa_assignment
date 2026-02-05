import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; 
import 'package:web/web.dart' as web;
import 'starknet_service.dart';
import 'dart:js_interop'; // For window.open

void main() {
  final loader = web.document.querySelector('#loading-indicator');
  if (loader != null) loader.remove();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Starknet Africa Counter DApp',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6366F1)), 
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF3F4F6),
      ),
      home: const DashboardPage(),
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final StarknetService _starknet = StarknetService();
  final TextEditingController _amountController = TextEditingController(text: "1");
  
  String? _address;
  int _counter = 0;
  double _strkBalance = 0.0;
  double _usdcBalance = 0.0;
  String? _lastTxHash; // To store link
  
  bool _isLoading = false;
  bool _isActionLoading = false;

  @override
  void initState() {
    super.initState();
    _attemptAutoConnect();
    _refreshData();
  }

  Future<void> _attemptAutoConnect() async {
    if (await _starknet.isPreauthorized('braavos')) {
      _connectTo('braavos');
    } else if (await _starknet.isPreauthorized('argentX')) {
      _connectTo('argentX');
    }
  }

  void _handleConnectRequest() {
    final wallets = _starknet.getInstalledWallets();
    if (wallets.isEmpty) {
      _showError("No Wallet Found", "Please install Braavos or Argent X.");
    } else if (wallets.length == 1) {
      _connectTo(wallets.first);
    } else {
      _showWalletSelector();
    }
  }

  void _showWalletSelector() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Select Wallet"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.shield, color: Colors.blue),
              title: const Text("Braavos"),
              onTap: () { Navigator.pop(context); _connectTo('braavos'); },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.rocket_launch, color: Colors.orange),
              title: const Text("Argent X"),
              onTap: () { Navigator.pop(context); _connectTo('argentX'); },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _connectTo(String id) async {
    final addr = await _starknet.connectTo(id);
    if (addr != null) {
      setState(() => _address = addr);
      _refreshData();
    }
  }

  void _handleDisconnect() {
    _starknet.disconnect();
    setState(() {
      _address = null;
      _strkBalance = 0.0;
      _usdcBalance = 0.0;
      _lastTxHash = null;
    });
  }

  Future<void> _refreshData() async {
    // DON'T show full loader if just refreshing background data
    if (_counter == 0) setState(() => _isLoading = true);
    
    final count = await _starknet.getCounter();
    double strk = 0.0;
    double usdc = 0.0;
    
    if (_address != null) {
      strk = await _starknet.getTokenBalance(_starknet.strkAddress, _address!);
      usdc = await _starknet.getTokenBalance(_starknet.usdcAddress, _address!);
    }

    setState(() {
      _counter = count;
      _strkBalance = strk;
      _usdcBalance = usdc;
      _isLoading = false;
    });
  }

  Future<void> _handleTransaction(bool isIncrease) async {
    if (_amountController.text.isEmpty) return;
    int amount = int.tryParse(_amountController.text) ?? 1;

    // Start loading spinner on the button
    setState(() => _isActionLoading = true);
    
    try {
      // 1. Submit Transaction
      final txHash = await _starknet.updateCountBy(amount, isIncrease);
      setState(() => _lastTxHash = txHash);

      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Transaction Sent to Network... Waiting for Confirmation."),
        duration: Duration(seconds: 4), // Keep it visible longer
      ));

      // 2. WAIT here until the blockchain confirms (approx 10-20 seconds)
      await _starknet.waitForTransaction(txHash);

      // 3. NOW update the UI (This feels "Real")
      setState(() {
        if (isIncrease) _counter += amount;
        else _counter = (_counter - amount) < 0 ? 0 : _counter - amount;
        
        _isActionLoading = false; // Stop the spinner only now
      });
      
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Transaction Confirmed on Blockchain!"), 
        backgroundColor: Colors.green, // The Green Bar you wanted
      ));

      // 4. Do a final background refresh to match server state
      await Future.delayed(const Duration(seconds: 1));
      _refreshData();

    } catch (e) {
      // If user cancelled or timeout
      _showError("Transaction Status", e.toString());
      setState(() => _isActionLoading = false);
    }
  }

  // Helper to open link
  void _openExplorer() {
    if (_lastTxHash != null) {
      final url = _starknet.getExplorerLink(_lastTxHash!);
      // Fix: Pass Dart Strings directly. No .toJS needed here.
      web.window.open(url, '_blank');
    }
  }

  void _showError(String title, String msg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(msg),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("OK"))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Starknet Africa Counter DApp", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () => _refreshData(), 
            icon: const Icon(Icons.refresh), 
          ),
          if (_address != null)
            IconButton(
              onPressed: _handleDisconnect,
              icon: const Icon(Icons.logout, color: Colors.redAccent),
            ),
          const SizedBox(width: 10),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                if (_address == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: ElevatedButton.icon(
                      onPressed: _handleConnectRequest,
                      icon: const Icon(Icons.account_balance_wallet, color: Colors.white),
                      label: const Text("Connect Wallet", style: TextStyle(fontSize: 18, color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  )
                else 
                  Card(
                    elevation: 4,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          // Connected Header with extra Disconnect
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.circle, color: Colors.green, size: 12),
                              const SizedBox(width: 8),
                              Text("Connected: ${_address!.substring(0,6)}...${_address!.substring(_address!.length-4)}", 
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(width: 10),
                              InkWell(
                                onTap: _handleDisconnect,
                                child: const Icon(Icons.cancel, size: 18, color: Colors.grey),
                              )
                            ],
                          ),
                          const Divider(height: 30),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildTokenStat("STRK", _strkBalance, Colors.indigo),
                              _buildTokenStat("USDC", _usdcBalance, Colors.green),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 40),

                const Text("CURRENT COUNT", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                const SizedBox(height: 10),
                _isLoading 
                  ? const CircularProgressIndicator()
                  : Text("$_counter", style: const TextStyle(fontSize: 80, fontWeight: FontWeight.w900, height: 1)),

                const SizedBox(height: 40),

                TextField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    labelText: "Step Amount",
                    floatingLabelAlignment: FloatingLabelAlignment.center,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 20),
                
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: (_isActionLoading || _address == null) ? null : () => _handleTransaction(false),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white, 
                          foregroundColor: Colors.redAccent, 
                          side: const BorderSide(color: Colors.redAccent, width: 2),
                          padding: const EdgeInsets.all(20),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
                        ),
                        child: _isActionLoading 
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text("Decrease -", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: (_isActionLoading || _address == null) ? null : () => _handleTransaction(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6366F1), 
                          foregroundColor: Colors.white, 
                          padding: const EdgeInsets.all(20),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
                        ),
                        child: _isActionLoading 
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Text("Increase +", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                
                // Transaction Link
                if (_lastTxHash != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: TextButton.icon(
                      onPressed: _openExplorer,
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text("Verify Transaction on Voyager"),
                    ),
                  )
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTokenStat(String symbol, double value, Color color) {
    return Column(
      children: [
        Text(symbol, style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 14)),
        Text(value.toStringAsFixed(2), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
      ],
    );
  }
}