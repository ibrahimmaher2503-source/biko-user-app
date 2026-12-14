part of 'order_status_page.dart';

class OrderStatusController extends ChangeNotifier {
  OrderStatusController(this.ref, CustomerOrder initialOrder) {
    _reconciler = MutationReconciler()..addListener(notifyListeners);
    replaceOrder(initialOrder);
  }

  final ProviderContainer ref;
  bool mounted = true;

  void _change(VoidCallback action) {
    if (!mounted) return;
    action();
    notifyListeners();
  }

  late CustomerOrder _order;
  late final MutationReconciler _reconciler;
  List<DriverOffer> _offers = const [];
  DriverSummary? _driver;
  String? _reviewName;
  void _rememberForReview(CustomerOrder next) {
    _reviewName =
        _driver != null &&
            next.status == OrderStatus.completed &&
            next.driverId != null &&
            next.driverId == _order.driverId &&
            next.id == _order.id
        ? _driver!.driverFirstName
        : null;
  }

  String? _deliveryCode;
  ReadFailure? _readFailure;
  String? _actionMessage;
  bool _refreshing = false;
  bool _showCancellation = false;

  bool get _actionsBlocked => _reconciler.blocksActions || _refreshing;

  void replaceOrder(CustomerOrder order) {
    _rememberForReview(order);
    _order = order;
    _offers = const [];
    _driver = null;
    _deliveryCode = null;
    _readFailure = null;
    unawaited(_loadSupportingData());
  }

  @override
  void dispose() {
    mounted = false;
    _reconciler.removeListener(notifyListeners);
    _reconciler.dispose();
    super.dispose();
  }

  Future<void> _loadSupportingData() async {
    final generation = ++_supportingDataGeneration;
    // Expiry is checked by the active-order read and the one-shot countdown.
    // Repeated server snapshots must not create a local-clock retry loop.
    if (_order.status == OrderStatus.bidding) {
      await _loadOffers(generation);
    } else if (_order.driverId != null && !isTerminalOrder(_order.status)) {
      await _loadDriver(generation);
    }
  }

  int _supportingDataGeneration = 0;

  Future<void> _loadOffers([int? expectedGeneration]) async {
    final generation = expectedGeneration ?? ++_supportingDataGeneration;
    try {
      final offers = await ref
          .read(orderStatusRepositoryProvider)
          .loadOffers(_order.id);
      if (mounted &&
          generation == _supportingDataGeneration &&
          _order.status == OrderStatus.bidding) {
        _change(() {
          _offers = offers;
          _readFailure = null;
        });
      }
    } catch (error) {
      if (mounted &&
          generation == _supportingDataGeneration &&
          _order.status == OrderStatus.bidding) {
        _change(() => _readFailure = classifyReadError(error));
      }
    }
  }

  Future<void> _loadDriver([int? expectedGeneration]) async {
    final generation = expectedGeneration ?? ++_supportingDataGeneration;
    try {
      final service = ref.read(orderStatusRepositoryProvider);
      final shouldLoadCode =
          _order.service == ServiceType.delivery &&
          !isTerminalOrder(_order.status);
      final results = await Future.wait<Object?>([
        service.loadAssignedDriver(_order.id),
        shouldLoadCode
            ? service.loadDeliveryConfirmationCode(_order.id)
            : Future<String?>.value(null),
      ]);
      if (mounted &&
          generation == _supportingDataGeneration &&
          !isTerminalOrder(_order.status) &&
          _order.status != OrderStatus.bidding &&
          _order.driverId != null) {
        _change(() {
          _driver = results[0] as DriverSummary?;
          _deliveryCode = results[1] as String?;
          _readFailure = null;
        });
      }
    } catch (error) {
      if (mounted &&
          generation == _supportingDataGeneration &&
          !isTerminalOrder(_order.status) &&
          _order.status != OrderStatus.bidding &&
          _order.driverId != null) {
        _change(() => _readFailure = classifyReadError(error));
      }
    }
  }

