import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:user_app/app/user_theme.dart';
import 'package:user_app/core/widgets/driver_avatar.dart';
import 'package:user_app/core/widgets/feedback_widgets.dart';
import 'package:user_app/features/orders/order_models.dart';

class BiddingCountdown extends StatefulWidget {
  const BiddingCountdown({
    required this.expiresAt,
    required this.onElapsed,
    super.key,
  });

  final DateTime expiresAt;
  final VoidCallback onElapsed;

  @override
  State<BiddingCountdown> createState() => _BiddingCountdownState();
}

class _BiddingCountdownState extends State<BiddingCountdown> {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant BiddingCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiresAt != widget.expiresAt) _start();
  }

  void _start() {
    _timer?.cancel();
    _notified = false;
    _tick();
    if (_remaining > Duration.zero) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  void _tick() {
    final value = widget.expiresAt.toUtc().difference(DateTime.now().toUtc());
    final next = value.isNegative ? Duration.zero : value;
    if (mounted) setState(() => _remaining = next);
    if (next == Duration.zero && !_notified) {
      _notified = true;
      _timer?.cancel();
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onElapsed());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = (_remaining.inMilliseconds / 1000).ceil();
    final label =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    return Semantics(
      liveRegion: seconds == 0,
      label: 'الوقت المتبقي $label',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: UserColors.primarySoft,
          borderRadius: BorderRadius.circular(BikoRadius.medium),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BikoSpace.md,
            vertical: BikoSpace.sm,
          ),
          child: Row(
            children: [
              Icon(
                Icons.gavel_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: BikoSpace.sm),
              Expanded(
                child: Text(
                  'الوقت المتبقي لاستقبال العروض',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              SizedBox.square(
                dimension: 76,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: CircularProgressIndicator(
                          value: (seconds / 90).clamp(0.0, 1.0).toDouble(),
                          strokeWidth: 5,
                          backgroundColor: Colors.white,
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DriverOffersSection extends StatelessWidget {
  const DriverOffersSection({
    required this.offers,
    required this.disabled,
    required this.onSelect,
    super.key,
  });

  final List<DriverOffer> offers;
  final bool disabled;
  final ValueChanged<DriverOffer> onSelect;

  @override
  Widget build(BuildContext context) {
    if (offers.isEmpty) {
      return Card(
        color: UserColors.surfaceSecondary,
        child: const Padding(
          padding: EdgeInsets.all(BikoSpace.md),
          child: UserInlineMessage(
            message:
                'لم يصل أي عرض حتى الآن. ستظهر العروض تلقائيًا، ويمكنك التحديث يدويًا.',
            icon: Icons.hourglass_empty_rounded,
          ),
        ),
      );
    }
    final lowest = offers
        .map((offer) => offer.price)
        .reduce((a, b) => a < b ? a : b);
    final hasRange = offers.any((other) => other.price > lowest);
    return Column(
      children: [
        for (final offer in offers) ...[
          DriverOfferCard(
            offer: offer,
            lowest: hasRange && offer.price == lowest,
            onSelect: disabled ? null : () => onSelect(offer),
          ),
          if (offer != offers.last) const SizedBox(height: BikoSpace.gap),
        ],
      ],
    );
  }
}

class DriverOfferCard extends StatelessWidget {
  const DriverOfferCard({
    required this.offer,
    this.lowest = false,
    this.showAction = true,
    this.onSelect,
    super.key,
  });

  final DriverOffer offer;
  final bool lowest;
  final bool showAction;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) => Card(
    color: lowest ? const Color(0xFFE2F6EB) : UserColors.surface,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DriverAvatar(
                name: offer.driverFirstName,
                url: offer.driverPhotoUrl,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.driverFirstName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${offer.completedTripCount} رحلة مكتملة',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (lowest)
                      const Text(
                        'أقل سعر',
                        style: TextStyle(
                          color: Color(0xFF006346),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    PriceDisplay(offer.price, compact: true),
                  ],
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  offer.driverType == DriverType.independent
                      ? 'سائق مستقل'
                      : 'سائق مكتب${offer.officeDisplayName == null ? '' : '، ${offer.officeDisplayName}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (showAction)
                Semantics(
                  label:
                      'عرض ${offer.driverFirstName} بقيمة ${formatAmount(offer.price)} جنيه',
                  child: TextButton.icon(
                    onPressed: onSelect,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('اختيار'),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
