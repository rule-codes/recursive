import Algebra_Shape_Syntax
public import SwiftSyntax
import SwiftSyntaxBuilder

@frozen public enum Derivation {}

extension Derivation {
    public static func expansion(of declaration: EnumDeclSyntax, in lexicalContext: [Syntax] = []) -> [DeclSyntax] {
        do throws(Algebra.Shape.Failure) { try Algebra.Shape.Syntax.Recursion.validate(declaration, in: lexicalContext) } catch {
            return [DeclSyntax(stringLiteral: "#error(\(String(reflecting: String(describing: error))))")]
        }
        let access = Algebra.Shape.Syntax.Recursion.access(of: declaration, in: lexicalContext)
        let branches = Algebra.Shape.Syntax.Recursion.elements(of: declaration).map { element in
            let parameters = Algebra.Shape.Syntax.Recursion.parameters(of: element)
            guard !parameters.isEmpty else {
                return "case .\(element.name.text): return .\(element.name.text)"
            }
            return
                "case let .\(element.name.text)(\(Algebra.Shape.Syntax.Recursion.arguments(of: parameters))): return .\(element.name.text)(\(Algebra.Shape.Syntax.Recursion.arguments(of: parameters)))"
        }.joined(separator: "\n")

        return [
            """
            \(raw: access)func project() -> Base<Self> {
                switch self {
                \(raw: branches)
                }
            }
            """
        ]
    }
}
