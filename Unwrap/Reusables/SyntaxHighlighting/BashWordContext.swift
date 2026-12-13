//
//  BashWordContext.swift
//  Unwrap
//

/// Shell keywords and builtins only have special meaning in particular word positions.
nonisolated enum BashWordContext {
    case command, arguments, functionName, loopVariable, expectingIn, variables, condition, test, arithmetic, array
    case hereDocument, parameter, pattern, replacement, parameterDefault
    case caseValue, casePattern

    private static let keywords: Set<Substring> = [
        "case", "coproc", "do", "done", "elif", "else", "esac", "fi", "for", "function",
        "if", "in", "select", "then", "time", "until", "while"
    ]

    private static let builtins: Set<Substring> = [
        ".", ":", "alias", "bg", "bind", "break", "builtin", "caller", "cd", "command", "compgen",
        "complete", "compopt", "continue", "declare", "dirs", "disown", "echo", "enable", "eval",
        "exec", "exit", "export", "false", "fc", "fg", "getopts", "hash", "help", "history", "jobs",
        "kill", "let", "local", "logout", "mapfile", "popd", "printf", "pushd", "pwd", "read",
        "readarray", "readonly", "return", "set", "shift", "shopt", "source", "suspend", "test",
        "times", "trap", "true", "type", "typeset", "ulimit", "umask", "unalias", "unset", "wait"
    ]

    private static let tests: Set<Substring> = [
        "!", "=", "==", "!=", "=~", "-a", "-b", "-c", "-d", "-e", "-f", "-g", "-h", "-k", "-n",
        "-o", "-p", "-r", "-s", "-t", "-u", "-v", "-w", "-x", "-z", "-G", "-L", "-N", "-O",
        "-R", "-S", "-ef", "-nt", "-ot", "-eq", "-ne", "-lt", "-le", "-gt", "-ge"
    ]

    mutating func classify(_ word: Substring, followedBy suffix: Substring) -> SyntaxTokenKind {
        switch self {
        case .functionName:
            self = .command
            return .function
        case .loopVariable:
            self = .expectingIn
            return .variable
        case .expectingIn where word == "in":
            self = .arguments
            return .keyword
        case .caseValue where word == "in":
            self = .casePattern
            return .keyword
        case .casePattern where word == "esac":
            self = .arguments
            return .keyword
        case .variables where word.first?.isLetter == true || word.first == "_":
            return .variable
        case .condition, .test:
            if Self.tests.contains(word) { return .operator }
        case .command:
            if suffix.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix("()") {
                return .function
            }

            if Self.keywords.contains(word) {
                switch word {
                case "for", "select": self = .loopVariable
                case "function": self = .functionName
                case "case": self = .caseValue
                default: break
                }
                return .keyword
            }

            switch word {
            case "!", "{", "}": return .operator
            case "[[", "[":
                self = word == "[[" ? .condition : .test
                return .operator
            case "test": self = .test
            case "local", "declare", "typeset", "export", "unset", "readonly", "read", "readarray", "mapfile":
                self = .variables
            case "builtin", "command", "exec": break
            default: self = .arguments
            }

            if Self.builtins.contains(word) { return .builtin }
        default:
            break
        }

        return Self.literalKind(word)
    }

    static func literalKind(_ word: Substring) -> SyntaxTokenKind {
        if word.first?.isNumber == true, Double(word) != nil { return .number }
        return .identifier
    }
}
