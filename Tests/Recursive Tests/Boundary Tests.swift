import Functor_Base_Macro
import Recursive
import Testing

@FunctorBase
@Recursive
private indirect enum Tree {
    case leaf(Int)
    case node(Tree, Tree)
}

@FunctorBase
@Recursive
private indirect enum Versioned {
    case current
    case next(Versioned)
    @available(*, unavailable) case removed
}

@FunctorBase
@Recursive
private enum Impossible {}

@FunctorBase
@Recursive
private indirect enum Upcoming {
    case current
    case next(Upcoming)
    @available(macOS 99, iOS 99, tvOS 99, watchOS 99, visionOS 99, *)
    case future
}

enum `Boundary Tests` {}

extension `Boundary Tests` {
    @Suite
    struct `Recursive boundaries` {
        @Test
        func `a leaf projects to its payload without recursion`() {
            guard case .leaf(7) = Tree.leaf(7).project() else {
                Issue.record("Expected the leaf payload")
                return
            }
        }

        @Test
        func `an unavailable case has no layer and leaves the others projected`() {
            guard case .next(.current) = Versioned.next(.current).project() else {
                Issue.record("Expected the available layer")
                return
            }
        }

        @Test
        func `an enum with a case introduced later projects its other cases`() {
            guard case .next(.current) = Upcoming.next(.current).project() else {
                Issue.record("Expected the available layer")
                return
            }
        }

        @Test
        func `a node projects both children unchanged and in order`() {
            guard case .node(let left, let right) = Tree.node(.leaf(1), .node(.leaf(2), .leaf(3))).project(),
                case .leaf(1) = left,
                case .node(.leaf(2), .leaf(3)) = right
            else {
                Issue.record("Expected both original children")
                return
            }
        }
    }
}

public enum Holder {}

extension Holder {
    @FunctorBase
    @Recursive
    public indirect enum Chain {
        case end
        case link(Chain)
    }
}

@inlinable
public func layer(of chain: Holder.Chain) -> Holder.Chain.Base<Holder.Chain> { chain.project() }
