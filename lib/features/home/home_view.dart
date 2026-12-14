import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:user_app/app/user_theme.dart';
import 'package:user_app/core/widgets/feedback_widgets.dart';
import 'package:user_app/features/orders/order_providers.dart';
import 'package:user_app/features/orders/order_models.dart';
import 'package:user_app/features/orders/order_history_view.dart';
import 'package:user_app/features/maps/location_picker_page.dart';

part 'home_campaigns.dart';

class HomeView extends ConsumerStatefulWidget {
  const HomeView({
    required this.onRide,
    required this.onDelivery,
    required this.onHistory,
    required this.onBookAgain,
    this.onCreateDraft,
    super.key,
  });

  final VoidCallback onRide;
  final VoidCallback onDelivery;
  final VoidCallback onHistory;
  final ValueChanged<OrderDraft> onBookAgain;
  final ValueChanged<OrderDraft>? onCreateDraft;

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  LocationSelection? _pickup;
  LocationSelection? _destination;

  Widget _serviceNotice(String message) => UserInlineMessage(
    message: message,
    actionLabel: 'إعادة المحاولة',
    onAction: () => ref.invalidate(homeServicesProvider),
  );

  Future<void> _selectLocation(bool pickup) async {
    final selection = await pickMapLocation(
      context,
      title: pickup ? 'اختر نقطة الاستلام' : 'اختر الوجهة',
      initial: pickup ? _pickup : _destination,
    );
    if (!mounted || selection == null) return;
    setState(() {
      if (pickup) {
        _pickup = selection;
      } else {
        _destination = selection;
      }
    });
  }

