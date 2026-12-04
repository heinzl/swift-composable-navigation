import ComposableArchitecture

public extension Store where State: Equatable {
	func compactMap<NonOptionalState, Unwrapped>(
		_ transform: (Store<NonOptionalState, Action>) -> Unwrapped
	) -> Unwrapped? where State == NonOptionalState? {
		guard let state = self.withState({ $0 }) else {
			return nil
		}
		// Scope with key paths instead of closures: closure-based scopes disable child store
		// caching for every store derived from them, so each `scope` call further down would
		// return a new store instance. That breaks SwiftUI identity (e.g. `ForEach` over
		// scoped stores) and recreates views and their state on every re-render.
		let cache = _LastNonNilValue(state)
		return transform(
			self.scope(
				state: \.[_unwrappedOrCached: cache],
				action: \Case<Action>.self
			)
		)
	}
}

/// Holds the last non-`nil` value read through `Optional[_unwrappedOrCached:]`, so a store
/// returned by `Store.compactMap(_:)` keeps a valid state after the optional parent state
/// became `nil` (e.g. while a dismissal is still in progress).
///
/// Hashed by identity, so it can be used as a key path subscript argument.
public final class _LastNonNilValue<Value>: Hashable, @unchecked Sendable {
	var value: Value

	init(_ value: Value) {
		self.value = value
	}

	public static func == (lhs: _LastNonNilValue, rhs: _LastNonNilValue) -> Bool {
		lhs === rhs
	}

	public func hash(into hasher: inout Hasher) {
		hasher.combine(ObjectIdentifier(self))
	}
}

public extension Optional {
	subscript(_unwrappedOrCached cache: _LastNonNilValue<Wrapped>) -> Wrapped {
		if let self {
			cache.value = self
			return self
		}
		return cache.value
	}
}
