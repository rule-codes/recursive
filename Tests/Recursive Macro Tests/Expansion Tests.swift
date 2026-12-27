import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacrosGenericTestSupport
import Testing

@testable import Recursive_Macro

enum `Expansion Tests` {}

extension `Expansion Tests` {
    static let macros: [String: MacroSpec] = ["Recursive": MacroSpec(type: Recursive_Macro::Macro.self)]

    static func expand(
        _ source: String,
        into expanded: String,
        diagnostics: [DiagnosticSpec] = [],
        sourceLocation: Testing.SourceLocation = #_sourceLocation
    ) {
        assertMacroExpansion(
            source,
            expandedSource: expanded,
            diagnostics: diagnostics,
            macroSpecs: macros,
            failureHandler: { failure in
                Issue.record(Comment(rawValue: failure.message), sourceLocation: sourceLocation)
            }
        )
    }

    static func members(of source: String) -> [String] {
        let file = Parser.parse(source: source)
        return file.statements.compactMap { $0.item.as(EnumDeclSyntax.self) }
            .flatMap { Derivation.expansion(of: $0) }
            .map(\.trimmedDescription)
    }
}

extension `Expansion Tests` {
    @Suite
    struct `The projection` {
        @Test
        func `project removes one layer, keeps labels and order, and maps cases without payloads`() {
            `Expansion Tests`.expand(
                """
                @Recursive
                indirect enum Tree {
                    case empty
                    case node(Tree, value: Int, Self)
                }
                """,
                into: """
                    indirect enum Tree {
                        case empty
                        case node(Tree, value: Int, Self)

                        func project() -> Base<Self> {
                            switch self {
                            case .empty:
                                return .empty
                            case let .node(value0, value: value1, value2):
                                return .node(value0, value: value1, value2)
                            }
                        }
                    }
                    """
            )
        }

        @Test
        func `a case introduced later is projected behind its availability`() {
            `Expansion Tests`.expand(
                """
                @Recursive
                enum Upcoming {
                    case current
                    @available(macOS 99, *)
                    case future
                }
                """,
                into: """
                    enum Upcoming {
                        case current
                        @available(macOS 99, *)
                        case future

                        func project() -> Base<Self> {
                            switch self {
                            case .current:
                                return .current
                            case .future:
                                if #available(macOS 99, *) {
                                    return .future
                                } else {
                                    fatalError("the case future is not available on this system")
                                }
                            }
                        }
                    }
                    """
            )
        }

        @Test
        func `Recursive creates no Base of its own`() {
            `Expansion Tests`.expand(
                """
                @Recursive
                enum Natural {
                    case zero
                    case successor(Natural)
                }
                """,
                into: """
                    enum Natural {
                        case zero
                        case successor(Natural)

                        func project() -> Base<Self> {
                            switch self {
                            case .zero:
                                return .zero
                            case let .successor(value0):
                                return .successor(value0)
                            }
                        }
                    }
                    """
            )
        }
    }
}

extension `Expansion Tests` {
    @Suite
    struct `The access level` {
        @Test(arguments: [("public", "public "), ("package", "package "), ("internal", ""), ("fileprivate", ""), ("private", "")])
        func `project is public or package with the enum and internal otherwise`(enumAccess: String, projectAccess: String) {
            `Expansion Tests`.expand(
                """
                @Recursive
                \(enumAccess) enum Natural {
                    case zero
                    case successor(Self)
                }
                """,
                into: """
                    \(enumAccess) enum Natural {
                        case zero
                        case successor(Self)

                        \(projectAccess)func project() -> Base<Self> {
                            switch self {
                            case .zero:
                                return .zero
                            case let .successor(value0):
                                return .successor(value0)
                            }
                        }
                    }
                    """
            )
        }
    }
}

extension `Expansion Tests` {
    @Suite
    struct `What is rejected` {
        @Test(arguments: ["struct", "class", "actor", "protocol"])
        func `Recursive on anything other than an enum is an error`(kind: String) {
            `Expansion Tests`.expand(
                """
                @Recursive
                \(kind) Thing {
                }
                """,
                into: """
                    \(kind) Thing {
                    }
                    """,
                diagnostics: [DiagnosticSpec(message: "@Recursive applies to an enum declaration only.", line: 1, column: 1)]
            )
        }

        @Test(arguments: ["Self?", "[Self]", "(Self, Int)", "Tree?", "[Tree]", "Tree<Int>"])
        func `a payload that refers to the enum other than directly is an error`(payload: String) {
            let source = """
                @Recursive
                enum Tree<Element> {
                    case leaf(Element)
                    case node(\(payload))
                }
                """
            let expansion = `Expansion Tests`.members(of: source)
            #expect(expansion.count == 1)
            #expect(expansion.allSatisfy { $0.hasPrefix("#error(") && $0.contains("recursive occurrences must be direct regular payloads of Self") })
        }

        @Test(arguments: ["enum Tree<Element: Equatable>", "enum Tree<Element> where Element: Equatable"])
        func `constrained type parameters are an error`(head: String) {
            let source = """
                @Recursive
                \(head) {
                    case leaf(Element)
                    case node(Self, Self)
                }
                """
            let expansion = `Expansion Tests`.members(of: source)
            #expect(expansion.count == 1)
            #expect(expansion.allSatisfy { $0.hasPrefix("#error(") && $0.contains("unconstrained regular type parameters") })
        }

        @Test
        func `the enum's own name with its own type parameters is a direct payload`() {
            let source = """
                @Recursive
                enum Tree<Element> {
                    case leaf(Element)
                    case node(Tree<Element>, Self)
                }
                """
            let expansion = `Expansion Tests`.members(of: source)
            #expect(expansion.count == 1)
            #expect(expansion.allSatisfy { $0.hasPrefix("func project() -> Base<Self>") })
        }
    }
}

extension `Expansion Tests` {
    @Suite
    struct `The enclosing scope` {
        @Test(arguments: [("public", "public "), ("package", "package ")])
        func `project takes the access of the extension that holds the enum`(extensionAccess: String, projectAccess: String) {
            `Expansion Tests`.expand(
                """
                \(extensionAccess) extension Holder {
                    @Recursive
                    enum Natural {
                        case zero
                    }
                }
                """,
                into: """
                    \(extensionAccess) extension Holder {
                        enum Natural {
                            case zero

                            \(projectAccess)func project() -> Base<Self> {
                                switch self {
                                case .zero:
                                    return .zero
                                }
                            }
                        }
                    }
                    """
            )
        }

        @Test(arguments: [
            "indirect enum Node { case leaf(XML.Node), pair(Node, Node) }",
            "indirect enum Tree { enum Kind { case k }; case leaf(Tree.Kind), node(Tree, Tree) }",
            "indirect enum Tree { case node((Tree), ((Self))) }",
        ])
        func `a payload that is not inside the enum is projected`(_ source: String) {
            let expansion = `Expansion Tests`.members(of: "@Recursive \(source)")
            #expect(expansion.count == 1)
            #expect(expansion.allSatisfy { $0.hasPrefix("func project() -> Base<Self>") })
        }

        @Test(arguments: ["~Copyable", "~Escapable"])
        func `an enum that suppresses a capability is an error`(_ suppressed: String) {
            let expansion = `Expansion Tests`.members(of: "@Recursive indirect enum T: \(suppressed) { case leaf, node(T) }")
            #expect(expansion.count == 1)
            #expect(expansion.allSatisfy { $0.hasPrefix("#error(") && $0.contains("suppresses `Copyable` or `Escapable`") })
        }
    }
}
