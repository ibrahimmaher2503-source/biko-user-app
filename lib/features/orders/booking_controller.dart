part of 'create_order_page.dart';

class BookingController extends ChangeNotifier {
  BookingController(this.ref, this.serviceType, this._finish);
  final ServiceType serviceType;
  final ValueChanged<CustomerOrder> _finish;
  final ProviderContainer ref;
  bool mounted = true;

  void _change(VoidCallback action) {
    if (!mounted) return;
    action();
    notifyListeners();
  }

  final _price = TextEditingController();
  final _recipientName = TextEditingController();
  final _recipientPhone = TextEditingController();
  final _weight = TextEditingController();
  final _declaredValue = TextEditingController();
  late final MutationReconciler _reconciler;
  LocationSelection? _pickup;
  LocationSelection? _destination;
  RouteQuote? _quote;
  bool _quoteLoading = false;
  String? _quoteError;
  int _quoteGeneration = 0;
  String? _intentId;
  CustomerOrder? _createdOrder;
  String? _error;

  bool get _busy => _reconciler.blocksActions;
  void initialize(OrderDraft? prefill) {
    _reconciler = MutationReconciler()..addListener(_changed);
    _pickup = prefill?.pickup;
    _destination = prefill?.destination;
    if (prefill != null) {
      if (prefill.proposedPrice > 0) {
        _price.text = formatAmount(prefill.proposedPrice);
      }
      _recipientName.text = prefill.delivery?.recipientName ?? '';
      _recipientPhone.text = prefill.delivery?.recipientPhone ?? '';
      _weight.text = prefill.delivery == null
          ? ''
          : formatAmount(prefill.delivery!.parcelWeightKg);
      _declaredValue.text = prefill.delivery == null
          ? ''
          : formatAmount(prefill.delivery!.declaredValue);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refreshQuote());
      });
    }
    for (final controller in [
      _price,
      _recipientName,
      _recipientPhone,
      _weight,
      _declaredValue,
    ]) {
      controller.addListener(_payloadChanged);
    }
  }

  void _changed() {
    if (mounted) notifyListeners();
  }

  void _payloadChanged() {
    if (!_busy && _createdOrder == null) _intentId = null;
  }

  @override
  void dispose() {
    mounted = false;
    _reconciler.removeListener(_changed);
    _reconciler.dispose();
    _price.dispose();
    _recipientName.dispose();
    _recipientPhone.dispose();
    _weight.dispose();
    _declaredValue.dispose();
    super.dispose();
  }

  OrderDraft _draft() => OrderDraft(
    service: serviceType,
    pickup: _pickup!,
    destination: _destination!,
    proposedPrice: double.parse(normalizeOrderNumber(_price.text)),
    routeQuote: _quote,
    delivery: serviceType == ServiceType.delivery
        ? DeliveryDetails(
            recipientName: _recipientName.text.trim(),
            recipientPhone: _recipientPhone.text.trim(),
            parcelWeightKg: double.parse(normalizeOrderNumber(_weight.text)),
            declaredValue: double.parse(
              normalizeOrderNumber(_declaredValue.text),
            ),
          )
        : null,
  );

  Future<void> selectLocation(bool pickup, LocationSelection value) async {
    _change(() {
      // A changed route invalidates pending quotes even when it is incomplete
      // or has identical endpoints and therefore cannot request a new quote.
      _quoteGeneration++;
      _quoteLoading = false;
      if (pickup) {
        _pickup = value;
      } else {
        _destination = value;
      }
      _quote = null;
      _quoteError = null;
      _intentId = null;
    });
    if (_pickup != null && _destination != null && _pickup != _destination) {
      await _refreshQuote();
    }
  }

  Future<void> _refreshQuote() async {
    final pickup = _pickup;
    final destination = _destination;
    if (pickup == null || destination == null || pickup == destination) return;
    final generation = ++_quoteGeneration;
    _change(() {
      _quoteLoading = true;
      _quoteError = null;
      _quote = null;
      _intentId = null;
    });
    try {
      final quote = await ref
          .read(bookingRepositoryProvider)
          .createRouteQuote(serviceType, pickup, destination);
      if (!mounted || generation != _quoteGeneration) return;
      _change(() {
        _quote = quote;
        _pickup = LocationSelection(
          displayAddress: pickup.displayAddress,
          latitude: quote.pickup.latitude,
          longitude: quote.pickup.longitude,
        );
        _destination = LocationSelection(
          displayAddress: destination.displayAddress,
          latitude: quote.destination.latitude,
          longitude: quote.destination.longitude,
        );
        if (_price.text.trim().isEmpty) {
          _price.text = formatAmount(quote.suggestedPrice);
        }
      });
    } on BusinessFailure catch (error) {
      if (mounted && generation == _quoteGeneration) {
        _change(() => _quoteError = error.message);
      }
    } catch (_) {
      if (mounted && generation == _quoteGeneration) {
        _change(() => _quoteError = 'تعذر حساب المسار الآن.');
      }
    } finally {
      if (mounted && generation == _quoteGeneration) {
        _change(() => _quoteLoading = false);
      }
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_pickup == null || _destination == null) {
      _change(() => _error = 'اختر نقطة الاستلام والوجهة.');
      return;
    }
    if (_pickup == _destination) {
      _change(() => _error = 'اختر وجهة مختلفة عن نقطة الاستلام.');
      return;
    }
    if (_quote == null) {
      _change(() => _error = 'احسب المسار والسعر أولًا.');
      return;
    }
    if (!_quote!.expiresAt.isAfter(DateTime.now().toUtc())) {
      await _refreshQuote();
      if (mounted) {
        _change(
          () => _error = 'تم تحديث عرض المسار. راجع السعر ثم أرسل الطلب.',
        );
      }
      return;
    }
    _change(() {
      _error = null;
      _intentId ??= newCreationIntentId();
    });
    final intent = _intentId!;
    final service = ref.read(bookingRepositoryProvider);
    await _reconciler.run(
      mutate: () async {
        _createdOrder = await service.createOrder(_draft(), intent);
      },
      refresh: () async {
        _createdOrder ??= await service.findByCreationIntent(intent);
        return _createdOrder != null;
      },
      revalidateAuth: ref.read(authServiceProvider).revalidateSession,
    );
    if (!mounted) return;
    if (_createdOrder != null) {
      _finish(_createdOrder!);
    } else if (_reconciler.outcome == MutationOutcome.businessFailure) {
      _change(() => _error = customerMutationMessage(_reconciler.error));
    }
  }

  Future<void> _retryRecovery() async {
    await _reconciler.retryRead();
    if (mounted && _createdOrder != null) _finish(_createdOrder!);
  }
}
