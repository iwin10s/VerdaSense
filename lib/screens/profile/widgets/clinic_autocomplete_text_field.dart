import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class ClinicAutocompleteTextField extends StatefulWidget {
  final TextEditingController controller;
  final Function(String name, String address, String phone) onClinicSelected;

  const ClinicAutocompleteTextField({
    super.key,
    required this.controller,
    required this.onClinicSelected,
  });

  @override
  State<ClinicAutocompleteTextField> createState() => _ClinicAutocompleteTextFieldState();
}

class _ClinicAutocompleteTextFieldState extends State<ClinicAutocompleteTextField> {
  List<dynamic> _suggestions = [];
  Timer? _debounce;
  bool _isLoading = false;
  String? _errorMessage;

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (query.isNotEmpty) {
        _fetchSuggestions(query);
      } else {
        setState(() {
          _suggestions = [];
          _errorMessage = null;
        });
      }
    });
  }

  Future<void> _fetchSuggestions(String input) async {
    final apiKey = dotenv.env['GOOGLE_PLACES_API_KEY'];
    if (apiKey == null || apiKey.isEmpty) {
      if (mounted) {
        setState(() {
          _errorMessage = 'API Key missing. Please restart the app to load the new .env file.';
          _suggestions = [];
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final url = Uri.parse('https://places.googleapis.com/v1/places:autocomplete');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': apiKey,
        },
        body: json.encode({'input': input}),
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            if (data.containsKey('suggestions')) {
              _suggestions = data['suggestions'];
              _errorMessage = _suggestions.isEmpty ? 'No clinics found.' : null;
            } else {
              _suggestions = [];
              _errorMessage = 'No clinics found.';
            }
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _errorMessage = 'Error fetching clinics (${response.statusCode})';
            _suggestions = [];
          });
        }
        debugPrint('Autocomplete Error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Network error occurred.';
          _suggestions = [];
        });
      }
      debugPrint('Error fetching suggestions: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchPlaceDetails(String placeId) async {
    final apiKey = dotenv.env['GOOGLE_PLACES_API_KEY'];
    if (apiKey == null || apiKey.isEmpty) return;

    final url = Uri.parse('https://places.googleapis.com/v1/places/$placeId');

    try {
      final response = await http.get(
        url,
        headers: {
          'X-Goog-Api-Key': apiKey,
          'X-Goog-FieldMask': 'id,displayName,formattedAddress,nationalPhoneNumber',
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        final name = data['displayName']?['text'] ?? '';
        final address = data['formattedAddress'] ?? '';
        final phone = data['nationalPhoneNumber'] ?? '';

        widget.controller.text = address;
        widget.onClinicSelected(name, address, phone);
        
        
        if (mounted) {
          setState(() {
            _suggestions = [];
            _errorMessage = null;
          });
        }
      } else {
        debugPrint('Place Details Error: ${response.statusCode} - ${response.body}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load clinic details. Error ${response.statusCode}')),
          );
        }
      }
    } catch (e) {
      debugPrint('Error fetching place details: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Network error. Please try again.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: widget.controller,
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            labelText: 'Search Clinic Location',
            prefixIcon: const Icon(Icons.local_hospital_outlined, color: Colors.blueGrey, size: 20),
            suffixIcon: _isLoading 
                ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                : null,
            labelStyle: const TextStyle(color: Colors.blueGrey, fontSize: 14),
            contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            filled: true,
            fillColor: Colors.grey.shade50,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
            ),
          ),
        ),
        if (_errorMessage != null && widget.controller.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(
              _errorMessage!,
              style: TextStyle(color: Colors.red.shade600, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        if (_suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _suggestions.map((item) {
                  final suggestion = item['placePrediction'];
                  if (suggestion == null) return const SizedBox.shrink();

                  final mainText = suggestion['structuredFormat']?['mainText']?['text']
                      ?? suggestion['text']?['text']
                      ?? 'Unknown Location';
                  final secondaryText = suggestion['structuredFormat']?['secondaryText']?['text'] as String?;

                  return InkWell(
                    onTap: () => _fetchPlaceDetails(suggestion['placeId'] as String),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.blueGrey, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  mainText,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (secondaryText != null)
                                  Text(
                                    secondaryText,
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }
}
