import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import 'digipin.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// A clickable, copyable, shareable DIGIPIN pill.
///
/// Works 100% offline using India Post's 10-character grid (`XXX-XXX-XXXX`).
class DigipinChip extends StatelessWidget {
  const DigipinChip({
    super.key,
    required this.code,
    this.label,
    this.onNavigate,
    this.onShare,
    this.compact = false,
  });

  final String code;
  final String? label;
  final VoidCallback? onNavigate;
  final VoidCallback? onShare;
  final bool compact;

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('DIGIPIN copied: $code'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.greenSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.green.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TactilePress(
            onTap: () => _copy(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.grid_3x3_rounded,
                  size: 14,
                  color: AppColors.green,
                ),
                const SizedBox(width: 5),
                if (label != null) ...[
                  Text(
                    '$label · ',
                    style: TextStyle(
                      fontSize: compact ? 11 : 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.green,
                    ),
                  ),
                ],
                Text(
                  code,
                  style: TextStyle(
                    fontSize: compact ? 11.5 : 12.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    fontFamily: 'monospace',
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.copy_rounded,
                  size: compact ? 12 : 13,
                  color: AppColors.green.withValues(alpha: 0.8),
                ),
              ],
            ),
          ),
          if (onShare != null) ...[
            const SizedBox(width: 6),
            TactilePress(
              onTap: onShare,
              child: const Icon(
                Icons.share_rounded,
                size: 15,
                color: AppColors.green,
              ),
            ),
          ],
          if (onNavigate != null) ...[
            const SizedBox(width: 6),
            TactilePress(
              onTap: onNavigate,
              child: const Icon(
                Icons.near_me_rounded,
                size: 15,
                color: AppColors.orange,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens a compact sheet to paste/type any DIGIPIN and jump or navigate to it.
Future<({String code, LatLng point})?> showDigipinLookupSheet(
  BuildContext context,
) async {
  final ctrl = TextEditingController();
  String? error;
  ({String code, LatLng point})? result;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          final raw = ctrl.text.trim().toUpperCase();
          final decoded = Digipin.decode(raw);
          if (decoded == null) {
            setState(() => error = 'Enter a valid 10-character DIGIPIN (e.g. 39J-49L-L8T4).');
            return;
          }
          final clean = raw.replaceAll('-', '').replaceAll(' ', '');
          final formatted =
              '${clean.substring(0, 3)}-${clean.substring(3, 6)}-${clean.substring(6, 10)}';
          result = (code: formatted, point: LatLng(decoded.lat, decoded.lng));
          Navigator.of(ctx).pop();
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6D0C4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Icon(Icons.grid_3x3_rounded, color: AppColors.green),
                    SizedBox(width: 8),
                    Text(
                      'Find a DIGIPIN',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Works 100% offline. Paste a 10-character DIGIPIN to drop a pin, '
                  'set it as your meet point, or navigate directly.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.35),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                  decoration: InputDecoration(
                    hintText: '39J-49L-L8T4',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Paste',
                      icon: const Icon(Icons.paste_rounded),
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null) {
                          ctrl.text = data!.text!.trim().toUpperCase();
                          setState(() => error = null);
                        }
                      },
                    ),
                  ),
                  onSubmitted: (_) => submit(),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: AppColors.orangeDark,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.green,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: submit,
                    icon: const Icon(Icons.location_searching_rounded, size: 20),
                    label: const Text('Locate on Map'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  ctrl.dispose();
  return result;
}
