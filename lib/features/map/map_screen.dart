import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/async_view.dart';
import '../../data/repository.dart';
import '../../models/business.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Business>>(
      load: Repository.businesses,
      builder: (context, businesses) => _BusinessMap(businesses: businesses),
    );
  }
}

class _BusinessMap extends StatelessWidget {
  const _BusinessMap({required this.businesses});

  final List<Business> businesses;

  void _showCard(BuildContext context, Business b) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            if (b.category.isNotEmpty) Text(b.category),
            const SizedBox(height: 12),
            if (b.address.isNotEmpty)
              Row(children: [
                const Icon(Icons.place_outlined, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(b.address)),
              ]),
            const SizedBox(height: 8),
            if (b.commissionLabel.isNotEmpty)
              Row(children: [
                const Icon(Icons.percent, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text('Komissiya: ${b.commissionLabel}')),
              ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return FlutterMap(
      options: MapOptions(
        initialCenter: LatLng(40.4093, 49.8671), // Bakı
        initialZoom: 12,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'az.macavela.macavela',
        ),
        MarkerLayer(
          markers: [
            for (final b in businesses)
              Marker(
                point: LatLng(b.latitude, b.longitude),
                width: 44,
                height: 44,
                child: GestureDetector(
                  onTap: () => _showCard(context, b),
                  child: Icon(Icons.location_on, color: color, size: 40),
                ),
              ),
          ],
        ),
        const RichAttributionWidget(
          attributions: [
            TextSourceAttribution('© OpenStreetMap contributors'),
          ],
        ),
      ],
    );
  }
}
