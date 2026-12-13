//
//  ObjectiveCScope.swift
//  Unwrap
//

/// Delimiters separate selector labels from expressions nested inside a message.
nonisolated enum ObjectiveCScope {
    case message, arguments, expression, block, conditional
    case returnType, parameterType, attributes, typeName, selector, enumeration
}
