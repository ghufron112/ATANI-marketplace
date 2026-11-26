import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class MapSelection {
  final String address;
  final double latitude;
  final double longitude;

  const MapSelection({
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

class AddressMapPickerPage extends StatefulWidget {
  final String initialAddress;
  final double? initialLatitude;
  final double? initialLongitude;

  const AddressMapPickerPage({
    super.key,
    this.initialAddress = '',
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  State<AddressMapPickerPage> createState() => _AddressMapPickerPageState();
}

class _AddressMapPickerPageState extends State<AddressMapPickerPage> {
  static const _defaultCenter = LatLng(-7.05, 112.75);
  final _search = TextEditingController();
  final _map = MapController();
  LatLng? _pin;
  String _selectedAddress = '';
  List<_PlaceResult> _results = const [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedAddress = widget.initialAddress;
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _pin = LatLng(widget.initialLatitude!, widget.initialLongitude!);
    }
    _search.text = widget.initialAddress;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _findPlaces() async {
    final query = _search.text.trim();
    if (query.length < 3) {
      setState(() => _error = 'Ketik nama jalan, desa, atau kecamatan.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _results = const [];
    });
    try {
      final uri = Uri.https('photon.komoot.io', '/api/', {
        'q': query,
        'limit': '6',
        'lang': 'id',
        'lat': '-7.05',
        'lon': '112.75',
      });
      final response = await http.get(uri, headers: {
        'User-Agent': 'ATANI Agricultural Marketplace/1.0',
      });
      if (response.statusCode != 200) {
        throw StateError('Layanan pencarian alamat sedang tidak tersedia.');
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final features = json['features'] as List<dynamic>? ?? const [];
      final results = features
          .whereType<Map<String, dynamic>>()
          .map(_PlaceResult.fromFeature)
          .where((place) => place.address.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _results = results;
        if (results.isEmpty) {
          _error = 'Alamat tidak ditemukan. Coba kata kunci lain.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Pencarian gagal. Periksa koneksi internet lalu coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectPlace(_PlaceResult place) async {
    final point = LatLng(place.latitude, place.longitude);
    setState(() {
      _pin = point;
      _selectedAddress = place.address;
      _search.text = place.address;
      _results = const [];
      _error = null;
    });
    _map.move(point, 16);
  }

  Future<void> _selectPoint(LatLng point) async {
    setState(() {
      _pin = point;
      _selectedAddress = 'Memuat alamat…';
      _error = null;
      _results = const [];
    });
    try {
      final uri = Uri.https('photon.komoot.io', '/reverse', {
        'lat': point.latitude.toStringAsFixed(6),
        'lon': point.longitude.toStringAsFixed(6),
        'lang': 'id',
      });
      final response = await http.get(uri, headers: {
        'User-Agent': 'ATANI Agricultural Marketplace/1.0',
      });
      if (response.statusCode != 200) {
        throw StateError('Reverse geocoding failed');
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final features = json['features'] as List<dynamic>? ?? const [];
      final result = features.whereType<Map<String, dynamic>>().firstOrNull;
      final place = result == null ? null : _PlaceResult.fromFeature(result);
      if (!mounted) return;
      setState(() => _selectedAddress = place?.address ??
          '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}');
    } catch (_) {
      if (mounted) {
        setState(() => _selectedAddress =
            '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}');
      }
    }
  }

  void _confirm() {
    final point = _pin;
    if (point == null ||
        _selectedAddress.isEmpty ||
        _selectedAddress == 'Memuat alamat…') {
      setState(() => _error =
          'Pilih alamat dari hasil pencarian atau ketuk titik di peta.');
      return;
    }
    Navigator.of(context).pop(MapSelection(
      address: _selectedAddress,
      latitude: point.latitude,
      longitude: point.longitude,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final start = _pin ?? _defaultCenter;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih alamat di peta'),
        actions: [
          TextButton.icon(
            onPressed: _pin == null ? null : _confirm,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Gunakan alamat'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(children: [
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _findPlaces(),
                  decoration: InputDecoration(
                    hintText: 'Cari jalan, desa, atau kecamatan',
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _busy ? null : _findPlaces,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.arrow_forward_rounded),
              ),
            ]),
            if (_error != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 7, left: 4),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12)),
                ),
              ),
            if (_results.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                constraints: const BoxConstraints(maxHeight: 205),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _results.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, index) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.place_outlined),
                    title: Text(_results[index].address,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => _selectPlace(_results[index]),
                  ),
                ),
              ),
          ]),
        ),
        Expanded(
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: start,
              initialZoom: _pin == null ? 12 : 16,
              onTap: (_, point) => _selectPoint(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.atani.marketplace',
                maxZoom: 19,
              ),
              if (_pin != null)
                MarkerLayer(markers: [
                  Marker(
                    point: _pin!,
                    width: 48,
                    height: 56,
                    child: const Icon(Icons.location_pin,
                        color: Color(0xFFDF5D43), size: 48),
                  ),
                ]),
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('© OpenStreetMap contributors')
                ],
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: .07),
                    blurRadius: 18,
                    offset: const Offset(0, -5)),
              ]),
          child: Row(children: [
            const Icon(Icons.location_on_rounded, color: Color(0xFFDF5D43)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _selectedAddress.isEmpty
                    ? 'Cari alamat atau ketuk lokasi pada peta'
                    : _selectedAddress,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.35),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _PlaceResult {
  final String address;
  final double latitude;
  final double longitude;

  const _PlaceResult(this.address, this.latitude, this.longitude);

  factory _PlaceResult.fromFeature(Map<String, dynamic> feature) {
    final coordinates = (feature['geometry']
            as Map<String, dynamic>?)?['coordinates'] as List<dynamic>? ??
        const [];
    final properties =
        feature['properties'] as Map<String, dynamic>? ?? const {};
    final parts = <String>[
      if (properties['name'] != null) properties['name'].toString(),
      if (properties['housenumber'] != null)
        properties['housenumber'].toString(),
      if (properties['street'] != null) properties['street'].toString(),
      if (properties['suburb'] != null) properties['suburb'].toString(),
      if (properties['locality'] != null) properties['locality'].toString(),
      if (properties['district'] != null) properties['district'].toString(),
      if (properties['county'] != null) properties['county'].toString(),
      if (properties['city'] != null) properties['city'].toString(),
      if (properties['state'] != null) properties['state'].toString(),
      if (properties['postcode'] != null) properties['postcode'].toString(),
      if (properties['country'] != null) properties['country'].toString(),
    ].fold<List<String>>([], (all, part) {
      if (all.isEmpty || all.last.toLowerCase() != part.toLowerCase()) {
        all.add(part);
      }
      return all;
    });
    final address = parts.join(', ');
    final longitude =
        coordinates.isNotEmpty ? (coordinates[0] as num).toDouble() : 0.0;
    final latitude =
        coordinates.length > 1 ? (coordinates[1] as num).toDouble() : 0.0;
    return _PlaceResult(address, latitude, longitude);
  }
}
