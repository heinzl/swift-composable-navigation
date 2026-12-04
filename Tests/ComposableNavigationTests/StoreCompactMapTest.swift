import XCTest
import ComposableArchitecture
@testable import ComposableNavigation

@MainActor
class StoreCompactMapTest: XCTestCase {
	func testCompactMapNonOptional() throws {
		let store = Store<Int?, Void>(initialState: 12, reducer: { EmptyReducer() })
		let compactMappedStore = try XCTUnwrap(
			store.compactMap({ $0.scope(state: { $0 * 2 }, action: { $0 }) }),
			"Store should not be nil after compactMap"
		)
		XCTAssertEqual(compactMappedStore.withState { $0 }, 24)
	}
	
	func testCompactMapOptional() throws {
		let store = Store<Int?, Void>(initialState: nil, reducer: { EmptyReducer() })
		let compactMappedStore = store.compactMap({ $0.scope(state: { $0 * 2 }, action: { $0 }) })
		XCTAssertNil(compactMappedStore)
	}
}

@Reducer
private struct CachingParent {
	@ObservableState
	struct State: Equatable {
		var child = CachingChild.State()
	}

	enum Action {
		case child(CachingChild.Action)
	}

	var body: some ReducerOf<Self> {
		Scope(state: \.child, action: \.child) {
			CachingChild()
		}
	}
}

@Reducer
private struct CachingChild {
	@ObservableState
	struct State: Equatable {
		var count = 0
	}

	enum Action {
		case increment
	}

	var body: some ReducerOf<Self> {
		Reduce { state, action in
			switch action {
			case .increment:
				state.count += 1
				return .none
			}
		}
	}
}

@Reducer
private struct OptionalCachingParent {
	struct State: Equatable {
		var parent: CachingParent.State?
	}

	enum Action {
		case parent(CachingParent.Action)
	}

	var body: some ReducerOf<Self> {
		EmptyReducer()
			.ifLet(\.parent, action: \.parent) {
				CachingParent()
			}
	}
}

@MainActor
class StoreCompactMapCachingTest: XCTestCase {
	func testCompactMappedStoreCachesChildStores() throws {
		let store = Store(
			initialState: OptionalCachingParent.State(parent: .init()),
			reducer: { OptionalCachingParent() }
		)
		let parentStore = try XCTUnwrap(
			store
				.scope(state: \.parent, action: \.parent)
				.compactMap { $0 }
		)

		let first = parentStore.scope(state: \.child, action: \.child)
		let second = parentStore.scope(state: \.child, action: \.child)

		XCTAssertTrue(first === second, "Child stores should be cached")
	}

	func testCompactMappedStoreForwardsActionsAndObservesState() throws {
		let store = Store(
			initialState: OptionalCachingParent.State(parent: .init()),
			reducer: { OptionalCachingParent() }
		)
		let parentStore = try XCTUnwrap(
			store
				.scope(state: \.parent, action: \.parent)
				.compactMap { $0 }
		)

		parentStore.send(.child(.increment))

		XCTAssertEqual(parentStore.withState(\.child.count), 1)
		XCTAssertEqual(store.withState(\.parent?.child.count), 1)
	}

	func testUnwrappedOrCachedFallsBackToLastNonNilValue() {
		let cache = _LastNonNilValue(1)
		var optional: Int? = 5

		XCTAssertEqual(optional[_unwrappedOrCached: cache], 5)
		optional = nil
		XCTAssertEqual(optional[_unwrappedOrCached: cache], 5)
	}
}
