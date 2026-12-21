import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../data/admin_store_store.dart';
import '../../data/repository.dart';
import '../../data/supabase_api.dart';
import '../../models/business.dart';
import '../receipts/new_receipt_request_screen.dart';
import 'add_store_screen.dart';
import 'app_map.dart';
import 'business_sheet.dart';
import 'map_pin.dart';
import 'place_search.dart';
import 'routing_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _LocationException implements Exception {
  const _LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _MapScreenState extends State<MapScreen> {
  static const LatLng _baku = LatLng(40.4093, 49.8671);

  final AppMapController _map = AppMapController();

  List<Business> _businesses = const <Business>[];
  bool _loading = true;

  LatLng? _me;
  bool _locating = false;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _search = '';

  Timer? _searchDebounce;
  int _searchTicket = 0;
  List<PlaceResult> _places = const <PlaceResult>[];
  bool _placesLoading = false;
  String? _placesError;
  PlaceResult? _selectedPlace;

  LatLng? _destination;
  String? _destinationLabel;
  bool _walking = false;
  bool _routeLoading = false;
  String? _routeError;
  RoutePlan? _route;

  @override
  void initState() {
    super.initState();
    _load();
    _searchFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _requestEntry?.remove();
    _requestEntry = null;
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Ad, kateqoriya və ya ünvana görə xəritədəki məkanlar.
  List<Business> get _searchResults {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return const <Business>[];
    return _businesses
        .where(
          (b) =>
              b.name.toLowerCase().contains(query) ||
              b.category.toLowerCase().contains(query) ||
              b.address.toLowerCase().contains(query),
        )
        .take(6)
        .toList();
  }

  void _selectPlace(Business business) {
    _searchController.text = business.name;
    _searchFocus.unfocus();
    setState(() {
      _search = business.name;
      _selectedPlace = null;
    });
    _map.move(LatLng(business.latitude, business.longitude), 16);
    _openBusiness(business);
  }

  /// Axtarış yazıldıqca həm mağazalar, həm də onlayn məkanlar axtarılır.
  void _onSearchChanged(String value) {
    setState(() => _search = value);
    _searchDebounce?.cancel();
    final query = value.trim();
    final ticket = ++_searchTicket;

    if (query.length < 2) {
      setState(() {
        _places = const <PlaceResult>[];
        _placesLoading = false;
        _placesError = null;
      });
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 600), () {
      _searchPlaces(query, ticket);
    });
  }

  Future<void> _searchPlaces(String query, int ticket) async {
    setState(() {
      _placesLoading = true;
      _placesError = null;
    });
    try {
      final results = await PlaceSearch.suggest(
        query,
        language: context.appLanguage.code.toLowerCase(),
      );
      if (!mounted || ticket != _searchTicket) return;
      setState(() {
        _places = results;
        _placesLoading = false;
      });
    } catch (e) {
      if (!mounted || ticket != _searchTicket) return;
      setState(() {
        _places = const <PlaceResult>[];
        _placesLoading = false;
        _placesError = e.toString();
      });
    }
  }

  /// Seçilmiş məkanı xəritədə göstərir və məlumat kartını açır.
  void _selectPlaceResult(PlaceResult place) {
    _searchController.text = place.name;
    _searchFocus.unfocus();
    setState(() {
      _search = place.name;
      _selectedPlace = place;
    });
    _map.move(LatLng(place.latitude, place.longitude), 16);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await Repository.businesses();
      if (!mounted) return;
      setState(() {
        _businesses = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _businesses = AdminStores.added.value;
        _loading = false;
      });
      _snack(e.toString());
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  /// Cihazın mövcud yerini tapır və xəritəni ora aparır.
  Future<void> _locate({bool centerMap = true}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final serviceOn = await Geolocator.isLocationServiceEnabled();
      if (!serviceOn) {
        throw _LocationException(context.tr('map.locationServiceOff'));
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw _LocationException(context.tr('map.locationBlocked'));
      }
      if (permission == LocationPermission.denied) {
        throw _LocationException(context.tr('map.locationDenied'));
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;

      final here = LatLng(position.latitude, position.longitude);
      setState(() {
        _me = here;
        _locating = false;
      });
      if (centerMap) _map.move(here, 15);

      final destination = _destination;
      if (destination != null) {
        await _buildRoute(destination, _destinationLabel);
      }
    } on _LocationException catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      _snack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _locating = false);
      _snack(context.tr('map.locationFailed'));
    }
  }

  /// Seçilmiş məkan üçün piyada və ya maşın yol xəttini çəkir.
  Future<void> _buildRoute(LatLng to, String? label, {bool? walking}) async {
    final mode = walking ?? _walking;
    setState(() {
      _destination = to;
      _destinationLabel = label;
      _walking = mode;
      _routeError = null;
    });

    if (_me == null) {
      await _locate(centerMap: false);
      if (!mounted) return;
      if (_me == null) {
        setState(() {
          _route = null;
          _routeError = context.tr('map.needLocation');
        });
        return;
      }
    }

    final start = _me!;
    setState(() {
      _routeLoading = true;
      _routeError = null;
    });

    try {
      final plan = await RoutingService.plan(from: start, to: to, walking: mode);
      if (!mounted) return;
      setState(() {
        _route = plan;
        _routeLoading = false;
      });
      await _map.fit(
        <LatLng>[start, to],
        padding: const EdgeInsets.fromLTRB(40, 130, 40, 220),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _route = null;
        _routeLoading = false;
        _routeError = e.toString();
      });
    }
  }

  void _clearRoute() {
    setState(() {
      _destination = null;
      _destinationLabel = null;
      _route = null;
      _routeError = null;
      _routeLoading = false;
    });
  }

  void _onMapLongPress(LatLng point) {
    _buildRoute(point, context.tr('map.selectedPlace'));
  }

  /// Mağaza paneli açılanda panelin kənarında "Tələb et" düyməsi.
  OverlayEntry? _requestEntry;

  void _openBusiness(Business business) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (context, scrollController) => BusinessSheet(
          business: business,
          scrollController: scrollController,
          onRoute: (walking) {
            Navigator.of(sheetContext).pop();
            _buildRoute(
              LatLng(business.latitude, business.longitude),
              business.name,
              walking: walking,
            );
          },
        ),
      ),
    ).whenComplete(() {
      _requestEntry?.remove();
      _requestEntry = null;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final overlay = Overlay.of(context);
      final height = MediaQuery.of(context).size.height;
      final scheme = Theme.of(context).colorScheme;
      final entry = OverlayEntry(
        builder: (overlayContext) => Positioned(
          right: 16,
          bottom: height * 0.78 + 12,
          child: Material(
            elevation: 6,
            color: scheme.primary,
            borderRadius: BorderRadius.circular(28),
            child: InkWell(
              borderRadius: BorderRadius.circular(28),
              onTap: () {
                _requestEntry?.remove();
                _requestEntry = null;
                Navigator.of(context).pop();
                _startReceiptRequest(business);
              },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.receipt_long, color: scheme.onPrimary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      context.tr('map.request'),
                      style: TextStyle(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      _requestEntry?.remove();
      _requestEntry = entry;
      overlay.insert(entry);
    });
  }

  /// Çek sorğusu ekranını açar. Sorğu "Çeklər" bölməsinə düşür.
  Future<void> _startReceiptRequest(Business business) async {
    if (Api.userId == null) {
      _snack(context.tr('map.guideOnly'));
      return;
    }
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => NewReceiptRequestScreen(
          businessId: business.id,
          businessName: business.name,
        ),
      ),
    );
    if (sent != true || !mounted) return;
    _snack(context.tr('map.requestSent'));
  }

  Future<void> _addStore() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AddStoreScreen(initialCenter: _map.center ?? _baku),
      ),
    );
    if (added == true) {
      await _load();
      _snack(context.tr('map.storeAdded'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFE8EDF2),
      // Klaviatura açılanda xəritə kiçilmir və altında boş ekran yaranmır.
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          AppMap(
            controller: _map,
            center: _baku,
            zoom: 12,
            minZoom: 3,
            maxZoom: 19,
            onLongPress: _onMapLongPress,
            onMarkerTap: (tag) {
              if (tag is Business) _openBusiness(tag);
            },
            route: _route?.points ?? const <LatLng>[],
            routeColor: LuxuryColors.mapAccent,
            markers: <AppMapMarker>[
              for (final business in _businesses)
                AppMapMarker(
                  position: LatLng(business.latitude, business.longitude),
                  label: business.name,
                  color: LuxuryColors.mapAccent,
                  pin: mapPinStyleFor(business.category).key,
                  tag: business,
                ),
              if (_selectedPlace != null)
                AppMapMarker(
                  position: LatLng(
                    _selectedPlace!.latitude,
                    _selectedPlace!.longitude,
                  ),
                  label: _selectedPlace!.name,
                  color: Colors.red,
                  radius: 8,
                ),
              if (_destination != null)
                AppMapMarker(
                  position: _destination!,
                  label: _destinationLabel ?? '',
                  color: scheme.error,
                  radius: 8,
                ),
              if (_me != null)
                AppMapMarker(
                  position: _me!,
                  color: const Color(0xFF1A73E8),
                  radius: 6,
                ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _searchBar(scheme),
                  const Spacer(),
                  Align(alignment: Alignment.centerRight, child: _controls(scheme)),
                  if (_selectedPlace != null) ...[
                    const SizedBox(height: 12),
                    _placeCard(scheme),
                  ],
                  if (_destination != null) ...[
                    const SizedBox(height: 12),
                    _routeCard(scheme),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar(ColorScheme scheme) {
    final results = _searchResults;
    final showSuggestions =
        _searchFocus.hasFocus && _search.trim().isNotEmpty;
    final mq = MediaQuery.of(context);
    // Klaviatura açıq olanda təkliflər klaviaturanın üstündə qalır.
    final availableHeight = (mq.size.height -
            mq.viewInsets.bottom -
            mq.padding.top -
            132)
        .clamp(140.0, 340.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                onChanged: _onSearchChanged,
                onSubmitted: (_) {
                  final matches = _searchResults;
                  if (matches.isNotEmpty) {
                    _selectPlace(matches.first);
                  } else if (_places.isNotEmpty) {
                    _selectPlaceResult(_places.first);
                  }
                },
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: context.tr('map.searchHint'),
                  hintStyle: const TextStyle(
                    color: Color(0xB39DA4BC),
                    fontWeight: FontWeight.w400,
                  ),
                  prefixIcon: const Icon(Icons.search, color: Colors.white),
                  suffixIcon: _search.trim().isEmpty
                      ? null
                      : IconButton(
                          tooltip: context.tr('map.searchClear'),
                          icon: const Icon(Icons.close, color: Colors.white70),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                        ),
                  filled: true,
                  fillColor: const Color(0xF20E1626),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(26),
                    borderSide: const BorderSide(color: Color(0x24FFFFFF)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(26),
                    borderSide: const BorderSide(color: Color(0x24FFFFFF)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(26),
                    borderSide:
                        const BorderSide(color: Color(0xCCE3BD6F), width: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: const Color(0xF20E1626),
              shape: const CircleBorder(
                side: BorderSide(color: Color(0x24FFFFFF)),
              ),
              child: IconButton(
                tooltip: context.tr('map.refresh'),
                constraints:
                    const BoxConstraints.tightFor(width: 50, height: 50),
                onPressed: _loading ? null : _load,
                icon: _loading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, color: Colors.white),
              ),
            ),
          ],
        ),
        if (showSuggestions)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xF7101828),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0x24FFFFFF)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x73000000),
                    blurRadius: 28,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: _suggestions(scheme, results, availableHeight),
            ),
          ),
      ],
    );
  }

  /// Təkliflər: əvvəl tərəfdaş mağazalar, sonra xəritədəki bütün məkanlar.
  Widget _suggestions(
    ColorScheme scheme,
    List<Business> results,
    double maxHeight,
  ) {
    final places = _places;
    if (results.isEmpty &&
        places.isEmpty &&
        !_placesLoading &&
        _placesError == null) {
      return ListTile(
        dense: true,
        leading: const Icon(Icons.search_off),
        title: Text(context.tr('map.searchEmpty')),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: <Widget>[
          if (results.isNotEmpty) ...<Widget>[
            _sectionLabel(context.tr('map.storesSection')),
            for (final business in results)
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.storefront,
                  color: LuxuryColors.gold,
                  size: 20,
                ),
                title: Text(
                  business.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [business.category, business.address]
                      .where((e) => e.isNotEmpty)
                      .join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF9DA4BC)),
                ),
                onTap: () => _selectPlace(business),
              ),
          ],
          if (results.isNotEmpty && (_placesLoading || places.isNotEmpty))
            const Divider(height: 1),
          if (_placesLoading)
            ListTile(
              dense: true,
              leading: const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              title: Text(context.tr('map.placeSearching')),
            )
          else if (places.isNotEmpty) ...<Widget>[
            _sectionLabel(context.tr('map.placesSection')),
            for (final place in places)
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.place_outlined,
                  color: Color(0xFF9DB6F0),
                  size: 20,
                ),
                title: Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  place.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF9DA4BC)),
                ),
                onTap: () => _selectPlaceResult(place),
              ),
          ],
          if (!_placesLoading && _placesError != null)
            ListTile(
              dense: true,
              leading: Icon(Icons.cloud_off, color: scheme.error),
              title: Text(
                context.tr('map.placeSearchFailed'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: LuxuryColors.gold,
            ),
      ),
    );
  }

  Widget _placeCard(ColorScheme scheme) {
    final place = _selectedPlace!;
    return Container(
      decoration: glassDecoration(
        radius: 22,
        fill: LuxuryColors.cardSolid,
        border: const Color(0x24FFFFFF),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        child: Row(
          children: <Widget>[
            const Icon(Icons.place, color: LuxuryColors.gold, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    <String>[
                      if (place.detail.isNotEmpty) place.detail,
                      '${place.latitude.toStringAsFixed(5)}, '
                          '${place.longitude.toStringAsFixed(5)}',
                    ].join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: context.tr('map.placeRoute'),
              onPressed: () => _buildRoute(
                LatLng(place.latitude, place.longitude),
                place.name,
              ),
              icon: const Icon(Icons.directions),
            ),
            IconButton(
              tooltip: context.tr('map.placeClose'),
              onPressed: () => setState(() => _selectedPlace = null),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controls(ColorScheme scheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (ApiClient.instance.isAdmin)
          FloatingActionButton.small(
            heroTag: 'add-store',
            tooltip: context.tr('map.addStore'),
            onPressed: _addStore,
            backgroundColor: const Color(0xF20E1A30),
            foregroundColor: LuxuryColors.goldSoft,
            shape: CircleBorder(
              side: BorderSide(color: LuxuryColors.gold.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.add_business_outlined),
          ),
        const SizedBox(height: 10),
        FloatingActionButton(
          heroTag: 'my-location',
          tooltip: context.tr('map.myLocation'),
          onPressed: _locating ? null : () => _locate(),
          backgroundColor: const Color(0xF20E1A30),
          foregroundColor: LuxuryColors.goldSoft,
          shape: CircleBorder(
            side: BorderSide(color: LuxuryColors.gold.withValues(alpha: 0.35)),
          ),
          child: _locating
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
        ),
      ],
    );
  }

  Widget _routeCard(ColorScheme scheme) {
    final plan = _route;
    final String subtitle;
    if (_routeLoading) {
      subtitle = context.tr('map.routeCalculating');
    } else if (_routeError != null) {
      subtitle = _routeError!;
    } else if (plan != null) {
      subtitle =
          '${context.tr(_walking ? 'map.walking' : 'map.driving')} • '
          '${plan.distanceText} • ${plan.durationText}';
    } else {
      subtitle = context.tr('map.chooseMode');
    }

    return Container(
      decoration: glassDecoration(
        radius: 22,
        fill: LuxuryColors.cardSolid,
        border: const Color(0x24FFFFFF),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.route, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _destinationLabel ?? context.tr('map.selectedPlace'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color:
                                  _routeError != null ? scheme.error : null,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.tr('map.closeRoute'),
                  onPressed: _clearRoute,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment<bool>(
                  value: true,
                  icon: const Icon(Icons.directions_walk),
                  label: Text(context.tr('map.walking')),
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: const Icon(Icons.directions_car),
                  label: Text(context.tr('map.driving')),
                ),
              ],
              selected: <bool>{_walking},
              onSelectionChanged: (selection) {
                final destination = _destination;
                if (destination == null) return;
                _buildRoute(destination, _destinationLabel,
                    walking: selection.first);
              },
            ),
          ],
        ),
      ),
    );
  }

}
