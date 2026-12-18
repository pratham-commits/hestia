---
name: swift-hestia
description: >-
  Write and review Swift for Hestia using official API Design Guidelines plus
  Swift 6 concurrency. Use when creating, editing, renaming, or reviewing any
  Swift/SwiftUI/AppKit code, APIs, actors, Sendable, throws, or access control.
---

# Swift for Hestia

Apply these rules whenever you write or review Swift. Prefer call-site clarity over clever declarations. Do not invent extra style.

## Naming (Apple API Design Guidelines)

- **Clarity at the point of use** is the top goal. Judge names from call sites, not only declarations.
- **Clarity over brevity.** Compact code comes from the type system, not fewer characters.
- Include every word needed to avoid ambiguity (`remove(at:)` not `remove(x)` when `x` is an index).
- **Omit needless words**, especially type repetition (`remove(_:)` not `removeElement(_:)`).
- Name by **role**, not type (`greeting` not `string`; `supplier` not `widgetFactory`).
- If the type is weak (`Any`, `NSObject`, `String`, `Int`), add a role noun (`addObserver(_:forKeyPath:)`).
- Call sites should read as English phrases: `x.insert(y, at: z)`.
- Factory methods start with `make`. Init/factory first arguments do **not** continue the base-name phrase (`Color(red:green:blue:)`, not `Color(havingRGBValuesRed:…)`).
- No side effects → noun phrase (`distance(to:)`). Side effects → imperative (`append(_:)`, `sort()`).
- Mutating / nonmutating pairs: `sort`/`sorted`, `stripNewlines`/`strippingNewlines`; noun ops: `union` / `formUnion`.
- Booleans read as assertions (`isEmpty`, `intersects`).
- Protocols: noun if they are a thing (`Collection`); `able`/`ible`/`ing` if they are a capability (`Equatable`, `ProgressReporting`). Other types and properties read as nouns.
- Prefer common words; if you use a term of art, keep its established meaning. Avoid abbreviations. Embrace precedent (`Array`, `sin(x)`).
- Types/protocols: `UpperCamelCase`. Everything else: `lowerCamelCase`. Acronyms follow the surrounding case (`utf8Bytes`, `userSMTPServer`).
- Prefer methods/properties to free functions except: no obvious `self` (`min`), unconstrained generic (`print`), or domain notation (`sin`).
- Document non-`O(1)` computed properties.
- Prefer default arguments over method families; put defaults at the end.
- Production APIs: prefer `#fileID` over `#file` / `#filePath`.
- Argument labels: omit when args are indistinguishable (`min`); omit first label on value-preserving conversions (`Int64(someUInt32)`); label from the preposition (`removeBoxes(havingLength:)`); if the first arg is part of a grammatical phrase, fold words into the base name and omit that label (`addSubview(_:)`); **label everything else**. Defaulted args always keep labels.
- Label tuple members and name closure parameters in APIs.
- Do not overload on return type. With unconstrained generics/`Any`, name overloads so they cannot collide (`append(contentsOf:)` vs `append(_:)`).

## Documentation

- Write a documentation comment for every declaration. If you cannot describe it simply, redesign.
- Summary: one sentence fragment ending with a period. Functions: what it does and returns. Subscripts: what it accesses. Inits: what it creates. Else: what it is.
- Use Swift Markdown and recognized markup (`Parameter`, `Returns`, `Throws`, `Note`, `SeeAlso`, `Warning`, `Complexity`).

## Concurrency and Sendable (MCP Market Swift 6 skill)

- Swift 6 complete checking is on. Trust the compiler; do not add extra `Sendable` just to silence it.
- **Async ≠ background.** Suspension is not a thread hop; move work off the main actor explicitly when needed.
- `@MainActor` for UI. Global-actor-isolated types are `Sendable`. Mark the **type** `@MainActor`; property wrappers no longer infer isolation (SE-0401).
- Actors protect mutable shared state. Use `nonisolated` only when the member does not touch isolated state. Do not mix isolation domains on one type. Do not make a stateless actor.
- Prefer `async let` for independent parallel work. In long loops, `try Task.checkCancellation()`.
- Do not mark functions `async` without a suspension point. Never combine `DispatchSemaphore` with async/await (deadlock). Avoid extra `MainActor.run` when you can `await` a main-actor API directly.
- Global vars must be concurrency-safe (SE-0412): immutable `let`, actor-isolated, or (last resort) `nonisolated(unsafe)`.
- Existentials need `any`. Use `@main`, not `@NSApplicationMain`.

## Error handling

- Failing work uses `throws` (typed throws is in scope for this skill; the published body does not add extra syntax). Long-running async work must check cancellation with `try Task.checkCancellation()`.
- Document thrown failures with `- Throws:`.

## Value types (Agent Rulegen Swift Performance)

- Prefer value types (`struct`, `enum`) over `class` by default (stack allocation and copy-on-write).
- Use `[weak self]` / `[unowned self]` in closures that would retain `self`. Use `lazy var` for expensive work that may never run.

## Access control

- Swift 6 import visibility requires **explicit** access control on imports.
- The loaded sources do not add `open`/`public`/`internal`/`private` ranking beyond that. Do not invent one.

## Security (Agent Rulegen Swift Security)

- Sensitive data goes in Keychain (`SecItemAdd` / `SecItemCopyMatching`), never `UserDefaults` or plain files.
- New crypto uses CryptoKit. When there is networking, enable ATS and HTTPS.

## SwiftUI (Agent Rulegen SwiftUI)

- `@State` local view state; `@Binding` parent-child; `@StateObject` view-owned; `@ObservedObject` injected; `@EnvironmentObject` shared.
- Prefer `@Observable` over `ObservableObject` when the deployment target allows it.
- Keep views small and composable. Run appear-scoped async work in `.task { }` (cancels on disappear).

## Do not add

- Third-party libraries (Alamofire, Kingfisher, SnapKit, Vapor, UIKit-first patterns) unless the project already uses them.
- Architecture sermons, extra comment volume, or rules not listed above.

## Sources loaded

- Apple: https://docs.swift.org/latest/documentation/apiguidelines (full text: https://www.swift.org/documentation/api-design-guidelines/)
- https://github.com/Erikote04/Swift-API-Design-Guidelines-Agent-Skill (`SKILL.md`, `references/fundamentals.md`)
- https://mcpmarket.com/tools/skills/swift-best-practices
- https://www.agentrulegen.com/options/swift plus option pages that returned 200: Swift Performance, Swift Security, SwiftUI. **404:** Swift Defaults and Swift API Design Guidelines *option* pages (`/options/swift/style-guide/…`).
