import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/file_transfer_service.dart';

class SendScreen extends StatefulWidget {
  const SendScreen({Key? key}) : super(key: key);

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  final FileTransferService _transferService = FileTransferService();
  List<PlatformFile> _selectedFiles = [];
  String _receiverIp = '';
  bool _isSending = false;
  double _progress = 0.0;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _initializeService();
  }

  Future<void> _initializeService() async {
    try {
      await _transferService.initialize();
      final localIp = await _transferService.getLocalIpAddress();
      setState(() {
        _statusMessage = 'Your IP: $localIp';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: ${e.toString()}';
      });
    }
  }

  Future<void> _pickFiles() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.any,
      );

      if (result != null) {
        setState(() {
          _selectedFiles = result.files;
        });
      }
    } catch (e) {
      _showSnackBar('Error picking files: ${e.toString()}');
    }
  }

  Future<void> _sendFiles() async {
    if (_selectedFiles.isEmpty) {
      _showSnackBar('Please select files to send');
      return;
    }

    if (_receiverIp.isEmpty) {
      _showSnackBar('Please enter receiver IP address');
      return;
    }

    setState(() {
      _isSending = true;
      _progress = 0.0;
      _statusMessage = 'Sending files...';
    });

    try {
      await _transferService.sendFiles(
        files: _selectedFiles,
        receiverIp: _receiverIp,
        onProgress: (progress) {
          setState(() {
            _progress = progress;
          });
        },
      );

      setState(() {
        _statusMessage = 'Files sent successfully!';
        _isSending = false;
        _selectedFiles = [];
        _receiverIp = '';
      });

      _showSnackBar('Files sent successfully!');
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: ${e.toString()}';
        _isSending = false;
      });
      _showSnackBar('Failed to send files: ${e.toString()}');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  void dispose() {
    _transferService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Send Files')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Status',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(_statusMessage),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Receiver IP Address',
                  hintText: 'e.g., 192.168.1.100',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone_android),
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  setState(() {
                    _receiverIp = value;
                  });
                },
                enabled: !_isSending,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _isSending ? null : _pickFiles,
                icon: const Icon(Icons.attach_file),
                label: const Text('Select Files'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 16),
              if (_selectedFiles.isNotEmpty) ...[
                const Text(
                  'Selected Files:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: _selectedFiles.length,
                    itemBuilder: (context, index) {
                      final file = _selectedFiles[index];
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.insert_drive_file),
                          title: Text(file.name),
                          subtitle: Text(_formatFileSize(file.size)),
                          trailing: IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: _isSending
                                ? null
                                : () {
                                    setState(() {
                                      _selectedFiles.removeAt(index);
                                    });
                                  },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              if (_isSending) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 8),
                Text(
                  '${(_progress * 100).toStringAsFixed(0)}%',
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _isSending ? null : _sendFiles,
                icon: _isSending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send),
                label: Text(_isSending ? 'Sending...' : 'Send Files'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
