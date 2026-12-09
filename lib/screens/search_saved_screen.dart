import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../routing/places_catalog.dart';
import '../routing/route_service.dart';
import '../state/app_controller.dart';
import '../theme/tokens.dart';

class SearchSavedScreen extends StatefulWidget {
  final AppController ctrl;

  const SearchSavedScreen({super.key, required this.ctrl});

  @override
  State<SearchSavedScreen> createState() => _SearchSavedScreenState();
}

class _SearchSavedScreenState extends State<SearchSavedScreen> {
  final _queryCtrl = TextEditingController();
  List<Place> _results = offlinePlaces;
  bool _loading = false;
  Timer? _debounce;
  int _searchGeneration = 0;
  bool _offlineSearch = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _queryCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    final generation = ++_searchGeneration;
    final trimmed = q.trim();
    if (trimmed.length < 2) {
      setState(() {
        _results = filterOfflinePlaces(q);
        _loading = false;
        _offlineSearch = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _offlineSearch = false;
    });
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      try {
        final res = await searchPlaces(q);
        if (mounted && generation == _searchGeneration) {
          setState(() {
            _results = res.places;
            _loading = false;
            _offlineSearch = !res.onlineUsed;
          });
        }
      } catch (_) {
        if (mounted && generation == _searchGeneration) {
          setState(() {
            _loading = false;
            _offlineSearch = true;
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final s = c.s;
    final isAr = c.isRTL;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.savedTitle,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Text(
                s.assignTo,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              _TargetChip(
                label: s.setStart,
                active: c.searchTarget == 'from',
                onTap: () => c.setSearchTarget('from'),
              ),
              const SizedBox(width: 8),
              _TargetChip(
                label: s.setDest,
                active: c.searchTarget == 'to',
                onTap: () => c.setSearchTarget('to'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Search Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _queryCtrl,
                    onChanged: _onQueryChanged,
                    style: const TextStyle(
                        color: AppColors.textOnWhite, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: s.searchPlaceholder,
                      hintStyle:
                          const TextStyle(color: AppColors.textMutedOnWhite),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppColors.sunDirect,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: _loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.search, size: 18, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_offlineSearch && _queryCtrl.text.trim().length >= 2)
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                    isAr
                        ? 'البحث عبر الإنترنت غير متاح؛ تعرض النتائج المحلية.'
                        : 'Online search is unavailable; showing local results.',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary))),

          Text(
            s.searchResults,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),

          if (_results.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                children: [
                  const Icon(Icons.search_off,
                      size: 24, color: AppColors.textSecondary),
                  const SizedBox(height: 6),
                  Text(
                    s.noResults,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    s.noResultsHint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            )
          else
            ..._results.take(8).map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    onTap: () => c.selectPlaceFromSearch(p),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgSurface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on_outlined,
                              size: 18, color: AppColors.accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.label(isAr),
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${p.region != null ? "${p.region} · " : ""}${p.lat.toStringAsFixed(2)}, ${p.lng.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right,
                              size: 18, color: AppColors.textSecondary),
                        ],
                      ),
                    ),
                  ),
                )),

          const SizedBox(height: 12),
          Text(
            s.savedTrips,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),

          if (c.savedTrips.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Text(
                s.noSavedTrips,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 13),
              ),
            )
          else
            ...c.savedTrips.map((trip) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.bgSurface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => c.loadSavedTrip(trip),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr
                                      ? '${trip.from.nameAr} ← ${trip.to.nameAr}'
                                      : '${trip.from.nameEn} → ${trip.to.nameEn}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${formatTimeDisplay(DateTime.parse(trip.departureIso), c.prefs.timeFormat, isAr)} · ${s.vehicleLabel(trip.vehicle)} · ${trip.syncedToCloud ? s.cloudSynced : s.localOnly}',
                                  style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11.5),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  trip.sunlightSummary == null
                                      ? s.tripAnalysisPending
                                      : s.tripSunlightSummary(
                                          trip.sunlightSummary!),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: () async {
                            try {
                              await c.deleteTrip(trip.id);
                            } catch (_) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(
                                content: Text(isAr
                                    ? 'حُذفت الرحلة من الجهاز لكن تعذرت مزامنة الحذف.'
                                    : 'Trip removed from this device, but the cloud deletion failed.'),
                              ));
                            }
                          },
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: AppColors.errorBg,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.delete_outline,
                                size: 16, color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}

class _TargetChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TargetChip(
      {required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.accentSoft : AppColors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
              color: active ? AppColors.accent : AppColors.borderSubtle),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? AppColors.accent : AppColors.textSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
