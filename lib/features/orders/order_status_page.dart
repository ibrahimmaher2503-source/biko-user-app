import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:user_app/core/widgets/feedback_widgets.dart';
import 'package:user_app/features/orders/widgets/assigned_driver_widgets.dart';
import 'package:user_app/features/orders/widgets/order_status_actions.dart';
import 'package:user_app/features/orders/widgets/offer_widgets.dart';
import 'package:user_app/features/orders/order_providers.dart';
import 'package:user_app/features/orders/order_models.dart';
import 'package:user_app/features/orders/customer_order_contact.dart';
import 'package:user_app/features/orders/order_rules.dart';
import 'package:user_app/features/orders/order_tracking.dart';

part 'order_status_controller.dart';

class OrderStatusPage extends ConsumerStatefulWidget {
  const OrderStatusPage({required this.initialOrder, super.key});

  final CustomerOrder initialOrder;

  @override
  ConsumerState<OrderStatusPage> createState() => _OrderStatusPageState();
}

class _OrderStatusPageState extends ConsumerState<OrderStatusPage> {
  final _cancellationReason = TextEditingController();
  late final OrderStatusController controller;

  @override
  void initState() {
    super.initState();
    controller = OrderStatusController(
      ProviderScope.containerOf(context, listen: false),
      widget.initialOrder,
    )..addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void didUpdateWidget(covariant OrderStatusPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.initialOrder, widget.initialOrder)) {
      controller.replaceOrder(widget.initialOrder);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    _cancellationReason.dispose();
    super.dispose();
  }

  Future<void> _confirmOffer(DriverOffer offer) async {
    final order = controller._order;
    final confirmed = await showBikoBottomSheet<bool>(
      context: context,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('تأكيد العرض', style: Theme.of(sheet).textTheme.titleLarge),
            const SizedBox(height: 16),
            DriverOfferCard(offer: offer, showAction: false),
            const SizedBox(height: 16),
            RouteSummary(
              pickupAddress: order.pickup.displayAddress,
              destinationAddress: order.destination.displayAddress,
            ),
            const SizedBox(height: 16),
            const Text('الدفع نقدًا عند الوصول'),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'قبول العرض • ${formatAmount(offer.price)} ج.م',
              onPressed: () => Navigator.pop(sheet, true),
            ),
            TextButton(
              onPressed: () => Navigator.pop(sheet, false),
              child: const Text('الرجوع للعروض'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true || controller._actionsBlocked) return;
    final current = controller._order;
    if (current.id != order.id || current.status != OrderStatus.bidding) return;
    final expired = current.biddingElapsed();
    if (expired ||
        !controller._offers.any(
          (item) =>
              item.id == offer.id &&
              item.price == offer.price &&
              item.driverPublicId == offer.driverPublicId,
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('العرض لم يعد متاحًا. راجع حالة الطلب.')),
      );
      await controller._refresh(expireElapsed: expired);
      return;
    }
    await controller._accept(offer);
  }

  void _bookAgain() {
    final draft = controller._order.bookAgainDraft();
    ref.invalidate(activeOrderProvider);
    context.push(
      '/book/${draft.service == ServiceType.ride ? 'ride' : 'delivery'}',
      extra: draft,
    );
  }

