import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:network_info_plus/network_info_plus.dart';

class FileTransferService {
  static const int PORT = 8888;
  static const int BUFFER_SIZE = 64 * 1024; // 64KB chunks
  
  ServerSocket? _serverSocket;
  Socket? _clientSocket;
  bool _isInitialized = false;

  Future<void> initialize() async {
    _isInitialized = true;
  }

  Future<String> getLocalIpAddress() async {
    try {
      final info = NetworkInfo();
      final wifiIP = await info.getWifiIP();
      
      if (wifiIP != null && wifiIP.isNotEmpty) {
        return wifiIP;
      }

      // Fallback method
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );

      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (!addr.isLoopback && addr.type == InternetAddressType.IPv4) {
            return addr.address;
          }
        }
      }

      return 'Unable to get IP';
    } catch (e) {
      return 'Error: ${e.toString()}';
    }
  }

  Future<void> sendFiles({
    required List<PlatformFile> files,
    required String receiverIp,
    required Function(double) onProgress,
  }) async {
    Socket? socket;
    
    try {
      // Connect to receiver
      socket = await Socket.connect(receiverIp, PORT, timeout: const Duration(seconds: 10));
      
      int totalBytes = 0;
      int sentBytes = 0;

      // Calculate total size
      for (final file in files) {
        totalBytes += file.size;
      }

      // Send number of files
      final header = '${files.length}\n';
      socket.add(utf8.encode(header));
      await socket.flush();
      
      // Small delay to ensure header is received
      await Future.delayed(const Duration(milliseconds: 100));

      // Send each file
      for (final platformFile in files) {
        final file = File(platformFile.path!);
        
        // Send file metadata as JSON
        final metadata = {
          'name': platformFile.name,
          'size': platformFile.size,
        };
        
        final metadataJson = jsonEncode(metadata);
        socket.add(utf8.encode('$metadataJson\n'));
        await socket.flush();
        
        // Wait a bit for acknowledgment
        await Future.delayed(const Duration(milliseconds: 200));

        // Send file data
        final bytes = await file.readAsBytes();
        
        // Send in chunks for progress updates
        int offset = 0;
        while (offset < bytes.length) {
          final end = (offset + BUFFER_SIZE < bytes.length) 
              ? offset + BUFFER_SIZE 
              : bytes.length;
          
          final chunk = bytes.sublist(offset, end);
          socket.add(chunk);
          
          offset = end;
          sentBytes += chunk.length;
          onProgress(sentBytes / totalBytes);
          
          // Small delay between chunks
          if (offset < bytes.length) {
            await Future.delayed(const Duration(milliseconds: 10));
          }
        }
        
        await socket.flush();
        
        // Wait for confirmation
        await Future.delayed(const Duration(milliseconds: 300));
      }

      onProgress(1.0);
    } catch (e) {
      throw Exception('Failed to send files: ${e.toString()}');
    } finally {
      await socket?.close();
    }
  }

  Future<void> startReceiving({
    required Function(String) onFileReceived,
    required Function(double) onProgress,
    required Function(String) onError,
  }) async {
    try {
      // Start server
      _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, PORT);
      
      await for (final Socket client in _serverSocket!) {
        _handleClient(
          client,
          onFileReceived: onFileReceived,
          onProgress: onProgress,
          onError: onError,
        );
      }
    } catch (e) {
      onError('Failed to start server: ${e.toString()}');
    }
  }

  Future<void> _handleClient(
    Socket client, {
    required Function(String) onFileReceived,
    required Function(double) onProgress,
    required Function(String) onError,
  }) async {
    try {
      final downloadDir = await _getDownloadDirectory();
      
      // Collect all data from socket
      final List<int> buffer = [];
      
      await for (var data in client) {
        buffer.addAll(data);
      }
      
      // Parse the received data
      int offset = 0;
      
      // Read number of files (first line)
      final firstLineEnd = buffer.indexOf(10, offset); // Look for newline
      if (firstLineEnd == -1) {
        onError('Invalid protocol: missing file count');
        return;
      }
      
      final numberOfFilesStr = utf8.decode(buffer.sublist(offset, firstLineEnd));
      final numberOfFiles = int.parse(numberOfFilesStr.trim());
      offset = firstLineEnd + 1;

      // Process each file
      for (int i = 0; i < numberOfFiles; i++) {
        // Read metadata (next line)
        final metadataEnd = buffer.indexOf(10, offset);
        if (metadataEnd == -1) {
          onError('Invalid protocol: missing metadata for file $i');
          return;
        }
        
        final metadataStr = utf8.decode(buffer.sublist(offset, metadataEnd));
        final metadata = jsonDecode(metadataStr);
        final fileName = metadata['name'];
        final fileSize = metadata['size'] as int;
        offset = metadataEnd + 1;

        // Read file data
        if (offset + fileSize > buffer.length) {
          onError('Invalid protocol: not enough data for file $fileName');
          return;
        }
        
        final fileData = buffer.sublist(offset, offset + fileSize);
        offset += fileSize;

        // Save file
        final filePath = '${downloadDir.path}/$fileName';
        final file = File(filePath);
        await file.writeAsBytes(fileData);

        onFileReceived(filePath);
        onProgress((i + 1) / numberOfFiles);
      }
      
    } catch (e) {
      onError('Error receiving file: ${e.toString()}');
    } finally {
      await client.close();
    }
  }

  Future<Directory> _getDownloadDirectory() async {
    if (Platform.isAndroid) {
      // Try to get the Downloads directory
      Directory? directory = Directory('/storage/emulated/0/Download');
      
      if (!await directory.exists()) {
        directory = await getExternalStorageDirectory();
      }
      
      return directory!;
    } else {
      return await getApplicationDocumentsDirectory();
    }
  }

  void stopReceiving() {
    _serverSocket?.close();
    _serverSocket = null;
  }

  void dispose() {
    _serverSocket?.close();
    _clientSocket?.destroy();
  }
}