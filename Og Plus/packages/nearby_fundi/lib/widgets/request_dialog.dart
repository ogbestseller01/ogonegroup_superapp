// widgets/request_dialog.dart
//
// Booking dialog.
// - No category fetching / category dropdown (services only).
// - Auto-filled when it opens, so the user only describes the issue:
//     * service: from the search screen (id, then name, then typed text),
//       or the fundi's only service
//     * location: from the search screen, or detected automatically from
//       GPS when none was carried over
// - The carried values are read once, when the dialog opens.
// - Closes with `true` when the request was sent.
// - All user-facing strings come from AppLocalizations (en / sw).
// App-wide move to package:material_ui is tracked separately; the two
// libraries' types cannot be mixed, so it must not be done file by file.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/request_provider.dart';
import '../providers/service_provider.dart';
import '../providers/settings_provider.dart';
import '../models/service.dart';
import '../models/service_matcher.dart';
import '../models/technician.dart';
import '../config/app_theme.dart';
import '../services/location_service.dart';
import '../utils/auth_guard.dart';
import '../utils/booking_prefill.dart';
import '../utils/contact_validator.dart';

class RequestDialog extends StatefulWidget {
  final Technician technician;

  const RequestDialog({super.key, required this.technician});

  @override
  State<RequestDialog> createState() => _RequestDialogState();
}

class _RequestDialogState extends State<RequestDialog> {
  final TextEditingController _descController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Listenable to track contact info errors dynamically
  final ValueNotifier<String?> _contactError = ValueNotifier<String?>(null);

  int? _selectedServiceId;

  /// Service carried into this dialog. Read once, because the profile restores
  /// [BookingPrefill] while the closing dialog can still rebuild.
  late final ServicePrefillSnapshot _prefill;

  /// Once the user picks from the dropdown, auto-fill stops changing it.
  bool _serviceTouched = false;

  bool _isSubmitting = false;
  bool _isSuccess = false;
  String? _errorMessage;

  // Job location (carried from search, or GPS)
  double? _lat;
  double? _lng;

  /// Place name carried from the search screen (a real place name, so it is
  /// shown as is).
  String? _locationLabel;

  /// True when the location came from GPS. The label is localized at build
  /// time instead of being stored as text.
  bool _usingCurrentLocation = false;

  bool _locating = false;

  // ═════════════════════ LOGIC ═════════════════════

