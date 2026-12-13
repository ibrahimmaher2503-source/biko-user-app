# Mobile dependency review

Use Riverpod for composition and invalidation, GoRouter for navigation, and the existing MutationReconciler for uncertain writes. Reuse app_core route decoding with LatLng.new rather than adding a second route API client or flutter_polyline_points. Geometry needs only deterministic E5 decoding. Do not add paid route requests.

Keep model-specific parsing for Supabase joins and nullable nested records. Shared enum generation covers the repeated status contracts. Introduce json_serializable for a batch of flat DTOs only after proving round-trip equivalence. Freezed is deferred until immutable unions or copyWith remove measurable boilerplate. Both require a generator lifecycle in consumer CI.

Use flutter_test Fake for narrow repository overrides before adding mocktail. Use existing SDK collection operations and form validators for current cases. Evaluate collection or form_builder_validators for missing operations. Avoid a persistent cached_network_image layer for private or expiring media. Prefer intl for new locale-sensitive formatting while retaining existing wire date and price contracts.

No new Flutter dependency. Recheck license, toolchain, maintenance, size and transitive dependencies before adopting a candidate. Application state belongs to the scoped controller or provider. Never use a global Supabase instance inside a screen or issue a second write to recover from a timeout.
