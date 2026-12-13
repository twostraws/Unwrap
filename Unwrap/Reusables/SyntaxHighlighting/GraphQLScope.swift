//
//  GraphQLScope.swift
//  Unwrap
//

nonisolated enum GraphQLScope {
    case document
    case selection
    case schema
    case enumeration
    case fields
    case definitions
    case arguments
    case listType
    case listValue
}
