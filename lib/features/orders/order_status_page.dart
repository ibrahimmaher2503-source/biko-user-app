import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:user_app/app/user_theme.dart';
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
            if (bidding)
              const JourneyBrief(
                'قارن الأسعار واختر السائق',
                icon: Icons.local_offer_outlined,
              ),
            const SizedBox(height: BikoSpace.md),
            if (terminal)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TerminalSummary(order: controller._order),
                  if (controller._order.status == OrderStatus.completed)
                    TripContact(orderId: controller._order.id, review: true),
                ],
              )
            else
              Card(
                color: bidding ? UserColors.primarySoft : null,
                child: Padding(
                  padding: const EdgeInsets.all(BikoSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        bidding
                            ? 'نبحث عن عروض السائقين'
                            : _activeOrderHeading(controller._order),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: BikoSpace.md),
                      RouteSummary(
                        pickupAddress: controller._order.pickup.displayAddress,
                        destinationAddress:
                            controller._order.destination.displayAddress,
                        compact: bidding,
                      ),
                      const Divider(height: BikoSpace.xl),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              bidding ? 'سعرك المقترح' : 'السعر المتفق عليه',
                            ),
                          ),
                          PriceDisplay(
                            controller._order.agreedPrice ??
                                controller._order.proposedPrice,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            if (bidding) ...[
              const SizedBox(height: BikoSpace.md),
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
                onSelect: controller._accept,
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
            if (!terminal &&
                !bidding &&
                controller._order.driverId != null) ...[
              const SizedBox(height: BikoSpace.md),
              Text(
                'موقع السائق ووقت الوصول',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: BikoSpace.sm),
              AssignedDriverTrackingCard(
                order: controller._order,
                service: ref.read(orderTrackingServiceProvider),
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
              size: 40,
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
