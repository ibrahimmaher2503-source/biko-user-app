import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:user_app/app/user_theme.dart';
import 'package:user_app/core/widgets/feedback_widgets.dart';
import 'package:user_app/features/orders/order_providers.dart';
import 'package:user_app/features/orders/order_models.dart';
import 'package:user_app/features/orders/order_rules.dart';
import 'package:user_app/features/maps/location_picker_page.dart';
import 'package:user_app/features/maps/route_preview_map.dart';

part 'booking_controller.dart';

class CreateOrderPage extends ConsumerStatefulWidget {
  const CreateOrderPage({
    required this.service,
    this.prefill,
    this.onCreated,
    super.key,
  });

  final ServiceType service;
  final OrderDraft? prefill;
  final ValueChanged<CustomerOrder>? onCreated;

  @override
  ConsumerState<CreateOrderPage> createState() => _CreateOrderPageState();
}

class _CreateOrderPageState extends ConsumerState<CreateOrderPage> {
  final _formKey = GlobalKey<FormState>();
  late final BookingController controller;

  @override
  void initState() {
    super.initState();
    controller =
        BookingController(
            ProviderScope.containerOf(context, listen: false),
            widget.service,
            _finish,
          )
          ..initialize(widget.prefill)
          ..addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (controller._busy) return;
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      final field = invalid.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (field.mounted) {
          Scrollable.ensureVisible(field.context, alignment: .3);
        }
      });
      return;
    }
    await controller._submit();
  }

  Future<void> _selectLocation(bool pickup) async {
    if (controller._busy) return;
    final value = await pickMapLocation(
      context,
      title: pickup ? 'اختر نقطة الاستلام' : 'اختر الوجهة',
      initial: pickup ? controller._pickup : controller._destination,
    );
    if (value == null || !mounted) return;
    await controller.selectLocation(pickup, value);
  }

  void _finish(CustomerOrder order) {
    ref.invalidate(activeOrderProvider);
    ref.invalidate(orderHistoryProvider);
    ref.invalidate(orderHistoryPageProvider);
    if (widget.onCreated != null) {
      widget.onCreated!(order);
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final delivery = widget.service == ServiceType.delivery;
    return Scaffold(
      appBar: AppTopBar(title: delivery ? 'طلب توصيل' : 'طلب رحلة'),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    BikoSpace.md,
                    BikoSpace.sm,
                    BikoSpace.md,
                    BikoSpace.xl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: delivery
                              ? UserColors.primarySoft
                              : UserColors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    delivery
                                        ? 'أرسل طردك بسهولة'
                                        : 'إلى أين تريد الذهاب؟',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const Text('حدّد مسارك واقترح سعرك'),
                                ],
                              ),
                            ),
                            Image.asset(
                              delivery
                                  ? 'assets/biko/scooter.webp'
                                  : 'assets/biko/ride.webp',
                              width: 94,
                              height: 72,
                              excludeFromSemantics: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      LocationField(
                        fieldKey: const Key('pickup-location'),
                        label: 'نقطة الاستلام',
                        address: controller._pickup?.displayAddress,
                        enabled: !controller._busy,
                        onTap: () => _selectLocation(true),
                      ),
                      const SizedBox(height: BikoSpace.gap),
                      LocationField(
                        fieldKey: const Key('destination-location'),
                        label: 'الوجهة',
                        address: controller._destination?.displayAddress,
                        enabled: !controller._busy,
                        onTap: () => _selectLocation(false),
                      ),
                      if (controller._quoteLoading) ...[
                        const SizedBox(height: BikoSpace.md),
                        const InlineLoading(
                          label: 'جاري حساب المسار والسعر...',
                          icon: Icons.route_rounded,
                        ),
                      ],
                      if (controller._quoteError != null) ...[
                        const SizedBox(height: BikoSpace.md),
                        UserInlineMessage(
                          message: controller._quoteError!,
                          icon: Icons.error_outline,
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: controller._quoteLoading
                                ? null
                                : controller._refreshQuote,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('إعادة حساب المسار'),
                          ),
                        ),
                      ],
                      if (delivery) ...[
                        const SizedBox(height: BikoSpace.section),
                        Card(
                          color: UserColors.surface,
                          child: Padding(
                            padding: const EdgeInsets.all(BikoSpace.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'المستلم والطرد',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: BikoSpace.sm),
                                Text(
                                  'طرد واحد، حتى 8 كجم وقيمة معلنة حتى 3000 ج.م.',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: BikoSpace.md),
                                TextFormField(
                                  key: const Key('recipient-name'),
                                  controller: controller._recipientName,
                                  enabled: !controller._busy,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'اسم المستلم',
                                  ),
                                  validator: (value) =>
                                      requiredText(value, 'اسم المستلم مطلوب.'),
                                ),
                                const SizedBox(height: BikoSpace.gap),
                                TextFormField(
                                  key: const Key('recipient-phone'),
                                  controller: controller._recipientPhone,
                                  enabled: !controller._busy,
                                  keyboardType: TextInputType.phone,
                                  textDirection: TextDirection.ltr,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'هاتف المستلم',
                                  ),
                                  validator: (value) => requiredText(
                                    value,
                                    'هاتف المستلم مطلوب.',
                                  ),
                                ),
                                const SizedBox(height: BikoSpace.gap),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        key: const Key('parcel-weight'),
                                        controller: controller._weight,
                                        enabled: !controller._busy,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        textDirection: TextDirection.ltr,
                                        decoration: const InputDecoration(
                                          labelText: 'الوزن (كجم)',
                                        ),
                                        validator: parcelWeight,
                                      ),
                                    ),
                                    const SizedBox(width: BikoSpace.gap),
                                    Expanded(
                                      child: TextFormField(
                                        key: const Key('declared-value'),
                                        controller: controller._declaredValue,
                                        enabled: !controller._busy,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        textDirection: TextDirection.ltr,
                                        decoration: const InputDecoration(
                                          labelText: 'القيمة (ج.م)',
                                        ),
                                        validator: declaredValue,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: BikoSpace.gap),
                                const Text(
                                  'لا نقبل الأسلحة أو المواد الخطرة أو الحيوانات أو الأدوية المبردة.',
                                  style: TextStyle(
                                    color: UserColors.muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (controller._quote case final quote?) ...[
                        const SizedBox(height: BikoSpace.md),
                        RoutePreviewMap(quote: quote),
                        const SizedBox(height: BikoSpace.gap),
                        _PricingSummary(quote: quote),
                        const SizedBox(height: BikoSpace.gap),
                        _ProposedPriceEditor(
                          controller: controller._price,
                          enabled: !controller._busy,
                          quote: quote,
                          onFieldSubmitted: (_) => _submit(),
                        ),
                      ],
                      if (controller._quote == null) ...[
                        const SizedBox(height: BikoSpace.section),
                        _ProposedPriceEditor(
                          controller: controller._price,
                          enabled: !controller._busy,
                          quote: null,
                          onFieldSubmitted: (_) => _submit(),
                        ),
                      ],
                      if (controller._error != null) ...[
                        const SizedBox(height: BikoSpace.sm),
                        UserInlineMessage(
                          message: controller._error!,
                          icon: Icons.error_outline_rounded,
                        ),
                      ],
                      if (controller._reconciler.phase !=
                          RecoveryPhase.idle) ...[
                        const SizedBox(height: BikoSpace.sm),
                        ConnectionStateView(
                          phase: controller._reconciler.phase,
                          onRetry:
                              controller._reconciler.phase ==
                                  RecoveryPhase.unavailable
                              ? controller._retryRecovery
                              : null,
                        ),
                      ],
                      const SizedBox(height: BikoSpace.lg),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BikoSpace.md,
                  vertical: BikoSpace.sm,
                ),
                child: PrimaryButton(
                  key: const Key('create-order'),
                  onPressed:
                      controller._busy ||
                          controller._quoteLoading ||
                          controller._quote == null
                      ? null
                      : _submit,
                  icon: Icons.gavel_rounded,
                  label: controller._busy
                      ? 'جاري التحقق...'
                      : 'عرض على السائقين',
                  isLoading: controller._busy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProposedPriceEditor extends StatelessWidget {
  const _ProposedPriceEditor({
    required this.controller,
    required this.enabled,
    required this.quote,
    required this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final RouteQuote? quote;
  final ValueChanged<String> onFieldSubmitted;

  void _adjust(RouteQuote route, int delta) {
    final entered = double.tryParse(normalizeOrderNumber(controller.text));
    final amount = entered != null && entered.isFinite && entered > 0
        ? entered
        : route.suggestedPrice;
    final value = (amount + delta)
        .clamp(route.minimumCustomerPrice, double.infinity)
        .toDouble();
    final text = formatAmount(value);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    color: UserColors.primarySoft,
    child: Padding(
      padding: const EdgeInsets.all(BikoSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'سعرك المقترح',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (quote case final route?)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton.filled(
                      tooltip: 'زيادة جنيه',
                      onPressed: enabled ? () => _adjust(route, 1) : null,
                      icon: const Icon(Icons.add),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'تقليل جنيه',
                      onPressed: enabled ? () => _adjust(route, -1) : null,
                      icon: const Icon(Icons.remove),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: BikoSpace.xs),
          const Text(
            'هذا هو السعر الذي يراه السائقون. الدفع نقدًا بالسعر المتفق عليه.',
          ),
          const SizedBox(height: BikoSpace.sm),
          PriceInput(
            fieldKey: const Key('proposed-price'),
            controller: controller,
            label: 'سعرك',
            supportingText: quote == null
                ? 'احسب المسار أولًا لمعرفة الحد الأدنى.'
                : 'الحد الأدنى ${formatAmount(quote!.minimumCustomerPrice)} ج.م',
            enabled: enabled,
            validator: (value) => proposedPriceForQuote(value, quote),
            onFieldSubmitted: onFieldSubmitted,
          ),
        ],
      ),
    ),
  );
}

class _PricingSummary extends StatelessWidget {
  const _PricingSummary({required this.quote});
  final RouteQuote quote;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(BikoSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceAround,
            runSpacing: 12,
            spacing: 12,
            children: [
              for (final metric in [
                (
                  Icons.route_rounded,
                  'المسافة',
                  '${(quote.distanceMeters / 1000).toStringAsFixed(1)} كم',
                ),
                (
                  Icons.schedule_rounded,
                  'الوقت التقريبي',
                  '${(quote.durationSeconds / 60).ceil()} دقيقة',
                ),
              ])
                Column(
                  children: [
                    Icon(
                      metric.$1,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    Text(
                      metric.$2,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      metric.$3,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: BikoSpace.md),
          DecoratedBox(
            decoration: BoxDecoration(
              color: UserColors.primarySoft,
              borderRadius: BorderRadius.circular(BikoRadius.medium),
            ),
            child: Padding(
              padding: const EdgeInsets.all(BikoSpace.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'السعر المقترح من بيكو',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    '${formatAmount(quote.suggestedPrice)} ج.م',
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: BikoSpace.sm),
          Text(
            'الحد الأدنى: ${formatAmount(quote.minimumCustomerPrice)} ج.م. اختر سعرك قبل الإرسال.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