  @override
  void initState() {
    super.initState();
    _prefill = BookingPrefill.snapshotService();

    // The service is pre-filled in build(), so it also works when the
    // service list arrives after the dialog has opened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final serviceProvider = context.read<ServiceProvider>();
      if (serviceProvider.services.isEmpty && !serviceProvider.isLoading) {
        // Without the locale the shared service list resets to English.
        serviceProvider.fetchServices(
            locale: context.read<SettingsProvider>().locale);
      }
    });

    // ── Pre-fill location ──
    if (BookingPrefill.hasLocation) {
      _lat = BookingPrefill.lat;
      _lng = BookingPrefill.lng;
      _locationLabel = BookingPrefill.placeName;
    } else {
      // Nothing carried over: detect the current location automatically.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _useMyLocation(silent: true);
      });
    }
  }

  @override
  void dispose() {
    _descController.dispose();
    _contactError.dispose();
    super.dispose();
  }

  static String _norm(String? v) => (v ?? '').trim().toLowerCase();

  /// True when [name] is this service's name in any language.
  bool _isNamed(Service s, String name) => [s.name, s.nameEn, s.nameSw]
      .any((n) => n != null && ServiceMatcher.sameName(n, name));

  /// The fundi's services that can really be booked: each has a real id (found
  /// by name if the API sent names only), appears once, and is shown in the
  /// app language when the service list knows it.
  List<TechnicianService> _bookableServices(List<Service> catalogue) {
    final result = <TechnicianService>[];
    final seen = <int>{};

    for (final own in widget.technician.serviceObjects) {
      Service? match;
      for (final s in catalogue) {
        if (own.id > 0 ? s.id == own.id : _isNamed(s, own.name)) {
          match = s;
          break;
        }
      }
      final id = own.id > 0 ? own.id : (match?.id ?? 0);
      if (id <= 0 || !seen.add(id)) continue;
      result.add(TechnicianService(id: id, name: match?.name ?? own.name));
    }
    return result;
  }

  /// Picks the service to pre-select, in this order:
  /// 1. the service id chosen in the search engine,
  /// 2. the same service matched by name,
  /// 3. the only service matching the text typed in the search engine,
  /// 4. the fundi's only service.
  int? _resolveServiceId(
      List<TechnicianService> options, List<Service> catalogue) {
    if (options.isEmpty) return null;

    final id = _prefill.id;
    if (id != null && options.any((s) => s.id == id)) return id;

    final name = _norm(_prefill.name);
    if (name.isNotEmpty) {
      for (final s in options) {
        // Also compares the catalogue names, so an English name finds the
        // option when it is shown in Swahili.
        if (ServiceMatcher.sameName(s.name, name) ||
            catalogue.any((c) => c.id == s.id && _isNamed(c, name))) {
          return s.id;
        }
      }
    }

    final query = _norm(_prefill.query);
    if (query.length >= 2) {
      final matches = options.where((option) {
        if (_norm(option.name).contains(query) ||
            ServiceMatcher.looselyMatches(query, option.name)) {
          return true;
        }
        return catalogue.any((s) =>
        s.id == option.id && ServiceMatcher.matches(s, query, 'en'));
      }).toList();
      // Two or more matches: let the user choose.
      if (matches.length == 1) return matches.first.id;
    }

    if (options.length == 1) return options.first.id;
    return null;
  }

  /// [silent] = true (automatic on open): no error message is shown if the
  /// location cannot be detected.
  Future<void> _useMyLocation({bool silent = false}) async {
    // Resolve strings BEFORE any await.
    final fallbackError = AppLocalizations.of(context)!.pickerLocationFailed;

    setState(() => _locating = true);
    try {
      final pos = await LocationService.getCurrentLocation();
      if (!mounted) return;
      // Never replace a location that arrived while we were detecting.
      if (silent && _lat != null) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _locationLabel = null;
        _usingCurrentLocation = true;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted || silent) return;
      final message = e.toString().replaceFirst('Exception: ', '').trim();
      setState(() {
        _errorMessage = message.isNotEmpty ? message : fallbackError;
      });
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submitRequest() async {
    final l10n = AppLocalizations.of(context)!;

    if (!AuthGuard.ensure(context, message: l10n.requestSignInMessage)) {
      return;
    }

    // Ensure no contact info bypassed the live check
    final contactCheck = ContactValidator.validate(_descController.text);
    if (contactCheck != null) {
      _contactError.value = contactCheck;
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    if (_selectedServiceId == null) {
      setState(() => _errorMessage = l10n.pleaseSelectService);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    bool success = false;
    String? err;

    try {
      final provider = context.read<RequestProvider>();

      // Services only: no category is sent.
      success = await provider.createRequest(
        technicianId: widget.technician.id,
        serviceId: _selectedServiceId!,
        description: _descController.text.trim(),
        latitude: _lat,
        longitude: _lng,
      );

      if (!success) err = provider.error ?? l10n.failed;
    } catch (e) {
      err = e.toString();
    }

    if (!mounted) return;

    setState(() {
      _isSubmitting = false;
      if (success) {
        _isSuccess = true;
      } else {
        _errorMessage = err ?? l10n.failed;
      }
    });
  }

  void _closeDialog() => Navigator.of(context).pop(_isSuccess);

  // ═════════════════════ UI HELPERS ═════════════════════

  InputDecoration _fieldDecoration(
      ThemeData theme, {
        required String hint,
        required IconData icon,
        String? label,
        bool alignLabelWithHint = false,
        double vertical = 12,
      }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: TextStyle(color: theme.hintColor, fontSize: 14),
      alignLabelWithHint: alignLabelWithHint,
      prefixIcon: Icon(icon,
          color: theme.brightness == Brightness.dark
              ? Colors.white70
              : AppTheme.primary,
          size: 20),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(AppTheme.primary, 2),
      errorBorder: border(AppTheme.error),
      focusedErrorBorder: border(AppTheme.error, 2),
      filled: true,
      fillColor: theme.colorScheme.surfaceContainerHighest,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: vertical),
    );
  }

  Widget _label(ThemeData theme, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }

  /// Tinted box painted on a real Material surface, so ink splashes and
  /// tile/button backgrounds inside it are never hidden by a colored
  /// Container/DecoratedBox.
  Widget _tintedBox({
    required Color color,
    required Widget child,
    double radius = 12,
    double fill = 0.08,
    bool outlined = true,
    EdgeInsetsGeometry padding = const EdgeInsets.all(12),
  }) {
    return Material(
      color: color.withValues(alpha: fill),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: outlined
            ? BorderSide(color: color.withValues(alpha: 0.2))
            : BorderSide.none,
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  ButtonStyle _buttonStyle({double elevation = 0}) {
    return ElevatedButton.styleFrom(
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppTheme.primary.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: elevation,
    );
  }

  Widget _header(ThemeData theme, String title) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.handyman_rounded,
              color: Color(0xFFF2B93B), size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
        ),
        if (!_isSubmitting && !_isSuccess)
          IconButton(
            icon: Icon(Icons.close_rounded, color: theme.hintColor, size: 22),
            onPressed: _closeDialog,
          ),
      ],
    );
  }

  /// Localized text for the job-location box.
  String _locationText(AppLocalizations l10n) {
    if (_lat == null) {
      return _locating ? l10n.pickerGettingAddress : l10n.requestNoJobLocation;
    }
    final place = _usingCurrentLocation
        ? l10n.requestMyCurrentLocation
        : (_locationLabel ?? '');
    return l10n.requestJobLocation(place);
  }

  // ═════════════════════ BUILD ═════════════════════

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final theme = Theme.of(context);
    final catalogue = context.watch<ServiceProvider>().localizedServices;
    final services = _bookableServices(catalogue);
    if (!_serviceTouched) {
      _selectedServiceId = _resolveServiceId(services, catalogue);
    }
    final hasServices = services.isNotEmpty;

    // Responsive sizing
    final size = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final narrow = size.width < 360;
    final maxWidth = size.width >= 600 ? 480.0 : 420.0;
    final maxHeight = (size.height - keyboard - 48).clamp(280.0, 720.0);

    // The Android back button must not interrupt sending, and after success
    // it has to report the result like the Done button does.
    return PopScope<Object?>(
      canPop: !_isSubmitting && !_isSuccess,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSuccess) _closeDialog();
      },
      child: Dialog(
        insetPadding:
        EdgeInsets.symmetric(horizontal: narrow ? 12 : 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: theme.cardColor,
        surfaceTintColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          child: Padding(
            padding: EdgeInsets.all(narrow ? 16 : 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Header (pinned) ──
                _header(theme, l10n.requestThisFundi),
                const SizedBox(height: 16),

                // ── Body (scrolls) ──
                Flexible(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Form ──
                        if (!_isSubmitting && !_isSuccess)
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _label(theme, l10n.selectService),

                                if (!hasServices)
                                  _tintedBox(
                                    color: Colors.orange,
                                    child: Row(
                                      children: [
                                        const Icon(Icons.warning_amber_rounded,
                                            color: Colors.orange, size: 18),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            l10n.noServicesSelected,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(fontSize: 13),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  DropdownButtonFormField<int?>(
                                    key: ValueKey(_selectedServiceId),
                                    initialValue: _selectedServiceId,
                                    isExpanded: true,
                                    decoration: _fieldDecoration(
                                      theme,
                                      hint: l10n.selectService,
                                      icon: Icons.construction_rounded,
                                    ),
                                    items: [
                                      DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text(l10n.selectService),
                                      ),
                                      ...services.map(
                                            (service) => DropdownMenuItem<int?>(
                                          value: service.id,
                                          child: Text(service.name,
                                              overflow: TextOverflow.ellipsis),
                                        ),
                                      ),
                                    ],
                                    onChanged: (value) {
                                      setState(() {
                                        _serviceTouched = true;
                                        _selectedServiceId = value;
                                        _errorMessage = null;
                                      });
                                    },
                                    validator: (value) => value == null
                                        ? l10n.pleaseSelectService
                                        : null,
                                  ),
                                const SizedBox(height: 16),

                                // ── Description (the only thing left to fill) ──
                                TextFormField(
                                  controller: _descController,
                                  maxLines: 4,
                                  maxLength: 1000,
                                  onChanged: (value) {
                                    // Check contact info dynamically as they type
                                    _contactError.value =
                                        ContactValidator.validate(value);
                                  },
                                  decoration: _fieldDecoration(
                                    theme,
                                    label: l10n.describeIssue,
                                    hint: l10n.describeHint,
                                    icon: Icons.description_outlined,
                                    alignLabelWithHint: true,
                                    vertical: 14,
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().length < 5) {
                                      return l10n.describeIssue;
                                    }
                                    // Final form validation check
                                    return ContactValidator.validate(v);
                                  },
                                ),

                                // Dynamic contact warning
                                ValueListenableBuilder<String?>(
                                  valueListenable: _contactError,
                                  builder: (context, error, child) {
                                    if (error == null) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                          top: 4, bottom: 8),
                                      child: Text(
                                        error,
                                        style: const TextStyle(
                                          color: AppTheme.error,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  },
                                ),

                                const SizedBox(height: 8),

                                // ── Job location (auto-filled) ──
                                _tintedBox(
                                  color: AppTheme.primary,
                                  radius: 14,
                                  fill: 0.06,
                                  outlined: false,
                                  padding:
                                  const EdgeInsets.fromLTRB(12, 4, 4, 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.location_on_rounded,
                                          color: AppTheme.error, size: 20),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _locationText(l10n),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: _locating
                                            ? null
                                            : () => _useMyLocation(),
                                        child: _locating
                                            ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child:
                                          CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                            : Text(l10n.requestUseMine),
                                      ),
                                    ],
                                  ),
                                ),

                                // ── Error ──
                                if (_errorMessage != null) ...[
                                  const SizedBox(height: 14),
                                  _tintedBox(
                                    color: AppTheme.error,
                                    fill: 0.06,
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.error_outline_rounded,
                                            color: AppTheme.error, size: 20),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            _errorMessage!,
                                            style: const TextStyle(
                                                color: AppTheme.error,
                                                fontSize: 14),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 20),

                                // ── Submit ──
                                ValueListenableBuilder<String?>(
                                  valueListenable: _contactError,
                                  builder: (context, error, child) {
                                    return SizedBox(
                                      width: double.infinity,
                                      height: 50,
                                      child: ElevatedButton(
                                        // Disable button if there's a contact error
                                        // Also wait for the first GPS fix, so a
                                        // request is not sent without it.
                                        onPressed: error != null ||
                                            (_locating && _lat == null)
                                            ? null
                                            : _submitRequest,
                                        style: _buttonStyle(),
                                        child: Text(
                                          l10n.submitRequest,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),

                        // ── Loading ──
                        if (_isSubmitting) ...[
                          const SizedBox(height: 24),
                          const Center(child: CircularProgressIndicator()),
                          const SizedBox(height: 12),
                          Center(
                            child: Text(
                              l10n.sendingToTechnician,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(color: theme.hintColor),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // ── Success ──
                        if (_isSuccess) ...[
                          const SizedBox(height: 8),
                          _tintedBox(
                            color: Colors.green,
                            radius: 16,
                            fill: 0.06,
                            padding: const EdgeInsets.all(24),
                            child: SizedBox(
                              width: double.infinity,
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                        Icons.check_circle_rounded,
                                        color: Colors.green,
                                        size: 48),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    l10n.requestSent,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.awaitingResponse,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.hintColor,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    l10n.requestFundiNotified(
                                        widget.technician.name),
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.hintColor,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 46,
                                    child: ElevatedButton(
                                      onPressed: _closeDialog,
                                      style: _buttonStyle(elevation: 0),
                                      child: Text(
                                        l10n.done,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}