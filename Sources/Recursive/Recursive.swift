@attached(member, names: arbitrary)
public macro Recursive() =
    #externalMacro(
        module: "Recursive_Macro",
        type: "Macro"
    )
