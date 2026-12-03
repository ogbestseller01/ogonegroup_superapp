// lib/screens/auth/register_flow/register_location_screen.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_routes.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/fcm_service.dart';
import '../../../services/storage_service.dart';
import '../../../widgets/location_picker_field.dart';
import '../../../widgets/register_shell.dart';

class RegisterLocationScreen extends StatefulWidget {
  /// Account + service data forwarded from the Services screen.
  final Map<String, dynamic> args;

  const RegisterLocationScreen({super.key, required this.args});

  @override
  State<RegisterLocationScreen> createState() =>
      _RegisterLocationScreenState();
}

class _RegisterLocationScreenState extends State<RegisterLocationScreen> {
  String? _areaName;
  double? _latitude;
  double? _longitude;
  String? _error;

  @override
  void initState() {
    super.initState();
    _areaName = widget.args['area']?.toString();
    final lat = widget.args['latitude'];
    final lng = widget.args['longitude'];
    if (lat is num) _latitude = lat.toDouble();
    if (lng is num) _longitude = lng.toDouble();
  }

  bool get _isValid =>
      _areaName != null &&
          _areaName!.trim().isNotEmpty &&
          _latitude != null &&
          _longitude != null;

  Future<void> _next() async {
    final l10n = AppLocalizations.of(context)!;

    if (!_isValid) {
      setState(() => _error = l10n.locRequired);
      return;
    }

    final args = widget.args;
    final email = args['email']?.toString() ?? '';
    final fullPhone =
        (args['phone_full'] ?? args['phone'])?.toString() ?? '';

    if (fullPhone.isEmpty) {
      setState(() => _error = l10n.locPhoneMissing);
      return;
    }

    final serviceIds =
        (args['service_ids'] as List?)?.whereType<int>().toList() ?? <int>[];

    if (serviceIds.isEmpty) {
      setState(() => _error = l10n.locSelectService);
      return;
    }

    await StorageService.clearTechnicianData();
    if (!mounted) return;

    final auth = context.read<AuthProvider>();
    auth.clearError();
    setState(() => _error = null);

    String? fcmToken;
    try {
      fcmToken = await FcmService.getToken();
    } catch (e) {
      debugPrint('FCM unavailable: $e');
    }
    if (!mounted) return;

    final id = await auth.registerTechnicianStep1({
      'name': args['name']?.toString() ?? '',
      if (email.isNotEmpty) 'email': email,
      'password': args['password']?.toString() ?? '',
      'password_confirmation':
      args['password_confirmation']?.toString() ?? '',
      'phone': fullPhone,
      'area': _areaName!.trim(),
      'latitude': _latitude,
      'longitude': _longitude,
      'service_ids': serviceIds,
      if (args['profile_photo'] != null &&
          args['profile_photo'].toString().isNotEmpty)
        'profile_photo': args['profile_photo'].toString(),
      if (fcmToken != null && fcmToken.isNotEmpty)
        'fcm_device_token': fcmToken,
    });

    if (!mounted) return;

    if (id == null) {
      setState(() => _error = auth.errorMessage ?? l10n.regSubmitFailed);
      return;
    }

    Navigator.pushReplacementNamed(
      context,
      AppRoutes.otp,
      arguments: {
        'identifier': fullPhone,
        'email': email,
        'phone': fullPhone,
        'technicianId': id,
        'redirectToStep2': true,
      },
    );
  }

  void _back() {
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.registerServices,
      arguments: {
        ...widget.args,
        if (_areaName != null) 'area': _areaName,
        if (_latitude != null) 'latitude': _latitude,
        if (_longitude != null) 'longitude': _longitude,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final p = RegPalette.of(context);
    final busy = auth.isLoading;
    final serviceCount = (widget.args['service_ids'] as List?)?.length ?? 0;

    Widget summaryRow(IconData icon, String text, {bool bold = false}) => Row(
      children: [
        Icon(icon, size: 18, color: p.link),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              fontSize: bold ? 14 : 13,
              color: p.text,
            ),
          ),
        ),
        const Icon(Icons.check_circle_rounded,
            size: 18, color: kRegGreen),
      ],
    );

    return RegisterShell(
      step: 1,
      total: 7,
      badge: '3/3',
      title: l10n.locTitle,
      subtitle: l10n.locSubtitle,
      isLoading: busy,
      onNext: (_isValid && !busy) ? _next : null,
      nextLabel: l10n.regContinue,
      onBack: busy ? null : _back,
      backEnabled: !busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: Theme.of(context).dividerColor.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                summaryRow(
                  Icons.person_outline_rounded,
                  widget.args['name']?.toString() ?? l10n.svcYourAccount,
                  bold: true,
                ),
                const SizedBox(height: 6),
                summaryRow(
                  Icons.work_outline_rounded,
                  l10n.locServicesSelected(serviceCount),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          LocationPickerField(
            areaName: _areaName,
            latitude: _latitude,
            longitude: _longitude,
            enabled: !busy,
            autoDetectOnMount: _areaName == null,
            onChanged: (area, lat, lng) {
              setState(() {
                _areaName = area;
                _latitude = lat;
                _longitude = lng;
                _error = null;
              });
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.error, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}