  Future<void> _refresh({bool expireElapsed = false}) async {
    if (_refreshing) return;
    final generation = ++_supportingDataGeneration;
    var stateLoaded = false;
    _change(() {
      _refreshing = true;
      _readFailure = null;
      _actionMessage = null;
    });
    try {
      final service = ref.read(orderStatusRepositoryProvider);
      var latest = await service.loadOrder(_order.id);
      if (!mounted || generation != _supportingDataGeneration) return;
      if ((expireElapsed || latest.biddingElapsed()) &&
          latest.biddingElapsed()) {
        latest = await service.expireElapsedOrder(latest);
      }
      if (!mounted || generation != _supportingDataGeneration) return;
      // The authoritative state must survive failures in optional detail reads.
      _change(() {
        _rememberForReview(latest);
        if (isTerminalOrder(latest.status) ||
            latest.status == OrderStatus.bidding ||
            latest.driverId != _order.driverId) {
          _driver = null;
          _deliveryCode = null;
        }
        _order = latest;
        _offers = const [];
        _showCancellation = false;
      });
      stateLoaded = true;
      List<DriverOffer> offers = const [];
      DriverSummary? driver = _driver;
      String? deliveryCode = _deliveryCode;
      if (latest.status == OrderStatus.bidding) {
        offers = await service.loadOffers(latest.id);
      } else if (!isTerminalOrder(latest.status) &&
          latest.driverId != null &&
          driver == null) {
        driver = await service.loadAssignedDriver(latest.id);
      }
      if (!mounted || generation != _supportingDataGeneration) return;
      if (latest.service == ServiceType.delivery &&
          latest.driverId != null &&
          !isTerminalOrder(latest.status)) {
        deliveryCode = await service.loadDeliveryConfirmationCode(latest.id);
      } else {
        deliveryCode = null;
      }
      if (!mounted || generation != _supportingDataGeneration) return;
      _change(() {
        _offers = offers;
        _driver = driver;
        _deliveryCode = deliveryCode;
        _showCancellation = false;
      });
    } catch (error) {
      if (mounted && generation == _supportingDataGeneration) {
        _change(() => _readFailure = classifyReadError(error));
      }
    } finally {
      if (mounted) {
        _change(() => _refreshing = false);
        if (stateLoaded && generation == _supportingDataGeneration) {
          ref.invalidate(activeOrderProvider);
          if (isTerminalOrder(_order.status)) {
            ref.invalidate(orderHistoryProvider);
            ref.invalidate(orderHistoryPageProvider);
          }
        }
      }
    }
  }

  Future<void> _accept(DriverOffer offer) async {
    if (_actionsBlocked) return;
    _supportingDataGeneration++;
    _change(() {
      _actionMessage = null;
      _readFailure = null;
    });
    CustomerOrder? confirmed;
    final service = ref.read(orderStatusRepositoryProvider);
    await _reconciler.run(
      mutate: () async {
        confirmed = await service.acceptOffer(_order, offer.id);
        _order = confirmed!;
        _driver = offer.toSummary();
        _offers = const [];
      },
      refresh: () async {
        if (confirmed != null) return true;
        final latest = await service.loadOrder(_order.id);
        _order = latest;
        if (latest.driverId != null) {
          _driver = await service.loadAssignedDriver(latest.id);
          _deliveryCode = latest.service == ServiceType.delivery
              ? await service.loadDeliveryConfirmationCode(latest.id)
              : null;
        }
        return latest.status != OrderStatus.bidding;
      },
      revalidateAuth: ref.read(authServiceProvider).revalidateSession,
    );
    if (!mounted) return;
    if (_reconciler.outcome == MutationOutcome.businessFailure) {
      _change(
        () => _actionMessage = customerMutationMessage(_reconciler.error),
      );
      await _loadOffers();
    } else if (_order.status != OrderStatus.bidding) {
      _change(() {});
      ref.invalidate(activeOrderProvider);
      await _loadDriver();
    }
  }

  Future<void> _cancel(String rawReason) async {
    if (_actionsBlocked || !customerCanCancel(_order.status)) return;
    _supportingDataGeneration++;
    final reason = rawReason.trim();
    if (cancellationReasonRequired(_order.status) && reason.isEmpty) {
      _change(() => _actionMessage = 'سبب الإلغاء مطلوب في هذه المرحلة.');
      return;
    }
    _change(() {
      _actionMessage = null;
      _readFailure = null;
    });
    CustomerOrder? confirmed;
    final service = ref.read(orderStatusRepositoryProvider);
    await _reconciler.run(
      mutate: () async {
        confirmed = await service.cancelOrder(
          _order,
          reason.isEmpty ? null : reason,
        );
        _order = confirmed!;
        _offers = const [];
      },
      refresh: () async {
        if (confirmed != null) return true;
        final latest = await service.loadOrder(_order.id);
        _order = latest;
        return latest.status == OrderStatus.cancelled;
      },
      revalidateAuth: ref.read(authServiceProvider).revalidateSession,
    );
    if (!mounted) return;
    if (_reconciler.outcome == MutationOutcome.businessFailure) {
      _change(
        () => _actionMessage = customerMutationMessage(_reconciler.error),
      );
    } else if (_order.status == OrderStatus.cancelled) {
      _change(() => _showCancellation = false);
      ref.invalidate(activeOrderProvider);
      ref.invalidate(orderHistoryProvider);
      ref.invalidate(orderHistoryPageProvider);
    }
  }

  Future<void> _retryMutationRead() async {
    await _reconciler.retryRead();
    if (mounted) {
      // The read completed but proved that the write was not visible. Only
      // this explicit user action unlocks a fresh attempt; no write is replayed.
      if (_reconciler.phase == RecoveryPhase.unavailable &&
          _reconciler.readError == null) {
        _reconciler.resetForSessionChange();
        await _loadSupportingData();
      }
      _change(() {});
      if (_order.status != OrderStatus.bidding) {
        ref.invalidate(activeOrderProvider);
      }
    }
  }
}
