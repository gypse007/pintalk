import 'package:flutter/material.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// Lightweight global handle for the currently running voice room so pressing
/// Back on `TalkScreen` minimizes the call into the background instead of
/// disconnecting or dropping audio/location/island.
///
/// The active `TalkScreen` state registers itself here using a keep-alive
/// route/overlay model; `HomeScreen` renders [MiniCallBar] whenever
/// [active.value] is non-null.
class CallSessionInfo {
  const CallSessionInfo({
    required this.connectionId,
    required this.label,
    required this.isGroup,
    required this.talking,
    required this.mutedCount,
    required this.speakerName,
    required this.onResume,
    required this.onToggleTalk,
    required this.onEnd,
    this.soloName,
  });

  final String connectionId;
  final String label;
  final bool isGroup;
  final bool talking;
  final int mutedCount;
  final String? speakerName;
  final String? soloName;
  final VoidCallback onResume;
  final VoidCallback onToggleTalk;
  final VoidCallback onEnd;
}

/// Describes a call room currently hosted alive in the background.
class HostedCall {
  const HostedCall({
    required this.connectionId,
    required this.label,
    required this.from,
  });

  final String connectionId;
  final String label;
  final String from;
}

class CallSessionHub {
  static final ValueNotifier<CallSessionInfo?> active = ValueNotifier(null);
  static final ValueNotifier<HostedCall?> hosted = ValueNotifier(null);
  static final ValueNotifier<bool> minimized = ValueNotifier(false);

  static bool isRoomActive(String roomId) =>
      hosted.value?.connectionId == roomId ||
      active.value?.connectionId == roomId;

  static void open({
    required String connectionId,
    String? label,
    String from = 'tap',
  }) {
    final current = hosted.value;
    if (current != null && current.connectionId == connectionId) {
      minimized.value = false;
      return;
    }
    hosted.value = HostedCall(
      connectionId: connectionId,
      label: label ?? 'Room',
      from: from,
    );
    minimized.value = false;
  }

  static void minimize() {
    if (hosted.value != null) {
      minimized.value = true;
    }
  }

  static void resume() {
    if (hosted.value != null) {
      minimized.value = false;
    }
  }

  static void endCurrent() {
    hosted.value = null;
    minimized.value = false;
    active.value = null;
  }

  static void clearIfMatches(String roomId) {
    if (active.value?.connectionId == roomId) {
      active.value = null;
    }
    if (hosted.value?.connectionId == roomId) {
      hosted.value = null;
      minimized.value = false;
    }
  }
}

/// Persistent compact bar docked above the bottom nav bar when a call is
/// minimized in the background.
class MiniCallBar extends StatelessWidget {
  const MiniCallBar({super.key, required this.info});

  final CallSessionInfo info;

  @override
  Widget build(BuildContext context) {
    final subtitle = info.soloName != null
        ? 'Solo: ${info.soloName}'
        : info.speakerName != null
            ? '${info.speakerName} speaking'
            : info.talking
                ? 'Your mic is live'
                : 'Connected · tap to return';
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.callBar,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3319201D),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TactilePress(
              onTap: info.onResume,
              child: Row(
                children: [
                  PulseOrb(
                    color: info.talking
                        ? AppColors.orange
                        : const Color(0xFF34D399),
                    size: 9,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          info.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.callBarMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Material(
            color: info.talking ? AppColors.orange : const Color(0xFF283735),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: info.onToggleTalk,
              child: SizedBox(
                width: 38,
                height: 38,
                child: Icon(
                  info.talking ? Icons.mic : Icons.mic_none,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Material(
            color: const Color(0xFFB3261E),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: info.onEnd,
              child: const SizedBox(
                width: 38,
                height: 38,
                child: Icon(
                  Icons.call_end_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
