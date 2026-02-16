import 'dart:io';
import 'package:flutter/material.dart';
import '../services/file_transfer_service.dart';

class ReceiveScreen extends StatefulWidget {
  const ReceiveScreen({Key? key}) : super(key: key);

  @override
  State<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends State<ReceiveScreen> {
  final FileTransferService _transferService = FileTransferService();
  bool _isListening = false;
  String _statusMessage = 'Tap "Start Listening" to receive files';
  String _localIp = '';
  List<String> _receivedFiles = [];
  double _progress = 0.0;

  @override
  void initState() {
    super.initState();
    _initializeService();
  }

  Future<void> _initializeService() async {
    try {
      await _transferService.initialize();
      final ip = await _transferService.getLocalIpAddress();
      setState(() {
        _localIp = ip;
        _statusMessage = 'Ready to receive. Your IP: $ip';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: ${e.toString()}';
      });
    }
  }

  Future<void> _startListening() async {
    setState(() {
      _isListening = true;
      _statusMessage = 'Listening for incoming files...';
    });

    try {
      await _transferService.startReceiving(
        onFileReceived: (filePath) {
          setState(() {
            _receivedFiles.add(filePath);
            _statusMessage = 'File received: ${filePath.split('/').last}';
          });
          _showSnackBar('File received successfully!');
        },
        onProgress: (progress) {
          setState(() {
            _progress = progress;
          });
        },
        onError: (error) {
          setState(() {
            _statusMessage = 'Error: $error';
          });
          _showSnackBar('Error: $error');
        },
      );
    } catch (e) {
      setState(() {
        _isListening = false;
        _statusMessage = 'Error: ${e.toString()}';
      });
      _showSnackBar('Failed to start listening: ${e.toString()}');
    }
  }

  void _stopListening() {
    _transferService.stopReceiving();
    setState(() {
      _isListening = false;
      _statusMessage = 'Stopped listening. Your IP: $_localIp';
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _transferService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Receive Files')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                color: _isListening
                    ? Colors.green.shade50
                    : Colors.grey.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Icon(
                        _isListening ? Icons.wifi : Icons.wifi_off,
                        size: 60,
                        color: _isListening ? Colors.green : Colors.grey,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _statusMessage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16),
                      ),
                      if (_localIp.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Share this IP: $_localIp',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _isListening ? _stopListening : _startListening,
                icon: Icon(_isListening ? Icons.stop : Icons.play_arrow),
                label: Text(
                  _isListening ? 'Stop Listening' : 'Start Listening',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                  backgroundColor: _isListening ? Colors.red : Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
              if (_isListening && _progress > 0) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 8),
                Text(
                  'Receiving: ${(_progress * 100).toStringAsFixed(0)}%',
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 24),
              if (_receivedFiles.isNotEmpty) ...[
                const Text(
                  'Received Files:',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: _receivedFiles.length,
                    itemBuilder: (context, index) {
                      final filePath = _receivedFiles[index];
                      final fileName = filePath.split('/').last;
                      return Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.check_circle,
                            color: Colors.green,
                          ),
                          title: Text(fileName),
                          subtitle: Text(filePath),
                          trailing: IconButton(
                            icon: const Icon(Icons.folder_open),
                            onPressed: () {
                              _showSnackBar('File saved to: $filePath');
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Instructions:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text('1. Tap "Start Listening"'),
                    Text('2. Share your IP address with the sender'),
                    Text('3. Wait for the sender to connect'),
                    Text('4. Files will be saved to Downloads folder'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
