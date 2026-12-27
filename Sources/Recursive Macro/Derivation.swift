import Algebra_Shape_Syntax
public import SwiftSyntax
import SwiftSyntaxBuilder

public enum Derivation {}

extension Derivation {
    public static func expansion(of declaration: EnumDeclSyntax, in lexicalContext: [Syntax] = []) -> [DeclSyntax] {
        do throws(Algebra.Shape.Failure) { try Algebra.Shape.Syntax.Recursion.validate(declaration, in: lexicalContext) } catch {
            return [parsed("#error(\(String(reflecting: String(describing: error))))")]
        }
        let access = Algebra.Shape.Syntax.Recursion.access(of: declaration, in: lexicalContext)
        let elements = Algebra.Shape.Syntax.Recursion.elements(of: declaration)
            .filter { !Algebra.Shape.Syntax.Recursion.isUnavailable($0) }
        let branches = elements.map { element in
            let parameters = Algebra.Shape.Syntax.Recursion.parameters(of: element)
            guard !parameters.isEmpty else {
                return "case .\(element.name.text): \(Algebra.Shape.Syntax.Recursion.guarded("return .\(element.name.text)", by: element))"
            }
            return
                "case let .\(element.name.text)(\(Algebra.Shape.Syntax.Recursion.arguments(of: parameters))): return .\(element.name.text)(\(Algebra.Shape.Syntax.Recursion.arguments(of: parameters)))"
        }.joined(separator: "\n")

        return [
            parsed(
                """
                \(access)func project() -> Base<Self> {
                    switch self {
                    \(branches)
                    }
                }
                """
            )
        ]
    }

    private static func parsed(_ source: String) -> DeclSyntax { DeclSyntax(stringLiteral: source) }
}