  Future<void> _start(ServiceType service, VoidCallback fallback) async {
    final onCreateDraft = widget.onCreateDraft;
    if (onCreateDraft == null) {
      fallback();
      return;
    }
    var pickup = _pickup;
    var destination = _destination;
    if (pickup == null) {
      pickup = await pickMapLocation(context, title: 'اختر نقطة الاستلام');
      if (!mounted || pickup == null) return;
      setState(() => _pickup = pickup);
    }
    if (destination == null) {
      destination = await pickMapLocation(context, title: 'اختر الوجهة');
      if (!mounted || destination == null) return;
      setState(() => _destination = destination);
    }
    onCreateDraft(
      OrderDraft(
        service: service,
        pickup: pickup,
        destination: destination,
        // Client-only draft: CreateOrderPage obtains the trusted quote and fare.
        proposedPrice: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(orderHistoryProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(homeServicesProvider);
        ref.invalidate(activeOrderProvider);
        ref.invalidate(orderHistoryProvider);
        ref.invalidate(orderHistoryPageProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          BikoSpace.md,
          BikoSpace.sm,
          BikoSpace.md,
          BikoSpace.xl,
        ),
        children: [
          Text(
            'إلى أين؟',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Material(
            color: const Color(0xFFF3F5F8),
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _Stop(
                  key: const Key('home-pickup-location'),
                  pickup: true,
                  address: _pickup?.displayAddress,
                  onTap: () => _selectLocation(true),
                ),
                const Padding(
                  padding: EdgeInsetsDirectional.only(start: 54, end: 18),
                  child: Divider(height: 1),
                ),
                _Stop(
                  key: const Key('home-destination-location'),
                  pickup: false,
                  address: _destination?.displayAddress,
                  onTap: () => _selectLocation(false),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text('احجز الآن', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ref
              .watch(homeServicesProvider)
              .when(
                skipLoadingOnRefresh: false,
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => _serviceNotice('تعذر تحميل الخدمات.'),
                data: (enabled) => enabled.isEmpty
                    ? _serviceNotice('لا توجد خدمات متاحة حاليًا.')
                    : Column(
                        children: [
                          LayoutBuilder(
                            builder: (context, bounds) {
                              final paired =
                                  enabled.length > 1 &&
                                  bounds.maxWidth >= 328 &&
                                  MediaQuery.textScalerOf(context).scale(16) <=
                                      18;
                              final options = <Widget>[
                                if (enabled.contains(ServiceType.delivery))
                                  _ServiceOption(
                                    compact: paired,
                                    key: const Key('delivery-service'),
                                    delivery: true,
                                    onTap: () => _start(
                                      ServiceType.delivery,
                                      widget.onDelivery,
                                    ),
                                  ),

                                if (enabled.contains(ServiceType.ride))
                                  _ServiceOption(
                                    compact: paired,
                                    key: const Key('ride-service'),
                                    delivery: false,
                                    onTap: () =>
                                        _start(ServiceType.ride, widget.onRide),
                                  ),
                              ];
                              if (!paired) {
                                return Column(spacing: 10, children: options);
                              }
                              return Row(
                                spacing: 12,
                                children: [
                                  for (final option in options)
                                    Expanded(child: option),
                                ],
                              );
                            },
                          ),
                          if (enabled.contains(ServiceType.delivery)) ...[
                            const SizedBox(height: 22),
                            _Campaigns(
                              onBook: () => _start(
                                ServiceType.delivery,
                                widget.onDelivery,
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
          if (history.asData?.value.isEmpty != true) ...[
            const SizedBox(height: BikoSpace.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'آخر طلب',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: widget.onHistory,
                  child: const Text('كل الطلبات'),
                ),
              ],
            ),
            const SizedBox(height: BikoSpace.sm),
            history.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => UserInlineMessage(
                message: 'تعذر تحميل آخر طلب. يمكنك إنشاء طلب جديد الآن.',
                actionLabel: 'إعادة المحاولة',
                onAction: () {
                  ref
                    ..invalidate(orderHistoryProvider)
                    ..invalidate(orderHistoryPageProvider);
                },
              ),
              data: (orders) => orders.isEmpty
                  ? const SizedBox.shrink()
                  : OrderHistoryCard(
                      order: orders.first,
                      onOpenDetails: () =>
                          context.push('/orders/${orders.first.id}'),
                      onBookAgain: () =>
                          widget.onBookAgain(orders.first.bookAgainDraft()),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class HomeBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeBar({required this.onAccount, super.key});
  final VoidCallback onAccount;
  @override
  Size get preferredSize => const Size.fromHeight(62);
  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 62,
    title: Semantics(
      label: 'بيكو',
      excludeSemantics: true,
      child: Text(
        'BIKO',
        textDirection: TextDirection.ltr,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w900,
          letterSpacing: -1.4,
          color: UserColors.primary,
          fontSize: 29,
        ),
      ),
    ),
    actions: [
      IconButton(
        tooltip: 'عرض حسابي',
        onPressed: onAccount,
        icon: const CircleAvatar(
          radius: 19,
          backgroundColor: UserColors.surfaceSecondary,
          child: Icon(
            Icons.person_outline_rounded,
            color: UserColors.text,
            size: 23,
          ),
        ),
      ),
      const SizedBox(width: 10),
    ],
  );
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.pickup,
    required this.address,
    required this.onTap,
    super.key,
  });
  final bool pickup;
  final String? address;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final label = pickup ? 'نقطة الاستلام' : 'الوجهة';
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Icon(
                pickup ? Icons.my_location_rounded : Icons.location_on_rounded,
                color: pickup ? UserColors.text : UserColors.primary,
                size: 23,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (address != null)
                      Text(label, style: Theme.of(context).textTheme.bodySmall),
                    Text(
                      address ?? label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.map_outlined, color: UserColors.muted, size: 21),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceOption extends StatelessWidget {
  const _ServiceOption({
    required this.compact,
    required this.delivery,
    required this.onTap,
    super.key,
  });
  final bool compact;
  final bool delivery;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: delivery ? const Color(0xFFFFE9E5) : UserColors.surfaceSecondary,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(22),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 10, 8),
        child: Flex(
          direction: compact ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: compact
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Flexible(
              fit: compact ? FlexFit.loose : FlexFit.tight,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    delivery ? 'توصيل' : 'رحلة',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    delivery ? 'طرد حتى 8 كجم' : 'راكب واحد',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  if (!compact) const SizedBox(height: 10),
                  if (!compact)
                    const CircleAvatar(
                      radius: 15,
                      backgroundColor: UserColors.text,
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                ],
              ),
            ),
            Image.asset(
              delivery ? 'assets/biko/scooter.webp' : 'assets/biko/ride.webp',
              width: compact
                  ? double.infinity
                  : MediaQuery.sizeOf(context).width.clamp(200, 420) * .36,
              height: compact ? 88 : 117,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    ),
  );
}