  void _returnHome() {
    ref.invalidate(activeOrderProvider);
    ref.invalidate(orderHistoryProvider);
    ref.invalidate(orderHistoryPageProvider);
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final terminal = isTerminalOrder(controller._order.status);
    final bidding = controller._order.status == OrderStatus.bidding;
    return Scaffold(
      appBar: AppTopBar(
        title: bidding ? 'العروض' : 'حالة الطلب',
        actions: [
          IconButton(
            tooltip: 'تحديث الحالة',
            onPressed: controller._actionsBlocked ? null : controller._refresh,
            icon: controller._refreshing
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            BikoSpace.md,
            BikoSpace.sm,
            BikoSpace.md,
            BikoSpace.xl,
          ),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 8,
              children: [
                ServiceTypeBadge(code: controller._order.service.databaseValue),
                StatusBadge(
                  label: orderStatusLabel(controller._order.status),
                  color: orderStatusColor(context, controller._order.status),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (terminal)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TerminalSummary(order: controller._order),
                  if (controller._order.status == OrderStatus.completed)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'رأيك في الرحلة',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const Text(
                                'تقدر تتصل بالسائق أو تبعت له رسالة خلال ٢٤ ساعة من الإتمام.',
                              ),
                              TripContact(
                                orderId: controller._order.id,
                                review: true,
                                driverName: controller._reviewName,
                                destination: controller
                                    ._order
                                    .destination
                                    .displayAddress,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              )
            else if (!bidding) ...[
              Text(
                _activeOrderHeading(controller._order),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (controller._order.driverId != null)
                AssignedDriverTrackingCard(
                  order: controller._order,
                  service: ref.read(orderTrackingServiceProvider),
                ),
              const SizedBox(height: 12),
            ],
            if (bidding) ...[
              const SizedBox(height: BikoSpace.md),
              if (controller._offers.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'نبحث عن عروض السائقين',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              BiddingCountdown(
                expiresAt: controller._order.biddingExpiresAt!,
                onElapsed: () => controller._refresh(expireElapsed: true),
              ),
              const SizedBox(height: BikoSpace.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'عروض السائقين (${controller._offers.length})',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: controller._actionsBlocked
                        ? null
                        : controller._refresh,
                    child: const Text('تحديث'),
                  ),
                ],
              ),
              const SizedBox(height: BikoSpace.sm),
              DriverOffersSection(
                offers: controller._offers,
                disabled: controller._actionsBlocked,
                onSelect: _confirmOffer,
              ),
            ],
            if (!terminal &&
                !bidding &&
                controller._order.driverId != null) ...[
              const SizedBox(height: BikoSpace.md),
              Text(
                'تحقّق من السائق والدراجة',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: BikoSpace.sm),
              if (controller._driver == null)
                UserInlineMessage(
                  message:
                      'تعذر تحميل ملخص السائق الآن. حالة الطلب ما زالت محفوظة.',
                  actionLabel: 'إعادة المحاولة',
                  onAction: controller._loadDriver,
                )
              else
                DriverSummaryCard(driver: controller._driver!),
              const SizedBox(height: BikoSpace.sm),
              CustomerOrderContactActions(order: controller._order),
              TripContact(orderId: controller._order.id),
            ],
            if (controller._order.service == ServiceType.delivery &&
                !isTerminalOrder(controller._order.status) &&
                controller._deliveryCode != null) ...[
              const SizedBox(height: BikoSpace.sm),
              DeliveryConfirmationCodeCard(code: controller._deliveryCode!),
            ],
            if (!terminal) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      RouteSummary(
                        pickupAddress: controller._order.pickup.displayAddress,
                        destinationAddress:
                            controller._order.destination.displayAddress,
                        compact: bidding,
                      ),
                      const Divider(height: 24),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16,
                        children: [
                          Text(bidding ? 'سعرك المقترح' : 'السعر المتفق عليه'),
                          PriceDisplay(
                            controller._order.agreedPrice ??
                                controller._order.proposedPrice,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (controller._readFailure != null) ...[
              const SizedBox(height: BikoSpace.md),
              UserInlineMessage(
                message: controller._readFailure!.message,
                actionLabel: 'إعادة المحاولة',
                onAction: controller._refresh,
                icon: Icons.cloud_off_outlined,
              ),
            ],
            if (controller._actionMessage != null) ...[
              const SizedBox(height: BikoSpace.md),
              UserInlineMessage(
                message: controller._actionMessage!,
                icon: Icons.info_outline_rounded,
              ),
            ],
            if (controller._reconciler.phase != RecoveryPhase.idle) ...[
              const SizedBox(height: BikoSpace.md),
              ConnectionStateView(
                phase: controller._reconciler.phase,
                onRetry:
                    controller._reconciler.phase == RecoveryPhase.unavailable
                    ? controller._retryMutationRead
                    : null,
              ),
            ],
            if (customerCanCancel(controller._order.status) &&
                !controller._showCancellation) ...[
              const SizedBox(height: BikoSpace.lg),
              OutlinedButton.icon(
                key: const Key('show-cancellation'),
                onPressed: controller._actionsBlocked
                    ? null
                    : () => setState(() => controller._showCancellation = true),
                icon: const Icon(Icons.close_rounded),
                label: const Text('إلغاء الطلب'),
              ),
            ],
            if (controller._showCancellation) ...[
              const SizedBox(height: BikoSpace.section),
              CancellationPanel(
                reasonController: _cancellationReason,
                reasonRequired: cancellationReasonRequired(
                  controller._order.status,
                ),
                isLate: const {
                  OrderStatus.driverOnWay,
                  OrderStatus.driverArrived,
                }.contains(controller._order.status),
                busy: controller._actionsBlocked,
                onConfirm: () => controller._cancel(_cancellationReason.text),
                onBack: () =>
                    setState(() => controller._showCancellation = false),
              ),
            ],
            if (controller._order.status == OrderStatus.inProgress) ...[
              const SizedBox(height: BikoSpace.section),
              UserInlineMessage(
                message: controller._order.service == ServiceType.delivery
                    ? 'بدأ التوصيل. الإلغاء المباشر غير متاح، وتحتاج الحالات الطارئة إلى الدعم.'
                    : 'بدأت الرحلة. الإلغاء المباشر غير متاح، وتحتاج الحالات الطارئة إلى الدعم.',
                icon: Icons.support_agent_rounded,
              ),
            ],
            if (terminal) ...[
              const SizedBox(height: BikoSpace.lg),
              TerminalActions(
                order: controller._order,
                onBookAgain: _bookAgain,
                onHome: _returnHome,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _activeOrderHeading(CustomerOrder order) => switch (order.status) {
  OrderStatus.driverAssigned => 'تم اختيار السائق',
  OrderStatus.driverOnWay => 'السائق في الطريق',
  OrderStatus.driverArrived => 'وصل السائق',
  OrderStatus.inProgress =>
    order.service == ServiceType.delivery ? 'التوصيل جارٍ' : 'الرحلة جارية',
  _ => 'حالة الطلب',
};

class _TerminalSummary extends StatelessWidget {
  const _TerminalSummary({required this.order});
  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final color = orderStatusColor(context, order.status);
    final title = switch (order.status) {
      OrderStatus.completed => 'اكتمل طلبك',
      OrderStatus.cancelled => 'تم إلغاء الطلب',
      _ => 'انتهت مهلة الطلب',
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(BikoRadius.large),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BikoSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              switch (order.status) {
                OrderStatus.completed => Icons.check_circle_rounded,
                OrderStatus.cancelled => Icons.cancel_rounded,
                _ => Icons.timer_off_rounded,
              },
              color: color,
              size: 68,
            ),
            const SizedBox(height: BikoSpace.sm),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: BikoSpace.sm),
            RouteSummary(
              pickupAddress: order.pickup.displayAddress,
              destinationAddress: order.destination.displayAddress,
              compact: true,
            ),
            const SizedBox(height: BikoSpace.md),
            Center(
              child: PriceDisplay(
                order.agreedPrice ?? order.proposedPrice,
                label: order.status == OrderStatus.completed
                    ? 'المبلغ النقدي'
                    : 'السعر السابق',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
