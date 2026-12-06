import Algebra_Shape_Macro_Support
public import SwiftSyntax
import SwiftSyntaxBuilder

public enum Derivation {}

extension Derivation {
    public static func expansion(of declaration: EnumDeclSyntax) -> [DeclSyntax] {
        do throws(Algebra.Shape.Failure) { try validated(declaration) } catch {
            return [DeclSyntax(stringLiteral: "#error(\(String(reflecting: String(describing: error))))")]
        }
        let access = Algebra.Shape.Syntax.Recursion.access(of: declaration)
        let branches = Algebra.Shape.Syntax.Recursion.elements(of: declaration).map { element in
            let parameters = Algebra.Shape.Syntax.Recursion.parameters(of: element)
            guard !parameters.isEmpty else {
                return "case .\(element.name.text): return .\(element.name.text)"
            }
            return
                "case let .\(element.name.text)(\(Algebra.Shape.Syntax.Recursion.pattern(of: parameters))): return .\(element.name.text)(\(Algebra.Shape.Syntax.Recursion.arguments(of: parameters)))"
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

    /// Every failure of the validation is an `Algebra.Shape.Failure` with the same description.
    private static func validated(_ declaration: EnumDeclSyntax) throws(Algebra.Shape.Failure) {
        do { try Algebra.Shape.Syntax.Recursion.validate(declaration) } catch {
            throw Algebra.Shape.Failure(String(describing: error))
        }
    }
}
